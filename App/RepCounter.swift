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
        case .finding: target = x >= 140
        case .ready: target = x <= 116 && t-top >= 0.16
        case .low: target = x >= 140 && t-down >= 0.20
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

// Relative face size is a distance proxy. Learn the top position for each set.
struct SelfieCounter {
    enum Phase { case finding, high, low }
    private(set) var phase = Phase.finding
    private var baseline = 0.0
    private var smooth = 0.0
    private var last: Double?
    private var candidate: Double?
    private var down = 0.0
    private var high = 0.0
    private(set) var progress = 0.0

    mutating func feed(_ width: Double?, at t: Double) -> Bool {
        if let last, t <= last || t-last > (phase == .low ? 1.45 : 0.65) { self = SelfieCounter() }
        guard let width, (0.09...1.0).contains(width) else { candidate = nil; return false }
        let dt = t - (last ?? t)
        smooth = last == nil ? width : width + (smooth-width)*exp(-dt/0.065)
        last = t
        if phase == .finding {
            if baseline == 0 || abs(smooth/baseline-1) > 0.085 {
                baseline = smooth
                candidate = t
            } else if let start = candidate, t-start >= 0.30 {
                baseline = smooth
                high = t
                phase = .high
                candidate = nil
            } else if candidate == nil { candidate = t }
            return false
        }
        if smooth < baseline*0.77 || (phase == .low && t-down > 8) {
            self = SelfieCounter()
            return false
        }
        progress = min(1,max(0,(smooth/baseline-1)/0.28))
        if phase == .high {
            if smooth < baseline { baseline = 0.8*baseline+0.2*smooth }
            guard width >= baseline*1.24, smooth >= baseline*1.28, t-high >= 0.15 else { candidate = nil; return false }
            if let start = candidate {
                if t-start >= 0.06 { phase = .low; down = start; candidate = nil }
            } else { candidate = t }
        } else {
            guard smooth <= baseline*1.115, t-down >= 0.19 else { candidate = nil; return false }
            if let start = candidate {
                if t-start >= 0.055 {
                    phase = .high
                    baseline = baseline*0.8 + smooth*0.2
                    high = t
                    candidate = nil
                    return true
                }
            } else { candidate = t }
        }
        return false
    }
}
