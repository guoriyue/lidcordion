import SwiftUI

// film mode (F1): a big stage title that moves on by itself, for one-take phone demos.
// only watches what you do, never touches the sound or the bellows
final class Film {
    static let stages: [(title: String, line: String)] = [
        ("SILENCE", "holding a key. lid still. no sound."),
        ("BREATH", "the lid is the bellows"),
        ("NOTES", ""),
        ("CHORDS", ""),
        ("SONG", ""),
    ]
    static let badge = "SPEAKERS = REAL · LID = BELLOWS"

    // timing, tweak these for the take
    let holdFor = 1.0       // silent key hold before BREATH
    let still = 0.08        // less air than this = lid's not moving
    let realPump = 0.25     // more air than this = a proper pump
    let pumpFor = 0.6       // how long you pump before NOTES, so a bump doesn't count
    let notesNeeded = 6
    let chordFor = 1.0      // CHORDS stays up this long after the button, so people see it

    private(set) var stage = 0
    private(set) var age = 0.0      // seconds in this stage
    private var clock = 0.0
    private var notes0: Int, chords0: Int

    init(notes: Int, chords: Int) { notes0 = notes; chords0 = chords }

    func step(_ dt: Double, air: Double, holding: Bool, notes: Int, chords: Int) {
        guard !frozen else { return }
        age += dt
        let done: Bool
        switch stage {
        case 0:
            clock = holding && air < still ? clock + dt : 0
            done = clock >= holdFor
        case 1:
            if air > realPump { clock += dt }
            done = clock >= pumpFor
        case 2:
            done = notes - notes0 >= notesNeeded
        case 3:
            if chords > chords0 { clock += dt }
            done = clock >= chordFor
        default:
            done = false
        }
        guard done else { return }
        stage += 1
        age = 0; clock = 0
        notes0 = notes; chords0 = chords
    }

    // for --shot
    private var frozen = false
    func jump(to i: Int) { stage = i; age = 9; frozen = true }
}

extension Painter {
    static let filmScale = 0.57, filmTop = 244.0

    func film(_ ctx: GraphicsContext, _ f: Film) {
        let cx = G.board.width / 2, s = Film.stages[f.stage]

        // counter + title, centered together. a tiny pop when it changes
        let count = "0\(f.stage + 1)/05", size = 128.0
        let cw = Glyphs.width(count, 64) + 56, tw = Glyphs.width(s.title, size), gap = 32.0
        let pop = 1 + 0.14 * exp(-f.age / 0.07)
        var t = ctx
        t.translateBy(x: cx, y: 102); t.scaleBy(x: pop, y: pop)
        let x0 = -(cw + gap + tw) / 2
        t.fill(round(x0, -47, cw, 94, 26), with: .color(Ink.ink))
        text(t, count, x0 + cw / 2, 0, 64, Ink.white)
        text(t, s.title, x0 + cw + gap + tw / 2, 0, size, Ink.ink, .black)
        if !s.line.isEmpty { text(ctx, s.line, cx, 200, 42, Ink.ink, .bold) }

        // angle + air, one black slab so it survives phone exposure
        let w = 980.0, h = 164.0, x = cx - w / 2, y = 714.0, my = y + h / 2
        ctx.fill(round(x, y, w, h, 36), with: .color(Ink.ink))
        text(ctx, "LID", x + 74, my, 38, Ink.white)
        // fixed slots so the digits don't wobble
        let angle = m.sensorOK == true ? String(m.state.rawAngle) : "--"
        let slot = 94.0, right = x + 408
        for (i, ch) in angle.reversed().enumerated() { text(ctx, String(ch), right - (Double(i) + 0.5) * slot, my, 142, Ink.white, .black) }
        ctx.stroke(dot(right + 20, my - 36, 13), with: .color(Ink.white), lineWidth: 9)

        text(ctx, "AIR", x + 512, my, 38, Ink.white)
        let n = 10, bx = x + 572, bw = (w - 572 - 36) / Double(n), lit = min(mo.level, 1) * Double(n)
        for i in 0..<n {
            let on = min(max(lit - Double(i), 0), 1), r = round(bx + Double(i) * bw, my - 46, bw - 7, 92, 8)
            ctx.fill(r, with: .color(Ink.grey))
            if on > 0.02 { ctx.fill(r, with: .color(Ink.white.opacity(on))) }
        }

        // proof badge. inset a bit, the lid swings the corners out of frame
        let b = Glyphs.width(Film.badge, 30) + 52
        ctx.fill(round(110, 902, b, 56, 28), with: .color(Ink.ink))
        text(ctx, Film.badge, 110 + b / 2, 930, 30, Ink.white)
    }
}
