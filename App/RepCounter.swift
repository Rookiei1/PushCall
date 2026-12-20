import Foundation

// Distances in meters. Time comes from monotonic camera frame timestamps.
struct RepCounter {
    enum Phase: Equatable { case finding, ready, low }
    private(set) var phase = Phase.finding
    private var top = 0.0
    private var smoothed: Double?
    private var last: Double?
    private var stableSince = 0.0
    private var downSince = 0.0
    private var lastRep = -Double.infinity
    private var crossed: Double?

    mutating func feed(_ distance: Double?, at t: Double) -> Bool {
        guard let x = distance, x.isFinite, (0.085...0.95).contains(x) else {
            crossed = nil
            if let last, t - last > 0.4 { self = RepCounter() }
            return false
        }
        if let last, t <= last || t - last > 0.4 { self = RepCounter() }
        let dt = t - (last ?? t)
        last = t
        let d = x + ((smoothed ?? x) - x) * exp(-dt / 0.055)
        smoothed = d
        switch phase {
        case .finding:
            if d < 0.30 || abs(top - d) > 0.03 {
                stableSince = t
                top = d
            } else if t - stableSince >= 0.55 {
                phase = .ready
                top = d
            }
        case .ready:
            if d > top { top = min(d, top + dt * 0.10) }
            let travel = min(0.21, max(0.115, top * 0.32))
            guard d <= top - travel, t - lastRep >= 0.24 else {
                crossed = nil
                return false
            }
            if crossed == nil { crossed = t }
            if let start = crossed, t - start >= 0.085 {
                downSince = start
                phase = .low
                crossed = nil
            }
        case .low:
            if t - downSince > 8 { self = RepCounter(); return false }
            guard d >= top - 0.055, t - downSince >= 0.25 else {
                crossed = nil
                return false
            }
            if crossed == nil { crossed = t }
            if let start = crossed, t - start >= 0.06 {
                phase = .ready
                lastRep = t
                crossed = nil
                return true
            }
        }
        return false
    }
}
