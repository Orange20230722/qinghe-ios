import Foundation

enum LedgerCalendar {
    static var current: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.locale = Locale(identifier: "zh_CN")
        c.timeZone = .current
        c.firstWeekday = 2
        return c
    }
}

enum LedgerStats {
    static func startOfWeek(_ date: Date, calendar: Calendar = LedgerCalendar.current) -> Date {
        let day = calendar.startOfDay(for: date)
        let weekday = calendar.component(.weekday, from: day) // Sunday = 1
        let offset = (weekday + 5) % 7
        return calendar.date(byAdding: .day, value: -offset, to: day) ?? day
    }

    static func normalizeAnchor(_ period: StatsPeriod, _ date: Date, calendar: Calendar = LedgerCalendar.current) -> Date {
        switch period {
        case .week: return startOfWeek(date, calendar: calendar)
        case .month:
            let comps = calendar.dateComponents([.year, .month], from: date)
            return calendar.date(from: comps) ?? calendar.startOfDay(for: date)
        }
    }

    static func range(_ period: StatsPeriod, _ anchor: Date, calendar: Calendar = LedgerCalendar.current) -> (start: Date, end: Date) {
        let start = normalizeAnchor(period, anchor, calendar: calendar)
        switch period {
        case .week:
            let end = calendar.date(byAdding: .day, value: 6, to: start) ?? start
            return (start, calendar.startOfDay(for: end))
        case .month:
            let next = calendar.date(byAdding: .month, value: 1, to: start) ?? start
            let end = calendar.date(byAdding: .day, value: -1, to: next) ?? start
            return (start, calendar.startOfDay(for: end))
        }
    }

    static func shift(_ period: StatsPeriod, _ anchor: Date, by delta: Int, calendar: Calendar = LedgerCalendar.current) -> Date {
        let normalized = normalizeAnchor(period, anchor, calendar: calendar)
        switch period {
        case .week: return calendar.date(byAdding: .day, value: delta * 7, to: normalized) ?? normalized
        case .month: return calendar.date(byAdding: .month, value: delta, to: normalized) ?? normalized
        }
    }

    static func canGoNext(_ period: StatsPeriod, anchor: Date, today: Date = Date(), calendar: Calendar = LedgerCalendar.current) -> Bool {
        normalizeAnchor(period, anchor, calendar: calendar) < normalizeAnchor(period, today, calendar: calendar)
    }

    static func summarize(_ entries: [LedgerEntry], period: StatsPeriod, anchor: Date, calendar: Calendar = LedgerCalendar.current) -> PeriodSummary {
        let (start, end) = range(period, anchor, calendar: calendar)
        let inPeriod = entries.filter {
            let d = calendar.startOfDay(for: $0.date)
            return d >= start && d <= end
        }
        let dayCount = (calendar.dateComponents([.day], from: start, to: end).day ?? 0) + 1
        var daily = [Int](repeating: 0, count: max(1, dayCount))
        for entry in inPeriod {
            let index = calendar.dateComponents([.day], from: start, to: calendar.startOfDay(for: entry.date)).day ?? -1
            if daily.indices.contains(index) { daily[index] += entry.amountCents }
        }
        let grouped = Dictionary(grouping: inPeriod, by: { $0.category })
        let categories = grouped.map { category, items in
            CategorySpend(category: category, totalCents: items.reduce(0) { $0 + $1.amountCents }, count: items.count)
        }.sorted { a, b in
            if a.totalCents != b.totalCents { return a.totalCents > b.totalCents }
            return ExpenseCategory.allCases.firstIndex(of: a.category)! < ExpenseCategory.allCases.firstIndex(of: b.category)!
        }
        return PeriodSummary(
            period: period,
            anchor: normalizeAnchor(period, anchor, calendar: calendar),
            start: start,
            end: end,
            totalCents: inPeriod.reduce(0) { $0 + $1.amountCents },
            count: inPeriod.count,
            dailyTotals: daily,
            categories: categories
        )
    }

    static func totalOn(_ entries: [LedgerEntry], date: Date, calendar: Calendar = LedgerCalendar.current) -> Int {
        entries.filter { calendar.isDate($0.date, inSameDayAs: date) }.reduce(0) { $0 + $1.amountCents }
    }

    static func totalInRange(_ entries: [LedgerEntry], start: Date, end: Date, calendar: Calendar = LedgerCalendar.current) -> Int {
        let s = calendar.startOfDay(for: start)
        let e = calendar.startOfDay(for: end)
        return entries.filter {
            let d = calendar.startOfDay(for: $0.date)
            return d >= s && d <= e
        }.reduce(0) { $0 + $1.amountCents }
    }
}
