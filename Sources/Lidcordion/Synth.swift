import AVFoundation
import CoreAudio

enum VoiceKind { case treble, bass, chord }

// the tabs above an accordion's keys. each one picks which reeds sound
struct Register {
    struct Reed { let octave: Int; let gain: Float }
    let name: String
    let reeds: [Reed]   // 3 max

    static let all = [
        Register(name: "Musette", reeds: [.init(octave: 0, gain: 1)]),
        Register(name: "Master", reeds: [.init(octave: 0, gain: 0.85), .init(octave: -1, gain: 0.6), .init(octave: 1, gain: 0.2)]),
        Register(name: "Bandoneon", reeds: [.init(octave: 0, gain: 0.6), .init(octave: -1, gain: 0.8)]),
        Register(name: "Bassoon", reeds: [.init(octave: -1, gain: 1.1)]),
    ]
    // bass buttons always sound in octaves. the upper ones are what laptop speakers can play
    static let bass = Register(name: "Bass", reeds: [.init(octave: 0, gain: 0.9), .init(octave: 1, gain: 0.8), .init(octave: 2, gain: 0.22)])
    static let chord = Register(name: "Chord", reeds: [.init(octave: 0, gain: 1)])
}

private struct Layer {
    var sample = -1         // -1 = unused
    var pos: Double = 0
    var step: Double = 0
    var gain: Float = 0
}

private struct Voice {
    var active = false
    var gate = false
    var owner = -1
    var stamp = 0
    var kind = VoiceKind.treble
    var a = Layer(), b = Layer(), c = Layer()
    var env: Float = 0
    var gainL: Float = 0, gainR: Float = 0
    var cutMul: Float = 1
    var l1: Float = 0, l2: Float = 0, r1: Float = 0, r2: Float = 0
}

// the bit of reed you hear right after letting go
private struct Tail {
    var sample = -1
    var pos: Double = 0
    var step: Double = 0
    var gainL: Float = 0, gainR: Float = 0
}

private struct NoteEvent {
    var on = false
    var owner = 0
    var midi = 0
    var kind = VoiceKind.treble
    var register = 0
}

final class Synth {
    // play-test knobs
    private static let trebleGain: Float = 0.62
    private static let bassGain: Float = 0.50
    private static let chordGain: Float = 0.25
    private static let dullCut: Float = 2000    // lowpass when you barely push air
    private static let brightCut: Float = 17000 // and when you pump hard
    private static let sag = 0.0035             // reeds go flat under pressure (0.0035 = 6 cents)
    private static let airNoise: Float = 0.030
    private static let keyClick: Float = 0.020
    private static let roomMix: Float = 14      // reverb, percent
    private static let loudness: Float = 1.15
    private static let ceiling: Float = 0.6      // limiter. the reverb adds on top, so this leaves it room

    let engine = AVAudioEngine()
    private let room = AVAudioUnitReverb()
    private var src: AVAudioSourceNode?
    private var sr: Float = 48000

    // raw memory on purpose: no refcounts or copies on the audio thread
    private static let maxVoices = 48, maxTails = 12, maxEvents = 256
    private let voices = UnsafeMutablePointer<Voice>.allocate(capacity: Synth.maxVoices)
    private let tails = UnsafeMutablePointer<Tail>.allocate(capacity: Synth.maxTails)
    private let events = UnsafeMutablePointer<NoteEvent>.allocate(capacity: Synth.maxEvents)
    private var hold = UnsafeMutablePointer<Sample>.allocate(capacity: SampleBank.infos.count)
    private var rel = UnsafeMutablePointer<Sample>.allocate(capacity: SampleBank.infos.count)
    private var sampleCount = 0
    private var eventCount = 0
    private let evLock = Lock()
    private var stamp = 0
    private var nextTail = 0
    private static let allOwners = Int.min

    // reeds per register, flattened so the audio thread never touches a swift array
    private let regs = UnsafeMutablePointer<(Int, Float)>.allocate(capacity: (Register.all.count + 2) * 3)

    // set from the sensor thread, read on the audio thread
    var pressureTarget: Float = 0
    // main thread only. new notes pick it up, held ones keep theirs
    var register = 0

    private var pSmooth: Float = 0
    private var seed: UInt32 = 0x1234567
    private var nLP: Float = 0, nHP: Float = 0, nX1: Float = 0
    private var click: Float = 0, clickLP: Float = 0
    private var peak: Float = 0
    private var dcXL: Float = 0, dcYL: Float = 0, dcXR: Float = 0, dcYR: Float = 0

    init() {
        voices.initialize(repeating: Voice(), count: Synth.maxVoices)
        tails.initialize(repeating: Tail(), count: Synth.maxTails)
        events.initialize(repeating: NoteEvent(), count: Synth.maxEvents)
        for (i, r) in (Register.all + [.bass, .chord]).enumerated() {
            for k in 0..<3 {
                let reed = k < r.reeds.count ? (r.reeds[k].octave * 12, r.reeds[k].gain) : (0, Float(0))
                (regs + i * 3 + k).initialize(to: reed)
            }
        }
    }

    // offline = render to a file instead of the speakers
    func start(offline: AVAudioFormat? = nil) throws {
        if let offline {
            try engine.enableManualRenderingMode(.offline, format: offline, maximumFrameCount: 256)
            sr = Float(offline.sampleRate)
        } else {
            setBufferFrames(256)   // ~5ms at 48k, keeps latency low
            let f = engine.outputNode.outputFormat(forBus: 0)
            sr = Float(f.sampleRate > 0 ? f.sampleRate : 48000)
        }
        guard let fmt = AVAudioFormat(standardFormatWithSampleRate: Double(sr), channels: 2) else { return }

        let bank = try SampleBank.load(rate: Double(sr))
        hold.initialize(from: bank.hold, count: bank.hold.count)
        rel.initialize(from: bank.release, count: bank.release.count)
        sampleCount = bank.hold.count

        let node = AVAudioSourceNode(format: fmt) { [unowned self] _, _, frames, abl in
            self.render(Int(frames), abl)
            return noErr
        }
        src = node
        room.loadFactoryPreset(.mediumRoom)
        room.wetDryMix = Synth.roomMix
        engine.attach(node)
        engine.attach(room)
        engine.connect(node, to: room, format: fmt)
        engine.connect(room, to: engine.mainMixerNode, format: fmt)
        engine.mainMixerNode.outputVolume = 1
        try engine.start()
    }

    // main thread side
    func noteOn(owner: Int, midi: Int, kind: VoiceKind) {
        push(NoteEvent(on: true, owner: owner, midi: midi, kind: kind, register: register))
    }
    func release(owner: Int) { push(NoteEvent(on: false, owner: owner)) }
    func releaseAll() { release(owner: Synth.allOwners) }

    private func push(_ e: NoteEvent) {
        evLock.with {
            guard eventCount < Synth.maxEvents else { return }
            events[eventCount] = e
            eventCount += 1
        }
    }

    // ---- audio thread from here down ----

    private func nearest(_ midi: Int) -> Int {
        var best = 0, dist = Int.max
        for i in 0..<sampleCount {
            let d = abs(hold[i].key - midi)
            if d < dist { dist = d; best = i }
        }
        return best
    }

    private func layer(_ midi: Int, _ reed: (Int, Float)) -> Layer {
        guard reed.1 > 0 else { return Layer() }
        let m = midi + reed.0, i = nearest(m), s = hold[i]
        return Layer(sample: i, pos: s.start, step: s.step * pow(2, Double(m - s.key) / 12), gain: reed.1 * s.gain)
    }

    private func startVoice(_ e: NoteEvent) {
        var best = -1
        for i in 0..<Synth.maxVoices where !voices[i].active { best = i; break }
        if best < 0 {
            // steal the quietest released voice, else the oldest one
            var lowE: Float = 2
            for i in 0..<Synth.maxVoices where !voices[i].gate && voices[i].env < lowE { lowE = voices[i].env; best = i }
        }
        if best < 0 {
            var lowS = Int.max
            for i in 0..<Synth.maxVoices where voices[i].stamp < lowS { lowS = voices[i].stamp; best = i }
        }
        stamp += 1
        var v = Voice()
        v.active = true
        v.gate = true
        v.owner = e.owner
        v.stamp = stamp
        v.kind = e.kind
        let regCount = Register.all.count
        // keyboard sits on one side of the player, bass on the other
        let r: Int, g: Float, pan: Float
        switch e.kind {
        case .treble: r = min(max(e.register, 0), regCount - 1); g = Synth.trebleGain; pan = 0.22; v.cutMul = 1
        case .bass:   r = regCount;     g = Synth.bassGain;  pan = -0.18; v.cutMul = 0.55
        case .chord:  r = regCount + 1; g = Synth.chordGain; pan = -0.26; v.cutMul = 0.6
        }
        v.gainL = g * (1 - pan)
        v.gainR = g * (1 + pan)
        v.a = layer(e.midi, regs[r * 3])
        v.b = layer(e.midi, regs[r * 3 + 1])
        v.c = layer(e.midi, regs[r * 3 + 2])
        voices[best] = v
        if e.kind != .chord { click = 1 }   // once per button, not once per chord note
    }

    private func releaseOwner(_ owner: Int) {
        for i in 0..<Synth.maxVoices where voices[i].gate && (owner == Synth.allOwners || voices[i].owner == owner) {
            voices[i].gate = false
            if voices[i].kind == .treble, voices[i].a.sample >= 0 {
                let a = voices[i].a, s = rel[a.sample], amp = loud(pSmooth) * voices[i].env * 0.5
                tails[nextTail] = Tail(sample: a.sample, pos: s.start, step: a.step,
                                       gainL: a.gain * voices[i].gainL * amp, gainR: a.gain * voices[i].gainR * amp)
                nextTail = (nextTail + 1) % Synth.maxTails
                click = max(click, 0.6)
            }
        }
    }

    // soft volume curve
    @inline(__always) private func loud(_ p: Float) -> Float { tanhf(1.7 * p) / 0.9354 }

    // 4 point hermite, so repitched notes stay clean
    @inline(__always) private func read(_ d: UnsafeMutablePointer<Float>, _ i: Int, _ t: Float) -> Float {
        let y0 = d[i - 1], y1 = d[i], y2 = d[i + 1], y3 = d[i + 2]
        let c1 = 0.5 * (y2 - y0), c2 = y0 - 2.5 * y1 + 2 * y2 - 0.5 * y3, c3 = 0.5 * (y3 - y0) + 1.5 * (y1 - y2)
        return ((c3 * t + c2) * t + c1) * t + y1
    }

    @inline(__always) private func play(_ l: inout Layer, _ bend: Double, _ outL: inout Float, _ outR: inout Float) {
        if l.sample < 0 { return }
        let s = hold + l.sample
        let i = Int(l.pos), t = Float(l.pos - Double(i))
        outL += read(s.pointee.left, i, t) * l.gain
        outR += read(s.pointee.right, i, t) * l.gain
        l.pos += l.step * bend
        if l.pos >= s.pointee.loopEnd { l.pos -= s.pointee.loopEnd - s.pointee.loopStart }
    }

    private func render(_ n: Int, _ abl: UnsafeMutablePointer<AudioBufferList>) {
        // never block the audio thread. if main is mid-push we just catch it next buffer
        if evLock.tryLock() {
            for i in 0..<eventCount {
                if events[i].on { startVoice(events[i]) } else { releaseOwner(events[i].owner) }
            }
            eventCount = 0
            evLock.unlock()
        }

        let bufs = UnsafeMutableAudioBufferListPointer(abl)
        guard let outL = bufs[0].mData?.assumingMemoryBound(to: Float.self) else { return }
        let outR = bufs.count > 1 ? bufs[1].mData?.assumingMemoryBound(to: Float.self) : nil
        for i in 0..<n { outL[i] = 0; outR?[i] = 0 }
        guard let outR else { return }

        let target = min(max(pressureTarget, 0), 1.6)
        let pk = 1 - expf(-1 / (0.008 * sr))      // ~8ms smoothing, no zipper noise
        let atk = 1 / (0.006 * sr)                // the recording has its own attack, this just kills clicks
        let rel45 = expf(-1 / (0.045 * sr))
        let p0 = pSmooth
        let bend = 1 - Synth.sag * Double(min(p0, 1.2))
        // harder pumping opens the sound up, like the real thing
        let cut = Synth.dullCut * powf(Synth.brightCut / Synth.dullCut, min(p0, 1.1) / 1.1)

        for j in 0..<Synth.maxVoices where voices[j].active {
            var v = voices[j]
            let g = 1 - expf(-2 * Float.pi * min(cut * v.cutMul, 0.4 * sr) / sr)
            for i in 0..<n {
                if v.gate { v.env = min(1, v.env + atk) } else {
                    v.env *= rel45
                    if v.env < 0.0003 { v.active = false; break }
                }
                var l: Float = 0, r: Float = 0
                play(&v.a, bend, &l, &r)
                play(&v.b, bend, &l, &r)
                play(&v.c, bend, &l, &r)
                v.l1 += (l - v.l1) * g; v.l2 += (v.l1 - v.l2) * g
                v.r1 += (r - v.r1) * g; v.r2 += (v.r1 - v.r2) * g
                outL[i] += v.l2 * v.env * v.gainL
                outR[i] += v.r2 * v.env * v.gainR
            }
            voices[j] = v
        }

        // pressure swells everything above together, then noise + tails go on top
        var p = p0, s0 = seed, nlp = nLP, nhp = nHP, nx1 = nX1, ck = click, clp = clickLP
        let ckDecay = expf(-1 / (0.004 * sr))
        for i in 0..<n {
            p += (target - p) * pk
            let amp = loud(p)
            s0 = s0 &* 1664525 &+ 1013904223
            let white = Float(Int32(bitPattern: s0)) / 2147483648
            nlp += (white - nlp) * 0.35
            nhp = 0.97 * (nhp + nlp - nx1)
            nx1 = nlp
            clp += (white - clp) * 0.12
            let extra = nhp * p * Synth.airNoise + clp * ck * Synth.keyClick
            ck *= ckDecay
            outL[i] = outL[i] * amp + extra
            outR[i] = outR[i] * amp + extra
        }
        pSmooth = p; seed = s0; nLP = nlp; nHP = nhp; nX1 = nx1; click = ck; clickLP = clp

        for j in 0..<Synth.maxTails where tails[j].sample >= 0 {
            var t = tails[j]
            let s = rel + t.sample
            for i in 0..<n {
                if t.pos >= s.pointee.end - 4 { t.sample = -1; break }
                let k = max(1, Int(t.pos)), f = Float(t.pos - Double(Int(t.pos)))
                // fade in as the held note fades out, and don't stop dead at the end
                let inn = min(1, Float(t.pos - s.pointee.start) / (0.012 * sr))
                let out = min(1, Float(s.pointee.end - 4 - t.pos) / (0.02 * sr))
                outL[i] += read(s.pointee.left, k, f) * t.gainL * inn * out
                outR[i] += read(s.pointee.right, k, f) * t.gainR * inn * out
                t.pos += t.step
            }
            tails[j] = t
        }

        let fall = expf(-1 / (0.15 * sr))
        for i in 0..<n {
            let yl = outL[i] - dcXL + 0.995 * dcYL, yr = outR[i] - dcXR + 0.995 * dcYR   // dc blocker
            dcXL = outL[i]; dcYL = yl; dcXR = outR[i]; dcYR = yr
            // limiter: turns big mashes down instead of letting them distort
            let l = yl * Synth.loudness, r = yr * Synth.loudness
            peak = max(peak * fall, abs(l), abs(r))
            let g = peak > Synth.ceiling ? Synth.ceiling / peak : 1
            outL[i] = l * g
            outR[i] = r * g
        }
    }

    // ask the output device for a small buffer
    private func setBufferFrames(_ frames: UInt32) {
        var dev = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &dev) == noErr else { return }
        var f = frames
        addr.mSelector = kAudioDevicePropertyBufferFrameSize
        _ = AudioObjectSetPropertyData(dev, &addr, 0, nil, UInt32(MemoryLayout<UInt32>.size), &f)
    }
}
