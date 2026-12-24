import Foundation
import CoreGraphics

// Pixel coordinates (not normalized), with y increasing down the display.
struct Arm {
    let shoulder, elbow, wrist, hip: CGPoint
    var angle: Double? {
        let a = CGPoint(x: shoulder.x-elbow.x, y: shoulder.y-elbow.y)
        let b = CGPoint(x: wrist.x-elbow.x, y: wrist.y-elbow.y)
        let u = hypot(a.x,a.y), v = hypot(b.x,b.y)
        guard min(u,v) >= 12, abs(hip.x-shoulder.x) >= 36,
              abs(hip.y-shoulder.y) < abs(hip.x-shoulder.x) * 0.85,
              wrist.y-shoulder.y > (u+v)*0.23 else { return nil }
        return acos(max(-1.0,min(1.0,Double((a.x*b.x+a.y*b.y)/(u*v))))) * 180 / .pi
    }
}

struct RepCounter {
    enum Phase { case finding, ready, low }
    private(set) var phase = Phase.finding
    private var last: Double?
    private var since: Double?
    private var down = 0.0
    private var top = 0.0

    mutating func feed(_ angle: Double?, at t: Double) -> Bool {
        if let last, t <= last || t-last > 0.55 { self = RepCounter() }
        guard let x = angle, (0...180).contains(x) else { since = nil; return false }
        last = t
        if phase == .low && t-down > 9 { self = RepCounter(); return false }
        let target: Bool
        switch phase {
        case .finding: target = x >= 145
        case .ready: target = x <= 112 && t-top >= 0.16
        case .low: target = x >= 145 && t-down >= 0.20
        }
        guard target else { since = nil; return false }
        guard let start = since else { since = t; return false }
        guard t-start >= (phase == .finding ? 0.25 : 0.06) else { return false }
        since = nil
        switch phase {
        case .finding: top = t; phase = .ready
        case .ready: down = t; phase = .low
        case .low: top = t; phase = .ready; return true
        }
        return false
    }
}
