import SwiftUI

/// First launch: set real start dates, the gym goal and the reminder in one screen.
struct SetupView: View {
    @Environment(Store.self) private var store
    @State private var habits = Database.starters
    @State private var reminderOn = true
    @State private var minutes = 20 * 60 + 30

    var body: some View {
        NavigationStack {
            Form {
                ForEach($habits) { $habit in
                    Section {
                        TextField("Name", text: $habit.name).font(.headline)
                        HabitRuleFields(habit: $habit, today: store.today)
                    } footer: {
                        if habit.kind == .avoid {
                            Text("Already going? Pick the day you started and those days count.")
                        }
                    }
                }
                Section { ReminderFields(isOn: $reminderOn, minutes: $minutes) }
            }
            .navigationTitle("Set up your streaks")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Start") { start() }.disabled(habits.contains { $0.name.isBlank })
                }
            }
        }
    }

    private func start() {
        Task {
            _ = await store.setReminder(on: reminderOn, minutes: minutes)
            store.update { $0.habits = habits; $0.isSetUp = true }
        }
    }
}

struct HabitRuleFields: View {
    @Binding var habit: Habit
    let today: Day

    var body: some View {
        if habit.kind == .avoid {
            DatePicker("Since", selection: Binding(
                get: { habit.start.date },
                set: { habit.start = Day($0) }
            ), in: ...today.date, displayedComponents: .date)
        } else {
            Stepper(value: Binding(
                get: { habit.target(inWeekOf: today) },
                set: { habit.setTarget($0, from: today) }
            ), in: 1...7) {
                let goal = habit.target(inWeekOf: today)
                Text(goal == 1 ? "Once a week" : "\(goal) times a week")
            }
        }
    }
}

struct ReminderFields: View {
    @Binding var isOn: Bool
    @Binding var minutes: Int

    var body: some View {
        Toggle("Daily reminder", isOn: $isOn)
        if isOn {
            DatePicker("Time", selection: Binding(
                get: { Day.calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: Date()) ?? Date() },
                set: {
                    let c = Day.calendar.dateComponents([.hour, .minute], from: $0)
                    minutes = (c.hour ?? 20) * 60 + (c.minute ?? 30)
                }
            ), displayedComponents: .hourAndMinute)
        }
    }
}

extension String {
    var isBlank: Bool { trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
}
