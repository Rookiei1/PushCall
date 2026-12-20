import Foundation

struct Day: Codable, Equatable {
    var reps = 0
    var goal: Int
    var done: Bool { reps >= goal }

    static func key(_ date: Date, _ calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.era, .year, .month, .day], from: date)
        return "\(c.era ?? 1)-\(c.year!)-\(c.month!)-\(c.day!)"
    }
}

enum AlarmPlan {
    static func dates(now: Date, minute: Int, complete: Bool,
                      calendar: Calendar = .current) -> [Date] {
        let start = calendar.startOfDay(for: now)
        return (0..<14).compactMap { offset -> Date? in
            guard offset != 0 || !complete,
                  let day = calendar.date(byAdding: .day, value: offset, to: start),
                  let time = calendar.date(bySettingHour: minute / 60, minute: minute % 60,
                                           second: 0, of: day),
                  calendar.isDate(time, inSameDayAs: day), time > now else { return nil }
            return time
        }
    }
}
