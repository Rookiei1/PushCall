import AlarmKit
import ActivityKit
import AppIntents
import SwiftUI

struct CoachMetadata: AlarmMetadata {}

struct RefillIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Stop alarm"
    static var isDiscoverable: Bool { false }
    func perform() async throws -> some IntentResult {
        await Coach.shared.update()
        return .result()
    }
}

@MainActor
final class Coach: ObservableObject {
    static let shared = Coach()
    @Published private(set) var problem: String?
    private var refreshing = false
    private var again = false
    private let manager = AlarmManager.shared

    func update() async {
        if refreshing { again = true; return }
        refreshing = true
        defer { refreshing = false }
        repeat {
            again = false
            await reconcile()
        } while again
    }

    private func reconcile() async {
        let book = Book.shared
        problem = nil
        guard manager.authorizationState == .authorized else {
            if book.enabled { problem = "Allow alarms" }
            return
        }
        let now = Date()
        let complete = book.day(now).done
        let times = book.enabled ? AlarmPlan.dates(now: now, minute: book.minute, complete: complete) : []
        do {
            let alarms = try manager.alarms
            var scheduled = Set<Date>()
            for alarm in alarms {
                if case .fixed(let date)? = alarm.schedule {
                    if times.contains(date), scheduled.insert(date).inserted { continue }
                    if date <= now && book.enabled && !complete &&
                        Calendar.current.isDate(date, inSameDayAs: now) { continue }
                }
                try manager.cancel(id: alarm.id)
            }
            let presentation = AlarmPresentation(alert: .init(title: "You didn’t finish your push-ups!"))
            let attributes = AlarmAttributes(presentation: presentation, metadata: CoachMetadata(),
                                             tintColor: .lime)
            for date in times where !scheduled.contains(date) {
                if again { return }
                let config = AlarmManager.AlarmConfiguration<CoachMetadata>.alarm(
                    schedule: .fixed(date), attributes: attributes, stopIntent: RefillIntent(),
                    sound: .named("Coach.caf"))
                _ = try await manager.schedule(id: UUID(), configuration: config)
            }
        } catch {
            problem = "Check alarms"
        }
    }

    func authorize() async {
        if manager.authorizationState == .notDetermined {
            do { _ = try await manager.requestAuthorization() }
            catch { problem = "Allow alarms"; return }
        }
        await update()
    }

    func repair() async {
        if manager.authorizationState == .denied {
            if let url = URL(string: UIApplication.openSettingsURLString) {
                await UIApplication.shared.open(url)
            }
        } else {
            await authorize()
        }
    }
}
