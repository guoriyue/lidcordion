import Foundation

struct BellowsState {
    var angle: Double = 0       // smoothed, for drawing
    var rawAngle: Int = 0
    var velocity: Double = 0    // signed deg/s (+ = opening)
    var pressure: Double = 0    // air in the reservoir
    var output: Double = 0      // what the synth actually gets (pressure * reversal dip)
}

// lid angle -> air pressure
final class Bellows {
    private(set) var st = BellowsState()
    private var lastAngle: Double?
    private var lastSign: Double = 0
    private var dip: Double = 1

    let velTau = 0.030      // ~30ms velocity smoothing
    let leakTau = 0.250     // air leaks out over ~250ms
    let fullSpeed = 110.0   // pumping this fast (deg/s) = full volume
    let deadzone = 6.0      // eats the 1° jitter when you're holding still

    func step(angle a: Int, dt: Double) -> BellowsState {
        let ang = Double(a)
        guard let prev = lastAngle else {
            lastAngle = ang
            st.angle = ang
            st.rawAngle = a
            return st
        }
        lastAngle = ang

        let raw = (ang - prev) / dt
        st.velocity += (raw - st.velocity) * (1 - exp(-dt / velTau))
        let speed = max(0, abs(st.velocity) - deadzone)

        // both directions push air, like a real accordion
        let gain = 1.0 / (fullSpeed * leakTau)
        st.pressure += (gain * speed - st.pressure / leakTau) * dt
        st.pressure = min(max(st.pressure, 0), 1.6)

        // direction flip = little dip in the sound
        let sign: Double = st.velocity > 4 ? 1 : (st.velocity < -4 ? -1 : 0)
        if sign != 0 && lastSign != 0 && sign != lastSign { dip = 0.45 }
        if sign != 0 { lastSign = sign }
        if st.pressure < 0.05 { lastSign = 0 }   // starting fresh isn't a reversal
        dip += (1 - dip) * (1 - exp(-dt / 0.06))

        st.output = st.pressure * dip
        st.rawAngle = a
        st.angle += (ang - st.angle) * (1 - exp(-dt / 0.04))
        return st
    }
}
