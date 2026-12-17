import AVFoundation

// Lidcordion --render out.wav [phrase|tuning|stress]
// plays through the real synth into a file, so we can check it without speakers
enum Render {
    private struct Note { let at, len: Double; let midi: Int; let kind: VoiceKind }

    static func run(_ path: String, _ mode: String) throws {
        let fmt = AVAudioFormat(standardFormatWithSampleRate: 48000, channels: 2)!
        let synth = Synth()
        var notes: [Note] = [], total = 4.0
        var air: (Double) -> Float = { _ in 0.7 }

        switch mode {
        case "tuning":   // one steady note a second, up the keyboard
            for (i, m) in stride(from: 48, through: 84, by: 3).enumerated() { notes.append(Note(at: Double(i) * 2, len: 1.8, midi: m, kind: .treble)) }
            total = Double(notes.count) * 2
        case "stress":   // every voice, every reed
            synth.register = 1
            for i in 0..<48 { notes.append(Note(at: 0.1, len: 3.5, midi: 48 + i % 36, kind: .treble)) }
        default:
            let beat = 0.42
            let tune: [(Int, Double)] = [(76, 2), (74, 1), (72, 2), (69, 1), (72, 1), (74, 1), (76, 1), (74, 3), (71, 2), (74, 1), (72, 3), (69, 2), (71, 1), (72, 3), (72, 3)]
            let bars: [(Int, [Int])] = [(45, [57, 60, 52]), (45, [57, 60, 52]), (41, [53, 57, 60]), (43, [55, 59, 62]), (43, [55, 59, 62]), (45, [57, 60, 52]), (40, [52, 55, 59]), (36, [52, 55, 60]), (36, [52, 55, 60])]
            var t = 0.3
            for (m, l) in tune { notes.append(Note(at: t, len: l * beat * 0.94, midi: m, kind: .treble)); t += l * beat }
            for (b, (root, ch)) in bars.enumerated() {
                let s = 0.3 + Double(b) * 3 * beat
                notes.append(Note(at: s, len: beat * 0.9, midi: root, kind: .bass))
                for k in [1.0, 2.0] { for c in ch { notes.append(Note(at: s + k * beat, len: beat * 0.55, midi: c, kind: .chord)) } }
            }
            total = 0.3 + 27 * beat + 1.5
            let end = 0.3 + 27 * beat
            // in, out, in, out. dips at each turn like the lid does
            air = { $0 > end ? 0 : Float(0.3 + 0.65 * pow(abs(sin($0 * .pi / (3 * beat))), 0.6)) }
        }

        try synth.start(offline: fmt)
        let file = try AVAudioFile(forWriting: URL(fileURLWithPath: path), settings: fmt.settings)
        let buf = AVAudioPCMBuffer(pcmFormat: synth.engine.manualRenderingFormat, frameCapacity: 256)!
        var evs: [(Double, Int, Bool)] = []
        for (i, n) in notes.enumerated() { evs.append((n.at, i, true)); evs.append((n.at + n.len, i, false)) }
        evs.sort { $0.0 < $1.0 }
        var next = 0, frames = 0, worst = 0.0, sum = 0.0, count = 0
        while Double(frames) / 48000 < total {
            let t = Double(frames) / 48000
            while next < evs.count, evs[next].0 <= t {
                let n = notes[evs[next].1]
                if evs[next].2 { synth.noteOn(owner: evs[next].1, midi: n.midi, kind: n.kind) } else { synth.release(owner: evs[next].1) }
                next += 1
            }
            synth.pressureTarget = air(t)
            let t0 = DispatchTime.now().uptimeNanoseconds
            _ = try synth.engine.renderOffline(256, to: buf)
            let ms = Double(DispatchTime.now().uptimeNanoseconds - t0) / 1e6
            if count > 4 { worst = max(worst, ms); sum += ms }
            count += 1
            try file.write(from: buf)
            frames += 256
        }
        print(String(format: "%@: %.1fs, per 256-frame buffer avg %.3f ms, worst %.3f ms (budget 5.33)", mode, total, sum / Double(count), worst))
    }
}
