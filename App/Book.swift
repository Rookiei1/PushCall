import SwiftUI

@MainActor
final class Book: ObservableObject {
    static let shared = Book()
    private let defaults = UserDefaults.standard
    @Published private(set) var records: [String:Day]
    @Published private(set) var goal: Int
    @Published private(set) var minute: Int
    @Published private(set) var enabled: Bool
    @Published private(set) var now = Date()

    private init() {
        let d = UserDefaults.standard
        records = (try? JSONDecoder().decode([String:Day].self, from: d.data(forKey:"days") ?? Data())) ?? [:]
        goal = d.object(forKey:"goal") as? Int ?? 20
        minute = d.object(forKey:"minute") as? Int ?? 1260
        enabled = d.object(forKey:"enabled") as? Bool ?? true
    }

    func day(_ date: Date) -> Day { records[Day.key(date)] ?? Day(goal: goal) }
    var today: Day { day(now) }

    func refresh() { now = Date() }

    private func save(_ item: Day) {
        records[Day.key(now)] = item
        defaults.set(try? JSONEncoder().encode(records), forKey:"days")
    }

    func record() {
        refresh()
        var item = today
        item.reps += 1
        save(item)
        if item.reps == goal {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            Task { await Coach.shared.update() }
        } else {
            UIImpactFeedbackGenerator(style:.medium).impactOccurred()
        }
    }

    func undoRep() {
        refresh()
        var item = today
        guard item.reps > 0 else { return }
        item.reps -= 1
        save(item)
        if item.reps == goal-1 { Task { await Coach.shared.update() } }
    }

    func configure(goal: Int, minute: Int, enabled: Bool) {
        refresh()
        self.goal = goal
        self.minute = minute
        self.enabled = enabled
        defaults.set(goal, forKey:"goal")
        defaults.set(minute, forKey:"minute")
        defaults.set(enabled, forKey:"enabled")
        var item = today
        item.goal = goal
        save(item)
        Task {
            if enabled { await Coach.shared.authorize() }
            else { await Coach.shared.update() }
        }
    }
}
