import SwiftUI
import AppKit

final class LidModel: ObservableObject {
    @Published var sensorOK: Bool? = nil
    @Published var audioError: String? = nil

    // plain vars: the instrument redraws every frame anyway
    private(set) var layout = Layouts.solo
    private(set) var octave = 0
    private(set) var showAngle = true
    private(set) var held: Set<Int> = []
    private(set) var latched: Int?
    private(set) var lastNote: Int?      // the face looks at this one
    private(set) var film: Film?         // nil = off
    private(set) var noteCount = 0, chordCount = 0
    var register: Int { synth.register }

    let synth = Synth()
    private let bellows = Bellows()
    private var sensor: LidSensor?
    private let stLock = Lock()
    private var _state = BellowsState()
    private var booted = false
    private var keyMonitor: Any?

    // read by the UI every frame
    var state: BellowsState { stLock.with { _state } }

    func isDown(_ code: Int) -> Bool { held.contains(code) || latched == code }

    func boot() {
        guard !booted else { return }
        booted = true
        do { try synth.start() } catch { audioError = error.localizedDescription }
        installKeys()
        findSensor()

        // if we lose focus mid-chord the keyUps never come, so just let go of everything
        NotificationCenter.default.addObserver(forName: NSApplication.didResignActiveNotification,
                                               object: nil, queue: .main) { [weak self] _ in self?.letGo() }
    }

    private func findSensor() {
        guard sensor == nil else { return }
        sensor = LidSensor.open()
        sensorOK = sensor != nil
        if sensor != nil { startSensorLoop() }
    }

    private func letGo() {
        held.removeAll()
        latched = nil
        synth.releaseAll()
    }

    private func startSensorLoop() {
        let t = Thread { [weak self] in self?.sensorLoop() }
        t.qualityOfService = .userInteractive
        t.name = "lid-sensor"
        t.start()
    }

    private func now() -> Double { Double(DispatchTime.now().uptimeNanoseconds) / 1e9 }

    // ~120 Hz poll, way smoother than waiting for the pushed reports
    private func sensorLoop() {
        guard let s = sensor else { return }
        let period = 1.0 / 120.0
        var last = now()
        while true {
            let t0 = now()
            if let a = s.read() {
                let dt = max(t0 - last, 0.001)
                last = t0
                let st = bellows.step(angle: a, dt: dt)
                synth.pressureTarget = Float(st.output)
                stLock.with { _state = st }
            }
            let left = period - (now() - t0)
            if left > 0 { Thread.sleep(forTimeInterval: left) }
        }
    }

    private func installKeys() {
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp, .flagsChanged]) { [weak self] e in
            guard let self else { return e }
            let cmd = e.modifierFlags.contains(.command)
            if e.type == .flagsChanged {
                // macOS swallows keyUps while cmd is down, so let go now or notes stick
                if cmd { self.letGo() }
                return e
            }
            if cmd || e.modifierFlags.contains(.control) { return e }
            return self.handle(Int(e.keyCode), down: e.type == .keyDown, again: e.type == .keyDown && e.isARepeat,
                               shift: e.modifierFlags.contains(.shift)) ? nil : e
        }
    }

    // returns true if we used the key (so macOS doesn't beep)
    private func handle(_ code: Int, down: Bool, again: Bool, shift: Bool) -> Bool {
        if again { return code != Controls.escape }
        if down { NSCursor.setHiddenUntilMouseMoves(true) }

        if let n = layout.noteAt[code] {
            if down {
                guard held.insert(code).inserted else { return true }
                lastNote = code
                noteCount += 1
                synth.noteOn(owner: code, midi: n.midi + octave * 12, kind: .treble)
            } else {
                held.remove(code)
                synth.release(owner: code)
            }
            return true
        }

        if let c = layout.chordAt[code] {
            if down {
                guard held.insert(code).inserted else { return true }
                chordCount += 1
                if layout.latch {
                    if let old = latched { synth.release(owner: old) }
                    latched = code
                }
                if let b = c.bass { synth.noteOn(owner: code, midi: b, kind: .bass) }
                var tones = c.chord
                if shift, let root = layout.latch ? c.bass : c.chord.first { tones.append(52 + ((root + 10) % 12 + 8) % 12) }   // 7th
                for m in tones { synth.noteOn(owner: code, midi: m, kind: .chord) }
            } else {
                held.remove(code)
                if !layout.latch { synth.release(owner: code) }
            }
            return true
        }

        switch code {
        case Controls.stop:
            if down, let l = latched { synth.release(owner: l); latched = nil }
        case Controls.octaveUp: if down { octave = min(2, octave + 1) }
        case Controls.octaveDown: if down { octave = max(-2, octave - 1) }
        case Controls.readout: if down { showAngle.toggle() }
        case Controls.register: if down { synth.register = (synth.register + 1) % Register.all.count }
        case Controls.layout:
            if down {
                letGo()
                let i = Layouts.all.firstIndex { $0.name == layout.name } ?? 0
                layout = Layouts.all[(i + 1) % Layouts.all.count]
            }
        case Controls.retry: if down { findSensor() }
        case Controls.film: if down { film = film == nil ? Film(notes: noteCount, chords: chordCount) : nil }   // off + on = fresh take
        case Controls.escape:
            if down, let w = NSApp.keyWindow, w.styleMask.contains(.fullScreen) { w.toggleFullScreen(nil) }
        default: return false
        }
        return true
    }

    // for --shot: fake a moment without a lid or keyboard
    func pose(layout i: Int, angle: Double, air: Double, down: [String], chord: String?, sensor: Bool = true) {
        layout = Layouts.all[i]
        held = Set(layout.notes.filter { down.contains($0.label) }.map(\.code))
        lastNote = held.first
        latched = layout.chords.first { $0.label == chord }?.code
        sensorOK = sensor
        _state = BellowsState(angle: angle, rawAngle: Int(angle), velocity: 0, pressure: air, output: air)
    }
    func poseFilm(_ i: Int) { film = Film(notes: 0, chords: 0); film?.jump(to: i) }
}
