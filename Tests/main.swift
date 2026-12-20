import Foundation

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
let top = (Optional(0.52), 35), low = (Optional(0.26), 17)
precondition(trace([top, low, top, low, top]) == 2)
precondition(trace([top, low, low]) == 0)
precondition(trace([low, top]) == 0)
precondition(trace([top, (0.40,40), top]) == 0)
precondition(trace([top, (0.11,1), top]) == 0)
precondition(trace([top, low, (nil,20), top]) == 0)
precondition(trace([top, low, (nil,5), top]) == 1)
precondition(trace([top, low, (0.26,260), top]) == 0)
precondition(trace([top, (.nan,15), top]) == 0)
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
print("15 counter and calendar checks passed")
