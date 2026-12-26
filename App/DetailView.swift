import SwiftUI

struct DetailView: View {
    let id: UUID
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var editing = false
    @State private var confirmingSlip = false
    @ScaledMetric(relativeTo: .largeTitle) private var numberSize = 96.0

    var body: some View {
        if let habit = store.habit(id) {
            content(habit)
        } else {
            Color.clear.onAppear { dismiss() }
        }
    }

    private func content(_ habit: Habit) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                header(habit)
                action(habit)
                MonthCalendar(habit: habit, today: store.today) { store.toggle(id, on: $0) }
            }
            .padding()
        }
        .navigationTitle(habit.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { Button("Edit") { editing = true } }
        .sheet(isPresented: $editing) { EditView(habit: habit, today: store.today) }
    }

    private func header(_ habit: Habit) -> some View {
        let value = habit.current(on: store.today)
        let best = habit.best(on: store.today)
        let next = habit.nextMilestone(after: value)
        return VStack(alignment: .leading, spacing: 4) {
            Text("\(value)")
                .font(.system(size: numberSize, weight: .bold)).fontWidth(.expanded)
                .lineLimit(1).minimumScaleFactor(0.4)
                .contentTransition(.numericText())
            Text(habit.kind == .avoid ? "\(habit.unit(value)) in a row" : "\(habit.unit(value)) in a row on target")
                .font(.title3.weight(.medium))
            ProgressView(value: Double(value), total: Double(next))
                .tint(.white)
                .padding(.top, 18)
            HStack {
                Text("Next: \(next) \(habit.unit(next))")
                Spacer()
                Text("Best: \(best) \(habit.unit(best))")
            }
            .font(.subheadline)
        }
        .foregroundStyle(.white)
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(habit.tint, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .animation(.snappy, value: value)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func action(_ habit: Habit) -> some View {
        let marked = habit.marks.contains(store.today)
        if habit.kind == .weekly {
            VStack(alignment: .leading, spacing: 10) {
                Text("\(habit.done(inWeekOf: store.today)) of \(habit.target(inWeekOf: store.today)) this week").font(.headline)
                if marked {
                    wideButton("Undo today's check-in") { store.toggle(id, on: store.today) }
                } else {
                    Button { store.toggle(id, on: store.today) } label: {
                        Text("Check in today").fontWeight(.semibold).foregroundStyle(.white).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .tint(habit.tint)
                }
            }
        } else if marked {
            VStack(alignment: .leading, spacing: 10) {
                Text("Slip logged today. Tomorrow is day 1, and your best is still saved.")
                    .fixedSize(horizontal: false, vertical: true)
                wideButton("Undo today's slip") { store.toggle(id, on: store.today) }
            }
        } else {
            wideButton("Log a slip today") { confirmingSlip = true }
                .confirmationDialog("Log a slip today?", isPresented: $confirmingSlip, titleVisibility: .visible) {
                    Button("Log slip", role: .destructive) { store.toggle(id, on: store.today) }
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text("The count goes back to 0. Your best and your history stay.")
                }
        }
    }

    private func wideButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).fontWeight(.semibold).frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
        .tint(.primary)
    }
}

struct MonthCalendar: View {
    let habit: Habit
    let today: Day
    let toggle: (Day) -> Void
    @State private var month: Day

    init(habit: Habit, today: Day, toggle: @escaping (Day) -> Void) {
        self.habit = habit
        self.today = today
        self.toggle = toggle
        _month = State(initialValue: today.monthStart)
    }

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(month.date, format: .dateTime.month(.wide).year()).font(.title3.bold())
                Spacer()
                arrow("chevron.left", "Previous month") { month = month.addingMonths(-1) }
                arrow("chevron.right", "Next month") { month = month.addingMonths(1) }
                    .disabled(month >= today.monthStart)
            }
            LazyVGrid(columns: columns, spacing: 6) {
                // Any Monday to Sunday works for the headings.
                ForEach(0..<7, id: \.self) { i in
                    Text((today.weekStart + i).date, format: .dateTime.weekday(.narrow))
                        .font(.caption).foregroundStyle(.secondary).accessibilityHidden(true)
                }
                ForEach(cells, id: \.n) { day in
                    if day < month { Color.clear.frame(height: 42) } else { cell(day) }
                }
            }
            Text(habit.kind == .avoid ? "Tap a day to add or remove a slip." : "Tap a day to add or remove a session.")
                .font(.footnote).foregroundStyle(.secondary)
        }
    }

    /// Days of the month, starting from the Monday before the 1st.
    private var cells: [Day] {
        let first = month.weekStart
        return (0..<(month.addingMonths(1) - first)).map { first + $0 }
    }

    private func arrow(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: symbol).frame(width: 44, height: 44) }
            .tint(.primary)
            .accessibilityLabel(label)
    }

    private func cell(_ day: Day) -> some View {
        let state = habit.state(of: day, today: today)
        return Button { toggle(day) } label: {
            Text("\(day.civil.day)")
                .font(.callout.weight(day == today ? .bold : .regular)).monospacedDigit()
                .foregroundStyle(state == .kept ? Color.white : state == .outside ? Color.secondary.opacity(0.5) : Color.primary)
                .frame(maxWidth: .infinity, minHeight: 42)
                .background {
                    let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
                    if state == .kept { shape.fill(habit.tint) }
                    if state == .slip { shape.strokeBorder(Color.primary, lineWidth: 2) }
                    if state == .open { shape.fill(Color.primary.opacity(0.06)) }
                }
                .overlay(alignment: .bottom) {
                    if day == today {
                        Circle().fill(state == .kept ? Color.white : Color.primary).frame(width: 4, height: 4).padding(.bottom, 4)
                    }
                }
        }
        .buttonStyle(.plain)
        .disabled(state == .outside)
        .accessibilityLabel(Text(day.date, format: .dateTime.day().month(.wide)))
        .accessibilityValue(spoken(state))
    }

    private func spoken(_ state: Habit.DayState) -> String {
        switch state {
        case .kept: return habit.kind == .avoid ? "Clean" : "Checked in"
        case .slip: return "Slip"
        case .open: return "No check-in"
        case .outside: return ""
        }
    }
}
