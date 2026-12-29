import Foundation

/// When a to-do is due, or when it was completed.
struct TaskDate: Equatable {
    let date: Date
    let hasTime: Bool

    init(completedAt date: Date) {
        self.date = date
        hasTime = true
    }

    /// Todoist sends a day, a local time without zone, or a UTC time ending with "Z".
    init?(_ raw: String, calendar: Calendar) {
        if raw.hasSuffix("Z") {
            guard let date = parseTimestamp(raw) else { return nil }
            self.date = date
            hasTime = true
            return
        }

        let numbers = raw.prefix { $0 != "." }.split { "-T:".contains($0) }.compactMap { Int($0) }
        guard numbers.count >= 3 else { return nil }
        hasTime = numbers.count >= 5
        let components = DateComponents(
            year: numbers[0],
            month: numbers[1],
            day: numbers[2],
            hour: hasTime ? numbers[3] : 0,
            minute: hasTime ? numbers[4] : 0
        )
        guard let date = calendar.date(from: components) else { return nil }
        self.date = date
    }

    func dayOffset(from now: Date, calendar: Calendar) -> Int {
        let start = calendar.startOfDay(for: now)
        return calendar.dateComponents([.day], from: start, to: calendar.startOfDay(for: date)).day ?? 0
    }

    /// Nil for today without a time: the section already says it.
    func text(now: Date, calendar: Calendar) -> String? {
        var style = Date.FormatStyle(locale: Locale(identifier: "fr_FR"), calendar: calendar, timeZone: calendar.timeZone)
        let time = hasTime ? date.formatted(style.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)) : nil

        let day: String?
        switch dayOffset(from: now, calendar: calendar) {
        case 0: day = nil
        case -1: day = "Hier"
        case 1: day = "Demain"
        default:
            style = style.day().month(.abbreviated)
            let isSameYear = calendar.isDate(date, equalTo: now, toGranularity: .year)
            day = date.formatted(isSameYear ? style : style.year())
        }

        let parts = [day, time].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " ")
    }
}

/// Reads a UTC timestamp and keeps its fraction, which ISO8601DateFormatter makes all-or-nothing.
func parseTimestamp(_ raw: String) -> Date? {
    let parts = raw.dropLast(raw.hasSuffix("Z") ? 1 : 0).split(separator: ".", maxSplits: 1)
    guard let seconds = parts.first, let date = try? Date("\(seconds)Z", strategy: .iso8601) else { return nil }
    let fraction = parts.count == 2 ? Double("0.\(parts[1])") ?? 0 : 0
    return date.addingTimeInterval(fraction)
}
