import Foundation

/// A calendar day, stored as days since 1 Jan 1970 so time zones and clock changes can't shift it.
struct Day: Hashable, Comparable, Codable {
    var n: Int

    init(n: Int) { self.n = n }

    init(_ date: Date, calendar: Calendar = Day.calendar) {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: c.year!, month: c.month!, day: c.day!)
    }

    init(year: Int, month: Int, day: Int) {
        let y = month <= 2 ? year - 1 : year
        let era = (y >= 0 ? y : y - 399) / 400
        let yoe = y - era * 400
        let doy = (153 * (month + (month > 2 ? -3 : 9)) + 2) / 5 + day - 1
        n = era * 146_097 + yoe * 365 + yoe / 4 - yoe / 100 + doy - 719_468
    }

    init(from decoder: Decoder) throws { n = try decoder.singleValueContainer().decode(Int.self) }
    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(n)
    }

    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .current
        return c
    }

    static var today: Day { Day(Date()) }

    var civil: (year: Int, month: Int, day: Int) {
        let z = n + 719_468
        let era = (z >= 0 ? z : z - 146_096) / 146_097
        let doe = z - era * 146_097
        let yoe = (doe - doe / 1460 + doe / 36_524 - doe / 146_096) / 365
        let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
        let mp = (5 * doy + 2) / 153
        let month = mp < 10 ? mp + 3 : mp - 9
        return (yoe + era * 400 + (month <= 2 ? 1 : 0), month, doy - (153 * mp + 2) / 5 + 1)
    }

    /// Noon on this day, local time.
    var date: Date {
        let c = civil
        return Day.calendar.date(from: DateComponents(year: c.year, month: c.month, day: c.day, hour: 12))!
    }

    /// Monday = 0 … Sunday = 6
    var weekday: Int { ((n + 3) % 7 + 7) % 7 }
    var weekStart: Day { self - weekday }

    var monthStart: Day { let c = civil; return Day(year: c.year, month: c.month, day: 1) }
    func addingMonths(_ m: Int) -> Day {
        let c = civil
        let total = c.year * 12 + (c.month - 1) + m
        return Day(year: total / 12, month: total % 12 + 1, day: 1)
    }

    static func < (a: Day, b: Day) -> Bool { a.n < b.n }
    static func + (a: Day, b: Int) -> Day { Day(n: a.n + b) }
    static func - (a: Day, b: Int) -> Day { Day(n: a.n - b) }
    static func - (a: Day, b: Day) -> Int { a.n - b.n }
}

struct Habit: Identifiable, Codable, Equatable {
    enum Kind: String, Codable { case avoid, weekly }
    enum DayState { case kept, slip, open, outside }

    /// A weekly goal that applies from a given week on, so changing it never rewrites past weeks.
    struct Target: Codable, Equatable { var from: Day; var count: Int }

    var id = UUID()
    var name: String
    var symbol: String
    var color: String
    var kind: Kind
    var start: Day = .today
    /// Slips for "avoid", check-ins for "weekly".
    var marks: Set<Day> = []
    var targets: [Target] = []

    // MARK: Weekly goal

    func target(inWeekOf day: Day) -> Int {
        let week = day.weekStart
        let match = targets.last { $0.from <= week } ?? targets.first
        return max(1, match?.count ?? 1)
    }

    mutating func setTarget(_ count: Int, from day: Day) {
        let week = day.weekStart
        targets.removeAll { $0.from >= week }
        targets.append(Target(from: week, count: count))
    }

    func done(inWeekOf day: Day) -> Int {
        let w = day.weekStart
        return (0..<7).filter { marks.contains(w + $0) }.count
    }

    private func met(_ week: Day) -> Bool { done(inWeekOf: week) >= target(inWeekOf: week) }

    // MARK: Streaks

    /// Avoid: slip-free days in a row, counting today.
    /// Weekly: weeks in a row with the goal met. An unfinished current week never breaks it.
    func current(on today: Day) -> Int {
        switch kind {
        case .avoid:
            guard start <= today else { return 0 }
            if let last = marks.filter({ $0 >= start && $0 <= today }).max() { return today - last }
            return today - start + 1
        case .weekly:
            var week = today.weekStart
            var count = met(week) ? 1 : 0
            week = week - 7
            while met(week) { count += 1; week = week - 7 }
            return count
        }
    }

    func best(on today: Day) -> Int {
        var best = current(on: today)
        switch kind {
        case .avoid:
            var from = start
            for slip in marks.filter({ $0 >= start && $0 <= today }).sorted() {
                best = max(best, slip - from)
                from = slip + 1
            }
        case .weekly:
            var run = 0
            var previous: Day?
            for week in Set(marks.filter { $0 <= today }.map(\.weekStart)).sorted() where met(week) {
                run = previous.map { week - $0 == 7 } == true ? run + 1 : 1
                previous = week
                best = max(best, run)
            }
        }
        return best
    }

    func state(of day: Day, today: Day) -> DayState {
        if day > today { return .outside }
        switch kind {
        case .avoid: return day < start ? .outside : (marks.contains(day) ? .slip : .kept)
        case .weekly: return marks.contains(day) ? .kept : .open
        }
    }

    func nextMilestone(after value: Int) -> Int {
        let steps = kind == .avoid ? [3, 7, 14, 30, 60, 90, 180, 365] : [2, 4, 8, 12, 26, 52]
        let year = steps.last!
        return steps.first { $0 > value } ?? (value / year + 1) * year
    }

    mutating func toggle(_ day: Day) {
        if marks.remove(day) == nil { marks.insert(day) }
    }

    func unit(_ value: Int) -> String {
        (kind == .avoid ? "day" : "week") + (value == 1 ? "" : "s")
    }
}

struct Database: Codable, Equatable {
    var habits: [Habit] = []
    var reminderOn = true
    var reminderMinutes = 20 * 60 + 30
    var isSetUp = false

    static var starters: [Habit] {
        [
            Habit(name: "Workout", symbol: "dumbbell.fill", color: "pine", kind: .weekly,
                  targets: [.init(from: Day.today.weekStart, count: 3)]),
            Habit(name: "No sugar", symbol: "nosign", color: "cobalt", kind: .avoid),
            Habit(name: "No social media", symbol: "iphone", color: "plum", kind: .avoid),
        ]
    }
}

#if DEBUG
extension Database {
    /// Made-up history for simulator screenshots.
    static var demo: Database {
        let today = Day.today
        var habits = starters
        for week in 0..<6 { for day in [0, 2, 4] { habits[0].marks.insert(today.weekStart - week * 7 + day) } }
        habits[0].marks = habits[0].marks.filter { $0 <= today }
        habits[0].targets = [.init(from: today - 70, count: 3)]
        habits[1].start = today - 41
        habits[1].marks = [today - 23]
        habits[2].start = today - 8
        return Database(habits: habits, isSetUp: true)
    }
}
#endif

/// One JSON file, shared between the app and its widgets.
enum Storage {
    static var folder: URL {
        if let group = Bundle.main.object(forInfoDictionaryKey: "AppGroup") as? String,
           let url = sharedContainer(group) { return url }
        return FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    private static func sharedContainer(_ group: String) -> URL? {
        #if os(iOS)
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)
        #else
        return nil
        #endif
    }

    static func file(in folder: URL) -> URL { folder.appendingPathComponent("tally.json") }

    static func load(from folder: URL = Storage.folder) throws -> Database? {
        let url = file(in: folder)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        return try JSONDecoder().decode(Database.self, from: Data(contentsOf: url))
    }

    static func save(_ db: Database, to folder: URL = Storage.folder) throws {
        try JSONEncoder().encode(db).write(to: file(in: folder), options: .atomic)
    }

    /// Keeps an unreadable file instead of overwriting it.
    static func setAside(in folder: URL = Storage.folder) {
        let copy = folder.appendingPathComponent("tally-unreadable-\(Int(Date().timeIntervalSince1970)).json")
        try? FileManager.default.moveItem(at: file(in: folder), to: copy)
    }
}
