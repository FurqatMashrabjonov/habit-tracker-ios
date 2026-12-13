import Testing
@testable import HabitDomain

@Suite struct QuickAddTests {
    let today = Day(2026, 12, 13) // a Sunday
    let now = ClockTime(16, 57)

    func read(_ s: String, ignoring: Set<String> = []) -> QuickAdd { QuickAdd(s, today: today, now: now, ignoring: ignoring) }

    @Test(arguments: [
        // text, title, date, time, repeat
        ("Call mom tomorrow", "Call mom", "2026-12-14", nil, nil),
        ("Call mom tomorrow 14:43", "Call mom", "2026-12-14", "14:43", nil),
        ("tomorrow at 9 call mom", "call mom", "2026-12-14", "09:00", nil),
        ("Call mom 18:30", "Call mom", "2026-12-13", "18:30", nil),
        ("Call mom 14:43", "Call mom", "2026-12-14", "14:43", nil), // gone today
        ("Call mom today 14:43", "Call mom", "2026-12-13", "14:43", nil), // said today
        ("Gym at 7pm", "Gym", "2026-12-13", "19:00", nil),
        ("Gym 7 pm friday", "Gym", "2026-12-18", "19:00", nil),
        ("Gym at 7:30 PM", "Gym", "2026-12-13", "19:30", nil),
        ("Lunch tomorrow at 12pm", "Lunch", "2026-12-14", "12:00", nil),
        ("Flight at 12am", "Flight", "2026-12-14", "00:00", nil),
        ("Tea at 5", "Tea", "2026-12-13", "17:00", nil),
        ("Lunch at noon tomorrow", "Lunch", "2026-12-14", "12:00", nil),
        ("Pay rent on Friday", "Pay rent", "2026-12-18", nil, nil),
        ("Plan on Sunday", "Plan", "2026-12-20", nil, nil), // the coming one, not today
        ("Pay rent next monday", "Pay rent", "2026-12-14", nil, nil),
        ("Pay rent next fri", "Pay rent", "2026-12-18", nil, nil),
        ("Dentist Dec 20 at 15:00", "Dentist", "2026-12-20", "15:00", nil),
        ("Dentist 20 December", "Dentist", "2026-12-20", nil, nil),
        ("Dentist on the 3rd of January", "Dentist", "2027-01-03", nil, nil),
        ("Taxes March 1st, 2028", "Taxes", "2028-03-01", nil, nil),
        ("Renew 2027-02-03", "Renew", "2027-02-03", nil, nil),
        ("Buy milk in 2 hours", "Buy milk", "2026-12-13", "18:57", nil),
        ("Buy milk in 20 minutes", "Buy milk", "2026-12-13", "17:17", nil),
        ("Check oven in half an hour", "Check oven", "2026-12-13", "17:27", nil),
        ("Call back in 8 hours", "Call back", "2026-12-14", "00:57", nil),
        ("Report in 3 days", "Report", "2026-12-16", nil, nil),
        ("Report in a week", "Report", "2026-12-20", nil, nil),
        ("Report next week", "Report", "2026-12-14", nil, nil),
        ("Meeting tonight", "Meeting", "2026-12-13", "19:00", nil),
        ("Meeting tonight at 8pm", "Meeting", "2026-12-13", "20:00", nil),
        ("Run tomorrow morning", "Run", "2026-12-14", "09:00", nil),
        ("Coffee this morning", "Coffee", "2026-12-13", nil, nil), // gone: the day stays
        ("Stretch every day at 9", "Stretch", "2026-12-14", "09:00", "D"),
        ("every day at 9 stretch", "stretch", "2026-12-14", "09:00", "D"),
        ("Water plants every monday and thursday", "Water plants", "2026-12-14", nil, "W1,4"),
        ("Gym every mon, wed, fri 18:00", "Gym", "2026-12-14", "18:00", "W1,3,5"),
        ("Standup every weekday 10:00", "Standup", "2026-12-14", "10:00", "W1,2,3,4,5"),
        ("Laundry every 3 days", "Laundry", "2026-12-13", nil, "N3"),
        ("Laundry every other day", "Laundry", "2026-12-13", nil, "N2"),
        ("Review every week on friday", "Review", "2026-12-18", nil, "W5"),
        ("Rent every month", "Rent", "2026-12-13", nil, "M13"),
        ("Call mom, tomorrow", "Call mom", "2026-12-14", nil, nil),
    ] as [(String, String, String, String?, String?)])
    func reads(_ c: (String, String, String, String?, String?)) {
        let r = read(c.0)
        #expect(r.title == c.1)
        #expect(r.date?.description == c.2)
        #expect(r.time?.description == c.3)
        #expect(r.rule?.encode() == c.4)
    }

    @Test(arguments: ["Read 10 pages", "Buy 2 milk", "Finish chapter 3", "Score 3:2", "May plan", "Sun cream", "He sat down",
                      "Look at 3 flats", "I am 10", "Mondays book", "Every moment", "Feb 31 plan", "25:00", "Meet at 45", "tomorrow", "every day", "", "  "])
    func leavesAlone(_ s: String) {
        let r = read(s)
        #expect(r.title == s)
        #expect(r.date == nil && r.time == nil && r.rule == nil)
    }

    @Test func ignoredPhraseStaysInTheTitle() {
        let r = read("Friday night playlist")
        #expect(r.title == "playlist" && r.datePhrase == "Friday night" && r.timePhrase == "Friday night")
        let kept = read("Friday night playlist", ignoring: ["Friday night"])
        #expect(kept.title == "Friday night playlist" && kept.date == nil && kept.time == nil)
        let half = read("Watch Friday tomorrow 20:00", ignoring: ["Friday"])
        #expect(half.title == "Watch Friday" && half.date == today + 1 && half.time == ClockTime(20, 0))
        // An ignored repeat isn't read as a plain day instead.
        #expect(read("Say every monday", ignoring: ["every monday"]).date == nil)
    }

    @Test func impliedDate() {
        #expect(read("Call 14:43").dateImplied)
        #expect(!read("Call tomorrow 14:43").dateImplied)
        #expect(!read("Call").dateImplied)
    }
}
