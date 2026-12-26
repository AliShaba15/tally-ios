import AppIntents
import WidgetKit

/// Lets the widget check in without opening the app. Tapping again undoes it.
struct CheckInIntent: AppIntent {
    static let title: LocalizedStringResource = "Check in"
    static let isDiscoverable = false

    @Parameter(title: "Streak") var habitID: String

    init() {}
    init(habitID: String) { self.habitID = habitID }

    func perform() async throws -> some IntentResult {
        if var db = try Storage.load(),
           let i = db.habits.firstIndex(where: { $0.id.uuidString == habitID }) {
            db.habits[i].toggle(.today)
            try Storage.save(db)
        }
        return .result()
    }
}
