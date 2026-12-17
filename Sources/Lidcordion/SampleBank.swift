import AVFoundation

// one recorded note, decoded and parked in memory so the audio thread just reads it
struct Sample {
    let key: Int            // midi note
    let step: Double        // playback speed for the note itself, at our sample rate
    let left: UnsafeMutablePointer<Float>
    let right: UnsafeMutablePointer<Float>
    let loopStart: Double
    let loopEnd: Double     // 0 = one-shot
    let end: Double
    let start: Double
    let gain: Float         // evens out the loudness between notes
}

enum SampleBank {
    struct Info {
        let key: Int
        let sharp: Double   // cents the recording sits above A440, measured halfway between its two reeds
        let loopStart: Int, loopEnd: Int, relStart: Int
    }

    static let infos = [
        Info(key: 47, sharp: 20, loopStart: 36018, loopEnd: 62654, relStart: 0),
        Info(key: 50, sharp: 23, loopStart: 49751, loopEnd: 69153, relStart: 2700),
        Info(key: 54, sharp: 10, loopStart: 46413, loopEnd: 79367, relStart: 1000),
        Info(key: 55, sharp: 22, loopStart: 66543, loopEnd: 93290, relStart: 7000),
        Info(key: 57, sharp: 20, loopStart: 60366, loopEnd: 74543, relStart: 2500),
        Info(key: 59, sharp: 16, loopStart: 76136, loopEnd: 91082, relStart: 1600),
        Info(key: 60, sharp: 17, loopStart: 72926, loopEnd: 86200, relStart: 9000),
        Info(key: 62, sharp: 22, loopStart: 73008, loopEnd: 86264, relStart: 3000),
        Info(key: 64, sharp: 18, loopStart: 65908, loopEnd: 83784, relStart: 1000),
        Info(key: 66, sharp: 15, loopStart: 85013, loopEnd: 94643, relStart: 1500),
        Info(key: 67, sharp: 18, loopStart: 78733, loopEnd: 97217, relStart: 500),
        Info(key: 69, sharp: 16, loopStart: 85262, loopEnd: 93453, relStart: 3400),
        Info(key: 71, sharp: 17, loopStart: 75333, loopEnd: 82273, relStart: 4000),
        Info(key: 72, sharp: 20, loopStart: 101921, loopEnd: 108876, relStart: 5000),
        Info(key: 74, sharp: 14, loopStart: 50588, loopEnd: 59478, relStart: 1000),
        Info(key: 76, sharp: 18, loopStart: 86641, loopEnd: 93093, relStart: 2000),
        Info(key: 79, sharp: 8, loopStart: 58658, loopEnd: 63555, relStart: 500),
    ]

    struct Missing: LocalizedError {
        let file: String
        var errorDescription: String? { "couldn't load the sound file \(file)" }
    }

    private static func folder() -> URL {
        // inside a real .app they're in Resources, otherwise swiftpm's bundle has them
        if let u = Bundle.main.resourceURL?.appendingPathComponent("Samples"),
           FileManager.default.fileExists(atPath: u.path) { return u }
        return Bundle.module.resourceURL!.appendingPathComponent("Samples")
    }

    static func load(rate: Double) throws -> (hold: [Sample], release: [Sample]) {
        let dir = folder()
        var hold: [Sample] = [], release: [Sample] = []
        for i in infos {
            let h = try read(dir.appendingPathComponent("\(i.key).flac"), i, rate, loop: true, gain: nil)
            hold.append(h)
            // the tail has to match the note it follows, so it borrows its gain
            release.append(try read(dir.appendingPathComponent("\(i.key)_rel.flac"), i, rate, loop: false, gain: h.gain))
        }
        return (hold, release)
    }

    private static func read(_ url: URL, _ i: Info, _ rate: Double, loop: Bool, gain: Float?) throws -> Sample {
        guard let f = try? AVAudioFile(forReading: url),
              let buf = AVAudioPCMBuffer(pcmFormat: f.processingFormat, frameCapacity: AVAudioFrameCount(f.length)),
              (try? f.read(into: buf)) != nil, let ch = buf.floatChannelData, buf.frameLength > 0
        else { throw Missing(file: url.lastPathComponent) }

        let n = Int(buf.frameLength), pad = 8
        // sfz loop ends are inclusive
        let a = loop ? i.loopStart : 0, b = loop ? min(i.loopEnd + 1, n) : n
        let l = UnsafeMutablePointer<Float>.allocate(capacity: b + pad)
        let r = UnsafeMutablePointer<Float>.allocate(capacity: b + pad)
        let srcR = Int(f.processingFormat.channelCount) > 1 ? ch[1] : ch[0]
        for k in 0..<(b + pad) {
            // past the end we repeat the loop start, so interpolation never sees a seam
            let s = k < b ? k : a + (k - b)
            l[k] = loop || k < b ? ch[0][s] : 0
            r[k] = loop || k < b ? srcR[s] : 0
        }
        var g = gain ?? 1
        if gain == nil {
            var sum: Float = 0
            for k in a..<b { sum += l[k] * l[k] + r[k] * r[k] }
            g = 0.2 / max(0.01, sqrtf(sum / Float(2 * (b - a))))
        }
        return Sample(key: i.key, step: f.processingFormat.sampleRate / rate * pow(2, -i.sharp / 1200),
                      left: l, right: r, loopStart: Double(a), loopEnd: loop ? Double(b) : 0,
                      end: Double(b), start: loop ? 50 : Double(i.relStart), gain: g)
    }
}
