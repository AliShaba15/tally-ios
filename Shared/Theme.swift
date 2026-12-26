import SwiftUI

enum Palette: String, CaseIterable, Identifiable {
    case pine, cobalt, plum, rust, ochre, slate

    var id: String { rawValue }

    var color: Color {
        switch self {
        case .pine: return Color(red: 0.05, green: 0.38, blue: 0.30)
        case .cobalt: return Color(red: 0.13, green: 0.27, blue: 0.76)
        case .plum: return Color(red: 0.44, green: 0.15, blue: 0.40)
        case .rust: return Color(red: 0.62, green: 0.21, blue: 0.08)
        case .ochre: return Color(red: 0.49, green: 0.33, blue: 0.02)
        case .slate: return Color(red: 0.24, green: 0.30, blue: 0.37)
        }
    }
}

extension Habit {
    var tint: Color { (Palette(rawValue: color) ?? .slate).color }
}

/// The last few weeks as tally strokes: tall = kept, short = not, dot = slip.
struct DayBars: View {
    let habit: Habit
    let today: Day
    var count = 21

    var body: some View {
        HStack(alignment: .bottom, spacing: 0) {
            ForEach(0..<count, id: \.self) { i in
                bar(habit.state(of: today - (count - 1 - i), today: today))
                    .frame(maxWidth: .infinity)
            }
        }
        .frame(height: 26, alignment: .bottom)
        .accessibilityHidden(true)
    }

    private func bar(_ state: Habit.DayState) -> some View {
        Capsule()
            .fill(Color.white.opacity(state == .kept ? 0.95 : state == .slip ? 0.7 : 0.28))
            .frame(width: 5, height: state == .kept ? 26 : state == .slip ? 5 : 11)
    }
}
