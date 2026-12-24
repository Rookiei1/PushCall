import Foundation
import CoreGraphics

func trace(_ segments: [(Double?, Int)]) -> Int {
    var engine = RepCounter()
    var n = 0, frames = 0
    for (depth, length) in segments {
        for _ in 0..<length {
            if engine.feed(depth, at: Double(frames) / 30) { n += 1 }
            frames += 1
        }
    }
    return n
}
let top = (Optional(165.0), 35), low = (Optional(90.0), 17)
precondition(trace([top, low, top, low, top]) == 2)
precondition(trace([top, low, low]) == 0)
precondition(trace([low, top]) == 0)
precondition(trace([top, (130.0,40), top]) == 0)
precondition(trace([top, (80.0,1), top]) == 0)
precondition(trace([top, low, (nil,20), top]) == 0)
precondition(trace([top, low, (nil,5), top]) == 1)
precondition(trace([top, low, (90.0,300), top]) == 0)
precondition(trace([top, (.nan,15), top]) == 0)
for sign in [-1.0,1.0] {
    let arm = Arm(shoulder:CGPoint(x:0,y:0), elbow:CGPoint(x:0,y:60), wrist:CGPoint(x:0,y:120), hip:CGPoint(x:sign*155,y:15))
    precondition((arm.angle ?? 0) > 170)
}
precondition(Arm(shoulder:CGPoint(x:0,y:0), elbow:CGPoint(x:0,y:60), wrist:CGPoint(x:0,y:120), hip:CGPoint(x:5,y:190)).angle == nil)
precondition(trace([top, low, (nil, 30), top]) == 0)
var cal = Calendar(identifier: .gregorian)
cal.timeZone = TimeZone(identifier:"America/New_York")!
let now = cal.date(from: DateComponents(year:2026, month:3, day:7, hour:20))!
let times = AlarmPlan.dates(now:now, minute:1260, complete:false, calendar:cal)
precondition(times.count == 14 && times.allSatisfy { cal.component(.hour,from:$0) == 21 })
precondition(times[1].timeIntervalSince(times[0]) == 23 * 3600)
precondition(AlarmPlan.dates(now:now, minute:1260, complete:true, calendar:cal) == Array(times.dropFirst()))
precondition(AlarmPlan.dates(now:times[0], minute:1260, complete:false, calendar:cal) == Array(times.dropFirst()))
precondition(Day.key(now,cal) != Day.key(now.addingTimeInterval(5*3600),cal))
precondition(!Day(reps:19, goal:20).done && Day(reps:20, goal:20).done)
print("19 counter and calendar checks passed")

func selfie(_ frames: [(Double?, Int)], rate: Double = 15) -> Int {
    var count = 0, time = 0.0
    var engine = SelfieCounter()
    for (value,n) in frames {
        for _ in 0..<n {
            if engine.feed(value,at:time) { count += 1 }
            time += 1/rate
        }
    }
    return count
}
let up = (Optional(0.31),14), bottom = (Optional(0.50),8)
precondition(selfie([up,bottom,up,bottom,up]) == 2)
precondition(selfie([up,(0.34,10),up]) == 0)
precondition(selfie([up,bottom,(nil,9),up]) == 1)
precondition(selfie([up,bottom,(nil,30),up]) == 0)
precondition(selfie([up,bottom,bottom]) == 0)
precondition(selfie([up,(0.7,1),up]) == 0)
precondition(selfie([up,bottom,up],rate:8) == 1)
precondition(selfie([(0.20,20),(0.29,10),(0.20,20)]) == 1)
precondition(selfie([up,(0.37,10),up]) == 0)
precondition(selfie([up,(0.6,160),up]) == 0)
print("10 selfie checks passed")
