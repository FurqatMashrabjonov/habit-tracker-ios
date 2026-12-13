/// Reads the date, time and repeat out of a typed task: "Call mom tomorrow 14:43" is "Call mom", due
/// tomorrow, reminding at 14:43. Own rules rather than NSDataDetector: that one follows the phone's
/// language and misses "in 2 hours" and "every day". ponytail: English only, like the rest of the app.
public struct QuickAdd: Equatable, Sendable {
    /// The text without the phrases that were read.
    public var title: String
    public var date: Day?
    public var time: ClockTime?
    public var rule: Repeat?
    /// The phrases as typed, per field; pass one back in `ignoring` to leave it in the title.
    public var datePhrase: String?
    public var timePhrase: String?
    public var rulePhrase: String?

    /// `date` follows from a time or a repeat alone ("14:43" already gone is tomorrow), nobody typed it.
    public var dateImplied: Bool { date != nil && datePhrase == nil }

    public init(_ text: String, today: Day, now: ClockTime, ignoring: Set<String> = []) {
        title = text
        // Each phrase read is swapped for one private character, so a later rule can't read it again
        // and can still tell that it stands next to one.
        var work = text
        var taken: [(phrase: String, ignored: Bool)] = []
        func take(_ regex: Regex<AnyRegexOutput>, _ use: (AnyRegexOutput, String) -> Bool) {
            var from = work.startIndex
            while from < work.endIndex, taken.count < 64,
                  let m = try? regex.ignoresCase().wordBoundaryKind(.simple).firstMatch(in: work[from...]) {
                let phrase = String(work[m.range])
                let ignored = ignoring.contains(phrase)
                guard ignored || use(m.output, phrase) else { from = m.range.upperBound; continue }
                let at = work.distance(from: work.startIndex, to: m.range.lowerBound)
                work.replaceSubrange(m.range, with: String(Self.mark(taken.count)))
                taken.append((phrase, ignored))
                from = work.index(work.startIndex, offsetBy: at + 1)
            }
        }
        func group(_ o: AnyRegexOutput, _ i: Int) -> String? { o[i].substring.map { $0.lowercased() } }

        // ---- Repeat ----
        var everyWeek = false, everyMonth = false
        func setRule(_ r: Repeat?, _ phrase: String) -> Bool {
            guard rulePhrase == nil, let r else { return false }
            rule = r; rulePhrase = phrase
            return true
        }
        take(Self.everyDays) { o, p in setRule(Self.weekdays(in: group(o, 1) ?? "").map { .weekly($0) }, p) }
        take(Self.everyN) { o, p in
            guard let n = Int(group(o, 1) ?? ""), (1...365).contains(n) else { return false }
            return setRule(n == 1 ? .daily : .everyDays(n), p)
        }
        take(Self.everyUnit) { o, p in
            switch group(o, 1) ?? "" {
            case "other day": return setRule(.everyDays(2), p)
            case "weekday", "workday": return setRule(.weekly(Repeat.workdays), p)
            case "week": everyWeek = setRule(.weekly([today.weekday]), p); return everyWeek
            case "month": everyMonth = setRule(.monthly(today.day), p); return everyMonth
            default: return setRule(.daily, p)
            }
        }

        // ---- Date ----
        func setDate(_ d: Day?, _ phrase: String) -> Bool {
            guard datePhrase == nil, let d else { return false }
            date = d; datePhrase = phrase
            return true
        }
        take(Self.iso) { o, p in setDate(Day(group(o, 1) ?? ""), p) }
        // "in 2 hours" is a day and a time at once.
        take(Self.inHours) { o, p in
            guard datePhrase == nil, let n = Self.count(group(o, 1)), n <= 10_000 else { return false }
            let seconds = n * (group(o, 2)!.hasPrefix("h") ? 3600 : 60)
            return at(seconds, p)
        }
        take(Self.halfHour) { _, p in datePhrase == nil && at(1800, p) }
        func at(_ seconds: Int, _ p: String) -> Bool {
            let total = now.secondOfDay / 60 * 60 + seconds
            date = today + total / 86_400
            time = ClockTime(secondOfDay: total % 86_400)
            datePhrase = p; timePhrase = p
            return true
        }
        take(Self.inDays) { o, p in
            guard let n = Self.count(group(o, 1)), n <= 1000 else { return false }
            let unit = group(o, 2)!
            return setDate(unit.hasPrefix("d") ? today + n : unit.hasPrefix("w") ? today + 7 * n : today.addingMonths(n), p)
        }
        take(Self.dayMonth) { o, p in setDate(Self.calendarDay(month: group(o, 2), day: group(o, 1), year: group(o, 3), today: today), p) }
        take(Self.monthDay) { o, p in setDate(Self.calendarDay(month: group(o, 1), day: group(o, 2), year: group(o, 3), today: today), p) }
        take(Self.next) { o, p in
            let weekend = today.weekday >= 6 ? today : today.weekStart + 5
            switch group(o, 1) ?? "" {
            case "next week": return setDate(today.weekStart + 7, p)
            case "next month": return setDate(today.addingMonths(1).withDay(1), p)
            default: return setDate(weekend, p)
            }
        }
        // The part of the day only sets a time when none is typed out.
        var part: ClockTime?
        func setPart(_ s: String?) {
            part = switch s { case "morning": ClockTime(9, 0); case "afternoon": ClockTime(15, 0); case "evening", "night": ClockTime(19, 0); default: nil }
        }
        take(Self.near) { o, p in
            let word = group(o, 1)!
            guard setDate(word.hasPrefix("to") && word != "today" && word != "tonight" || word.hasPrefix("tm") ? today + 1 : today, p) else { return false }
            setPart(word == "tonight" ? "night" : group(o, 2))
            return true
        }
        take(Self.thisPart) { o, p in
            guard setDate(today, p) else { return false }
            setPart(group(o, 1))
            return true
        }
        take(Self.weekday) { o, p in
            // A short name needs a word before it: "Sun cream" and "sat down" aren't days.
            let lead = group(o, 1), name = group(o, 2)!
            guard let w = Self.weekday(name), lead != nil || name.hasSuffix("day") else { return false }
            let ahead = (w - today.weekday + 6) % 7 + 1 // the coming one, never today
            guard setDate(lead == "next" ? today.weekStart + 6 + w : today + ahead, p) else { return false }
            setPart(group(o, 3))
            return true
        }

        // ---- Time ----
        func setTime(_ h: Int, _ m: Int, _ phrase: String) -> Bool {
            guard timePhrase == nil, (0...23).contains(h), (0...59).contains(m) else { return false }
            time = ClockTime(h, m); timePhrase = phrase
            return true
        }
        take(Self.clock12) { o, p in
            guard let h = Int(group(o, 1) ?? ""), (1...12).contains(h) else { return false }
            return setTime(h % 12 + (group(o, 3)!.hasPrefix("p") ? 12 : 0), Int(group(o, 2) ?? "0") ?? 0, p)
        }
        take(Self.clock24) { o, p in setTime(Int(group(o, 1)!) ?? 99, Int(group(o, 2)!) ?? 99, p) }
        take(Self.noon) { o, p in setTime(group(o, 1) == "noon" ? 12 : 0, 0, p) }
        // "at 9" only at the end or beside a date: "look at 3 flats" has no time in it.
        take(Self.atHour) { o, p in
            guard let h = Int(group(o, 1) ?? ""), let r = o[0].range else { return false }
            let before = work[..<r.lowerBound].last { $0 != " " }, after = work[r.upperBound...].first { $0 != " " }
            guard after.map({ ",;".contains($0) || Self.index(of: $0) != nil }) ?? true || before.flatMap(Self.index) != nil else { return false }
            return setTime((1...6).contains(h) ? h + 12 : h, 0, p) // nobody means 5 in the morning
        }

        let rest = String(work.flatMap { c -> String in
            guard let i = Self.index(of: c), i < taken.count else { return String(c) }
            return taken[i].ignored ? taken[i].phrase : " "
        })
        let clean = rest.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            .trimmingPrefix(while: { " ,;-–".contains($0) })
        let name = String(String(clean.reversed().drop { " ,;-–".contains($0) }).reversed())
        // Only a date so far ("tomorrow"): that's still the title, until something is said to do.
        guard !name.isEmpty, rulePhrase != nil || datePhrase != nil || timePhrase != nil else {
            (date, time, rule, datePhrase, timePhrase, rulePhrase) = (nil, nil, nil, nil, nil, nil)
            return
        }
        title = name

        // A part of the day already gone ("tonight" at 22:00) keeps the day and drops the reminder.
        if time == nil, let part, let day = date, day > today || part > now { time = part; timePhrase = datePhrase }
        // "every week" and "every month" count from the day given.
        if let date { if everyWeek { rule = .weekly([date.weekday]) } else if everyMonth { rule = .monthly(date.day) } }
        // No day typed: the first one that fits and isn't past.
        if date == nil {
            let first = time.map { $0 <= now } == true ? today + 1 : today
            switch rule {
            case .weekly, .monthly: date = rule!.next(after: first - 1)
            default: date = first
            }
        }
    }

    // ---- Words ----

    private static func mark(_ i: Int) -> Character { Character(Unicode.Scalar(0xE000 + UInt32(i))!) }
    private static func index(of c: Character) -> Int? {
        guard let v = c.unicodeScalars.first?.value, (0xE000..<0xE040).contains(v) else { return nil }
        return Int(v - 0xE000)
    }

    private static func count(_ s: String?) -> Int? { s == "a" || s == "an" ? 1 : s.flatMap { Int($0) } }

    private static func weekday(_ s: some StringProtocol) -> Int? {
        ["mon", "tue", "wed", "thu", "fri", "sat", "sun"].firstIndex(of: String(s.prefix(3)).lowercased()).map { $0 + 1 }
    }

    private static func weekdays(in s: String) -> Set<Int>? {
        let days = Set(s.split { !$0.isLetter }.filter { $0 != "and" }.compactMap { weekday($0) })
        return days.isEmpty ? nil : days
    }

    /// The coming such day: one already past this year is next year's.
    private static func calendarDay(month: String?, day: String?, year: String?, today: Day) -> Day? {
        let names = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]
        guard let month, let m = names.firstIndex(of: String(month.prefix(3))), let d = day.flatMap({ Int($0) }), d >= 1 else { return nil }
        func make(_ y: Int) -> Day? { d <= Day(y, m + 1, 1).lengthOfMonth ? Day(y, m + 1, d) : nil }
        if let y = year.flatMap({ Int($0) }) { return make(y) }
        if let this = make(today.year), this >= today { return this }
        return make(today.year + 1)
    }

    private static let dayName = "(?:mon(?:day)?|tue(?:s(?:day)?)?|wed(?:nesday)?|thu(?:rs(?:day)?)?|fri(?:day)?|sat(?:urday)?|sun(?:day)?)"
    private static let monthName = "(jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|june?|july?|aug(?:ust)?|sept?(?:ember)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)"
    private static let partName = "(?: +(morning|afternoon|evening|night))?"

    private static func rx(_ s: String) -> Regex<AnyRegexOutput> { try! Regex(s) } // fixed patterns, all run by the tests

    // Regex isn't Sendable; these are never changed after they're made.
    nonisolated(unsafe) private static let everyDays = rx("\\b(?:on +)?every +(\(dayName)(?:(?: *, *| +and +| *, *and +)\(dayName))*)\\b")
    nonisolated(unsafe) private static let everyN = rx("\\bevery +(\\d{1,3}) +days?\\b")
    nonisolated(unsafe) private static let everyUnit = rx("\\bevery +(other day|weekday|workday|week|month|day)\\b")
    nonisolated(unsafe) private static let iso = rx("\\b(?:on +|by +)?(\\d{4}-\\d{2}-\\d{2})\\b")
    nonisolated(unsafe) private static let inHours = rx("\\bin +(an?|\\d{1,4}) *(minutes?|mins?|hours?|hrs?|h)\\b")
    nonisolated(unsafe) private static let halfHour = rx("\\bin +half +an +hour\\b")
    nonisolated(unsafe) private static let inDays = rx("\\bin +(an?|\\d{1,3}) +(days?|weeks?|months?)\\b")
    nonisolated(unsafe) private static let monthDay = rx("\\b(?:on +|by +)?\(monthName) +(\\d{1,2})(?:st|nd|rd|th)?(?:,? +(20\\d\\d))?\\b(?!:)")
    nonisolated(unsafe) private static let dayMonth = rx("\\b(?:on +|by +)?(?:the +)?(\\d{1,2})(?:st|nd|rd|th)?(?: +of)? +\(monthName)(?: +(20\\d\\d))?\\b(?!:)")
    nonisolated(unsafe) private static let next = rx("\\b(next week|next month|(?:this |on the |at the )weekend)\\b")
    nonisolated(unsafe) private static let near = rx("\\b(?:by +)?(today|tonight|tomorrow|tmrw|tmr)\(partName)\\b")
    nonisolated(unsafe) private static let thisPart = rx("\\bthis +(morning|afternoon|evening)\\b")
    nonisolated(unsafe) private static let weekday = rx("\\b(?:(on|by|next|this) +)?(\(dayName))\(partName)\\b")
    nonisolated(unsafe) private static let clock12 = rx("\\b(?:at +|by +)?(\\d{1,2})(?:[:.](\\d{2}))? *(am|pm)\\b")
    nonisolated(unsafe) private static let clock24 = rx("\\b(?:at +|by +)?(\\d{1,2}):(\\d{2})\\b(?!:)")
    nonisolated(unsafe) private static let noon = rx("\\b(?:at +)(noon|midnight)\\b")
    nonisolated(unsafe) private static let atHour = rx("\\bat +(\\d{1,2})\\b(?![:.]\\d)")
}
