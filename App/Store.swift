import Observation
import SwiftUI
import UserNotifications
import WidgetKit

@MainActor @Observable
final class Store {
    private(set) var db = Database()
    private(set) var today = Day.today
    var saveFailed = false
    /// True when the file exists but couldn't be opened, so nothing may overwrite it.
    private var locked = false

    #if DEBUG
    private let demo = CommandLine.arguments.contains("-demo")
    #else
    private let demo = false
    #endif

    init() { load() }

    /// Picks up check-ins made from the widget, and the new day after midnight.
    func refresh() {
        today = .today
        load()
    }

    private func load() {
        #if DEBUG
        if demo {
            if db.habits.isEmpty { db = .demo }
            return
        }
        #endif
        do {
            if let saved = try Storage.load() { db = saved }
            locked = false
        } catch is DecodingError {
            Storage.setAside()
            locked = false
        } catch {
            locked = true
        }
    }

    func update(_ change: (inout Database) -> Void) {
        var next = db
        change(&next)
        do {
            guard !locked else { throw CocoaError(.fileReadNoPermission) }
            if !demo { try Storage.save(next) }
            db = next
            WidgetCenter.shared.reloadAllTimelines()
        } catch {
            saveFailed = true
        }
    }

    func habit(_ id: UUID) -> Habit? { db.habits.first { $0.id == id } }

    func toggle(_ id: UUID, on day: Day) {
        update { db in
            if let i = db.habits.firstIndex(where: { $0.id == id }) { db.habits[i].toggle(day) }
        }
    }

    func put(_ habit: Habit) {
        update { db in
            if let i = db.habits.firstIndex(where: { $0.id == habit.id }) {
                db.habits[i] = habit
            } else {
                db.habits.append(habit)
            }
        }
    }

    func delete(_ id: UUID) { update { $0.habits.removeAll { $0.id == id } } }

    /// Saves the reminder and schedules it. Returns false if notifications are blocked.
    func setReminder(on: Bool, minutes: Int) async -> Bool {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ["daily"])
        var allowed = true
        if on {
            allowed = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
            if allowed {
                let content = UNMutableNotificationContent()
                content.title = "How did today go?"
                content.body = "Take a second to update your streaks."
                content.sound = .default
                let time = DateComponents(hour: minutes / 60, minute: minutes % 60)
                let trigger = UNCalendarNotificationTrigger(dateMatching: time, repeats: true)
                try? await center.add(UNNotificationRequest(identifier: "daily", content: content, trigger: trigger))
            }
        }
        let active = on && allowed
        update { $0.reminderOn = active; $0.reminderMinutes = minutes }
        return allowed
    }
}
