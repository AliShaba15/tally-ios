import AppIntents
import SwiftUI
import WidgetKit

@main
struct TallyWidgets: WidgetBundle {
    var body: some Widget {
        OneStreakWidget()
        AllStreaksWidget()
    }
}

// MARK: Choosing a streak

struct HabitEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Streak"
    static let defaultQuery = HabitQuery()

    var id: String
    var name: String
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
}

struct HabitQuery: EntityQuery {
    private func all() -> [HabitEntity] {
        loadHabits().map { HabitEntity(id: $0.id.uuidString, name: $0.name) }
    }
    func entities(for identifiers: [String]) async throws -> [HabitEntity] {
        all().filter { identifiers.contains($0.id) }
    }
    func suggestedEntities() async throws -> [HabitEntity] { all() }
}

struct ChooseHabitIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Choose a streak"
    @Parameter(title: "Streak") var habit: HabitEntity?
}

// MARK: Timelines

private func loadHabits() -> [Habit] {
    guard let db = try? Storage.load() else { return [] }
    return db.habits
}

/// Now, plus each of the next six midnights, so the count goes up without opening the app.
private func timelineDates() -> [Date] {
    let calendar = Day.calendar
    let midnight = calendar.startOfDay(for: Date())
    return [Date()] + (1...6).compactMap { calendar.date(byAdding: .day, value: $0, to: midnight) }
}

struct OneEntry: TimelineEntry { let date: Date; let habit: Habit? }
struct AllEntry: TimelineEntry { let date: Date; let habits: [Habit] }

struct OneProvider: AppIntentTimelineProvider {
    private func pick(_ intent: ChooseHabitIntent) -> Habit? {
        let habits = loadHabits()
        return habits.first { $0.id.uuidString == intent.habit?.id } ?? habits.first
    }
    func placeholder(in context: Context) -> OneEntry {
        OneEntry(date: Date(), habit: Database.starters[1])
    }
    func snapshot(for configuration: ChooseHabitIntent, in context: Context) async -> OneEntry {
        OneEntry(date: Date(), habit: pick(configuration) ?? Database.starters[1])
    }
    func timeline(for configuration: ChooseHabitIntent, in context: Context) async -> Timeline<OneEntry> {
        let habit = pick(configuration)
        return Timeline(entries: timelineDates().map { OneEntry(date: $0, habit: habit) }, policy: .atEnd)
    }
}

struct AllProvider: TimelineProvider {
    func placeholder(in context: Context) -> AllEntry {
        AllEntry(date: Date(), habits: Database.starters)
    }
    func getSnapshot(in context: Context, completion: @escaping (AllEntry) -> Void) {
        let habits = loadHabits()
        completion(AllEntry(date: Date(), habits: habits.isEmpty ? Database.starters : habits))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<AllEntry>) -> Void) {
        let habits = loadHabits()
        completion(Timeline(entries: timelineDates().map { AllEntry(date: $0, habits: habits) }, policy: .atEnd))
    }
}

// MARK: One streak

struct OneStreakWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "OneStreak", intent: ChooseHabitIntent.self, provider: OneProvider()) { entry in
            OneStreakView(entry: entry)
        }
        .configurationDisplayName("One streak")
        .description("A single streak, for the Home or Lock Screen.")
        .supportedFamilies([.systemSmall, .accessoryCircular, .accessoryRectangular])
    }
}

struct OneStreakView: View {
    @Environment(\.widgetFamily) private var family
    let entry: OneEntry

    var body: some View {
        content.containerBackground(for: .widget) { entry.habit?.tint ?? Palette.slate.color }
    }

    @ViewBuilder private var content: some View {
        if let habit = entry.habit {
            let today = Day(entry.date)
            let value = habit.current(on: today)
            switch family {
            case .accessoryCircular:
                VStack(spacing: 0) {
                    Image(systemName: habit.symbol).font(.caption2)
                    Text("\(value)").font(.title2.bold()).minimumScaleFactor(0.5).lineLimit(1)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(habit.name), \(value) \(habit.unit(value))")
            case .accessoryRectangular:
                VStack(alignment: .leading, spacing: 0) {
                    Label(habit.name, systemImage: habit.symbol).font(.caption).lineLimit(1)
                    Text("\(value) \(habit.unit(value))").font(.title2.bold()).lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            default:
                small(habit, today: today, value: value)
            }
        } else {
            Text("Open Tally to add a streak").font(.footnote)
        }
    }

    private func small(_ habit: Habit, today: Day, value: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                Text(habit.name).font(.footnote.weight(.semibold)).lineLimit(1)
                Spacer(minLength: 4)
                if habit.kind == .weekly {
                    CheckButton(habit: habit, today: today, onColor: true)
                } else {
                    Image(systemName: habit.symbol).font(.footnote)
                }
            }
            Spacer(minLength: 0)
            Text("\(value)")
                .font(.system(size: 50, weight: .bold)).fontWidth(.expanded)
                .lineLimit(1).minimumScaleFactor(0.4)
            Text(habit.kind == .weekly
                 ? "\(habit.unit(value)) · \(habit.done(inWeekOf: today)) of \(habit.target(inWeekOf: today))"
                 : habit.unit(value))
                .font(.footnote).lineLimit(1)
            DayBars(habit: habit, today: today, count: 10).padding(.top, 8)
        }
        .foregroundStyle(.white)
    }
}

// MARK: All streaks

struct AllStreaksWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "AllStreaks", provider: AllProvider()) { entry in
            AllStreaksView(entry: entry)
        }
        .configurationDisplayName("All streaks")
        .description("Your streaks together. Check in at the gym with one tap.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

struct AllStreaksView: View {
    @Environment(\.widgetFamily) private var family
    let entry: AllEntry

    var body: some View {
        let today = Day(entry.date)
        VStack(spacing: 8) {
            if entry.habits.isEmpty { Text("Open Tally to add a streak").font(.footnote) }
            ForEach(entry.habits.prefix(family == .systemLarge ? 7 : 3)) { habit in
                row(habit, today: today)
            }
        }
        .frame(maxHeight: .infinity, alignment: family == .systemLarge ? .top : .center)
        .containerBackground(for: .widget) { Color(uiColor: .systemBackground) }
    }

    private func row(_ habit: Habit, today: Day) -> some View {
        let value = habit.current(on: today)
        return HStack(spacing: 10) {
            Image(systemName: habit.symbol)
                .font(.footnote.weight(.semibold)).foregroundStyle(.white)
                .frame(width: 32, height: 32).background(habit.tint, in: Circle())
            Text(habit.name).font(.subheadline).lineLimit(1)
            if habit.kind == .weekly { CheckButton(habit: habit, today: today, onColor: false) }
            Spacer(minLength: 4)
            Text("\(value)").font(.title3.bold()).fontWidth(.expanded)
            Text(habit.unit(value)).font(.caption).foregroundStyle(.secondary)
                .frame(width: 40, alignment: .leading)
        }
    }
}

struct CheckButton: View {
    let habit: Habit
    let today: Day
    let onColor: Bool

    var body: some View {
        let done = habit.marks.contains(today)
        Button(intent: CheckInIntent(habitID: habit.id.uuidString)) {
            Image(systemName: done ? "checkmark.circle.fill" : "circle")
                .font(.title2)
                .foregroundStyle(onColor ? Color.white : Color.primary)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(done ? "Undo today's check-in" : "Check in for today")
    }
}
