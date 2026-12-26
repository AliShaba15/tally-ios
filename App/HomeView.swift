import SwiftUI

struct HomeView: View {
    @Environment(Store.self) private var store
    @State private var adding = false
    @State private var showingReminder = false

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(store.db.habits) { habit in
                        NavigationLink(value: habit.id) { HabitCard(habit: habit, today: store.today) }
                            .buttonStyle(.plain)
                            .overlay(alignment: .topTrailing) {
                                if habit.kind == .weekly { checkButton(habit) }
                            }
                    }
                }
                .padding(.horizontal)
                .padding(.bottom)
            }
            .overlay {
                if store.db.habits.isEmpty {
                    ContentUnavailableView("No streaks yet", systemImage: "plus",
                                           description: Text("Tap + to add your first one."))
                }
            }
            .navigationTitle("Tally")
            .navigationDestination(for: UUID.self) { DetailView(id: $0) }
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button("Reminder", systemImage: store.db.reminderOn ? "bell" : "bell.slash") { showingReminder = true }
                    Button("Add streak", systemImage: "plus") { adding = true }
                }
            }
            .sheet(isPresented: $adding) { EditView(habit: nil, today: store.today) }
            .sheet(isPresented: $showingReminder) {
                ReminderView(isOn: store.db.reminderOn, minutes: store.db.reminderMinutes)
            }
        }
    }

    private func checkButton(_ habit: Habit) -> some View {
        let done = habit.marks.contains(store.today)
        return Button { store.toggle(habit.id, on: store.today) } label: {
            Image(systemName: done ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 34, weight: .medium))
                .foregroundStyle(.white)
                .contentTransition(.symbolEffect(.replace))
                .padding(14)
                .contentShape(Rectangle())
        }
        .sensoryFeedback(.success, trigger: done) { _, new in new }
        .accessibilityLabel(done ? "Undo today's \(habit.name) check-in" : "Check in for \(habit.name) today")
    }
}

struct HabitCard: View {
    let habit: Habit
    let today: Day
    @ScaledMetric(relativeTo: .largeTitle) private var numberSize = 64.0

    var body: some View {
        let value = habit.current(on: today)
        let best = habit.best(on: today)
        VStack(alignment: .leading, spacing: 0) {
            Label(habit.name, systemImage: habit.symbol)
                .font(.headline)
                .lineLimit(2)
                .padding(.trailing, habit.kind == .weekly ? 52 : 0)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("\(value)")
                    .font(.system(size: numberSize, weight: .bold)).fontWidth(.expanded)
                    .contentTransition(.numericText())
                Text(habit.unit(value)).font(.title3.weight(.medium))
            }
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .padding(.top, 6)
            HStack {
                if habit.kind == .weekly {
                    Text("\(habit.done(inWeekOf: today)) of \(habit.target(inWeekOf: today)) this week")
                    Spacer()
                }
                Text("Best \(best) \(habit.unit(best))")
            }
            .font(.subheadline)
            DayBars(habit: habit, today: today).padding(.top, 16)
        }
        .foregroundStyle(.white)
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(habit.tint, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .animation(.snappy, value: value)
        .accessibilityElement(children: .combine)
    }
}

struct ReminderView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State var isOn: Bool
    @State var minutes: Int
    @State private var blocked = false

    var body: some View {
        NavigationStack {
            Form { ReminderFields(isOn: $isOn, minutes: $minutes) }
                .navigationTitle("Reminder")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            Task {
                                if await store.setReminder(on: isOn, minutes: minutes) { dismiss() } else { blocked = true }
                            }
                        }
                    }
                }
                .alert("Notifications are off for Tally", isPresented: $blocked) {
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text("Allow notifications in Settings, then turn the reminder on again.")
                }
        }
        .presentationDetents([.medium])
    }
}
