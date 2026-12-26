import SwiftUI

struct EditView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Habit
    @State private var confirmingDelete = false
    private let isNew: Bool
    private let today: Day

    private static let symbols = [
        "dumbbell.fill", "figure.run", "nosign", "leaf.fill", "wineglass", "fork.knife",
        "iphone", "gamecontroller.fill", "creditcard.fill", "moon.fill", "book.fill", "laptopcomputer",
        "drop.fill", "brain.head.profile", "heart.fill", "pills.fill", "cup.and.saucer.fill", "star.fill",
    ]

    init(habit: Habit?, today: Day) {
        isNew = habit == nil
        self.today = today
        _draft = State(initialValue: habit ?? Habit(
            name: "", symbol: "star.fill", color: "rust", kind: .avoid, start: today,
            targets: [.init(from: today.weekStart, count: 3)]))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $draft.name)
                    if isNew {
                        Picker("Type", selection: $draft.kind) {
                            Text("Avoid").tag(Habit.Kind.avoid)
                            Text("Do weekly").tag(Habit.Kind.weekly)
                        }
                        .pickerStyle(.segmented)
                    }
                    HabitRuleFields(habit: $draft, today: today)
                } footer: {
                    if draft.kind == .weekly, !isNew, let first = draft.targets.first, first.from < today.weekStart { Text("A new goal applies from this week. Past weeks keep the old one.") }
                }
                Section("Color") { colors }
                Section("Icon") { icons }
                if !isNew {
                    Section {
                        Button("Delete streak", role: .destructive) { confirmingDelete = true }
                            .confirmationDialog("Delete \(draft.name)?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                                Button("Delete streak", role: .destructive) { store.delete(draft.id); dismiss() }
                                Button("Cancel", role: .cancel) {}
                            } message: { Text("Its history is removed for good.") }
                    }
                }
            }
            .navigationTitle(isNew ? "New streak" : "Edit streak")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { store.put(draft); dismiss() }.disabled(draft.name.isBlank)
                }
            }
        }
    }

    private var colors: some View {
        HStack {
            ForEach(Palette.allCases) { p in
                Button { draft.color = p.rawValue } label: {
                    Circle().fill(p.color).frame(width: 36, height: 36)
                        .overlay {
                            if draft.color == p.rawValue {
                                Image(systemName: "checkmark").font(.footnote.bold()).foregroundStyle(.white)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(p.rawValue.capitalized)
                .accessibilityAddTraits(draft.color == p.rawValue ? .isSelected : [])
            }
        }
    }

    private var icons: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 8) {
            ForEach(Self.symbols, id: \.self) { s in
                Button { draft.symbol = s } label: {
                    Image(systemName: s).font(.title3)
                        .foregroundStyle(draft.symbol == s ? Color.white : Color.primary)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(draft.symbol == s ? draft.tint : Color.clear,
                                    in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(draft.symbol == s ? .isSelected : [])
            }
        }
    }
}
