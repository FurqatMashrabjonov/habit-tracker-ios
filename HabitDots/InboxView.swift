import SwiftUI
import HabitData
import HabitDesign
import HabitDomain

/// Tasks next to the habits: today large and first, this evening's under it, then the days to come as one
/// quiet list, and the ones with no date folded away. A row swiped left asks when; held, it is dragged.
struct InboxView: View {
    let onOpen: (Task) -> Void
    var scrolled: Binding<Bool> = .constant(false)
    var pillMini: Binding<Bool> = .constant(false)
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette
    @SceneStorage("inbox.doneOpen") private var showDone = false
    @SceneStorage("inbox.noDateOpen") private var showNoDate = false
    /// Shared with the Inbox widget, so both list in the same order (Android 1.2.4).
    @AppStorage(InboxOrder.key, store: Shared.defaults) private var todayFirst = false
    @State private var asking: Task?
    /// The task in the finger's hold, and where it would land.
    @State private var held: Task?
    @State private var aim: Aim?
    struct Aim: Equatable { let place: InboxPlace, before: Int64? }

    var body: some View {
        let today = model.today
        let tasks = model.tasks
        let sections = model.plan.sections(tasks, today: today, todayFirst: todayFirst)
        let items = items(sections, today: today)
        ScrollViewReader { list in
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                BigTitle(text: "Today")
                Text(today.start.formatted(.dateTime.weekday(.wide).day().month(.wide))).font(Type.bodyMedium).foregroundStyle(palette.dim)
                    .padding(.bottom, 8)
                if tasks.isEmpty {
                    EmptyInbox { var t = Task(title: ""); t.dueDate = today; onOpen(t) }
                } else {
                    ForEach(items) { item($0) }
                }
                if model.doneCount > 0 { history(today: today) }
            }
            .padding(.horizontal, 16).padding(.top, 4).padding(.bottom, 96)
            .animation(.spring(response: 0.4, dampingFraction: 0.85), value: items.map(\.id))
            .animation(.spring(response: 0.4, dampingFraction: 0.85), value: model.doneTasks.map(\.id))
        }
        .scrollIndicators(.hidden)
        .softScrollEdges()
        .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 30 } action: { _, now in scrolled.wrappedValue = now }
        .minimizesPill(pillMini)
        .pullToSync()
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { Flight.shared.listTop = $0 }
        // A task on its way here: bring its row into sight to land on.
        .onChange(of: tasks.map(\.id)) {
            guard let task = tasks.first(where: { $0.createdAt == Flight.shared.flying }) else { return }
            if task.dueDate == nil { showNoDate = true } // folded, it would have nowhere to land
            _Concurrency.Task {
                try? await _Concurrency.Task.sleep(for: .milliseconds(50)) // the list lays the row out, if it's near
                if Flight.shared.rowInSight { return }
                // Far down, the row doesn't exist until its group is on screen.
                if Flight.shared.row == nil {
                    withAnimation(.snappy(duration: 0.3)) { list.scrollTo("task \(task.id ?? 0)", anchor: .center) }
                    for _ in 0..<20 where Flight.shared.row == nil { try? await _Concurrency.Task.sleep(for: .milliseconds(20)) }
                }
                withAnimation(.snappy(duration: 0.35)) { list.scrollTo("task \(task.id ?? 0)", anchor: UnitPoint(x: 0.5, y: 0.45)) }
            }
        }
        }
        .onChange(of: todayFirst) { model.plan.clearOrder() } // the menu's order, not what was dragged before
        .sheet(item: $asking) { task in
            WhenSheet(task: task, place: model.plan.place(task, today: today), today: today) { model.move(task, to: $0) }
        }
    }

    private func title(_ text: String) -> some View {
        Text(text).font(Type.titleMedium).padding(.top, 22).padding(.bottom, 2).accessibilityAddTraits(.isHeader)
    }

    /// A section title that opens and closes, with how many are inside.
    private func fold(_ text: String, count: Int, open: Bool, toggle: @escaping () -> Void) -> some View {
        Button { withAnimation(.snappy) { toggle() } } label: {
            HStack(spacing: 6) {
                Text(text).font(Type.titleMedium)
                Text("\(count)").font(Type.labelLarge).foregroundStyle(palette.dim)
                Spacer()
                Image("Icons/ui-caret-down").resizable().frame(width: 18, height: 18)
                    .foregroundStyle(palette.dim)
                    .rotationEffect(.degrees(open ? 0 : -90))
            }
            .padding(.top, 22).padding(.bottom, 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(open ? .isSelected : [])
    }

    /// One line of the list. A single run of them, so a task moved to another section stays the same row:
    /// it slides there instead of leaving one list and turning up in the next.
    private struct Item: Identifiable {
        enum Kind { case title(String), row(Task, index: Int), empty(String), noDate(Int, open: Bool) }
        let id: String
        let kind: Kind
        let place: InboxPlace
        var tasks: [Task] = []
    }

    private func items(_ sections: [(place: InboxPlace, tasks: [Task])], today: Day) -> [Item] {
        let by = Dictionary(uniqueKeysWithValues: sections.map { ($0.place, $0.tasks) })
        var out: [Item] = []
        func add(_ place: InboxPlace, empty: String) {
            let tasks = by[place] ?? []
            if tasks.isEmpty { out.append(Item(id: "empty \(place)", kind: .empty(empty), place: place)) }
            for (i, t) in tasks.enumerated() { out.append(Item(id: "task \(t.id ?? 0)", kind: .row(t, index: i), place: place, tasks: tasks)) }
        }
        add(.today, empty: by[.evening] == nil ? "All clear for today" : "Nothing before the evening")
        // While a task is held every place it can go is there, empty or not.
        if by[.evening] != nil || held != nil {
            out.append(Item(id: "evening", kind: .title("This evening"), place: .evening))
            add(.evening, empty: "Drop here for tonight")
        }
        let days = Set(sections.compactMap { if case .day(let d) = $0.place { d } else { nil } } + (held == nil ? [] : (1...6).map { today + $0 })).sorted()
        if !days.isEmpty { out.append(Item(id: "next", kind: .title("Next"), place: .day(today + 1))) }
        for d in days { add(.day(d), empty: Self.day(d, today: today)) }
        let undated = by[.noDate]?.count ?? 0, droppable = held.map { $0.repeat == nil } ?? false
        if undated > 0 || droppable {
            // Nothing but undated tasks: folded, the page would look empty.
            let open = showNoDate || undated == model.tasks.count
            out.append(Item(id: "noDate", kind: .noDate(undated, open: open), place: .noDate))
            if open || droppable { add(.noDate, empty: "Drop here for no date") }
        }
        return out
    }

    @ViewBuilder
    private func item(_ item: Item) -> some View {
        switch item.kind {
        case .title(let text): title(text)
        case .noDate(let n, let open): fold("No date", count: n, open: open) { showNoDate.toggle() }
        case .empty(let text):
            Text(text).font(Type.bodyMedium).foregroundStyle(palette.dim)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .background(aim?.place == item.place ? palette.tile : .clear, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .onDrop(of: [.text], delegate: Drop(view: self, place: item.place, items: [], index: 0))
        case .row(let task, let i):
            TaskRow(task: task, today: model.today, onComplete: { model.complete(task) }, onOpen: { onOpen(task) }, onWhen: { asking = task })
                .overlay(alignment: .top) { if aim == Aim(place: item.place, before: task.id) { DropLine() } }
                .overlay(alignment: .bottom) { if i == item.tasks.count - 1, aim == Aim(place: item.place, before: nil) { DropLine() } }
                .lands(task)
                .onDrag {
                    Haptics.tick()
                    held = task
                    return HeldItem { held = nil; aim = nil }
                } preview: {
                    Text(task.title).font(Type.bodyLarge).lineLimit(1).foregroundStyle(palette.ink)
                        .padding(.horizontal, 16).padding(.vertical, 11).background(palette.surfaceLow)
                }
                .onDrop(of: [.text], delegate: Drop(view: self, place: item.place, items: item.tasks, index: i))
                .transition(.opacity)
        }
    }

    /// Over a row: above its middle the task lands before it, below after it.
    private struct Drop: DropDelegate {
        let view: InboxView
        let place: InboxPlace
        let items: [Task]
        let index: Int

        private func target(_ y: CGFloat) -> Aim {
            // ponytail: half of a one-line row; a two-line row's middle sits a little lower
            let at = y < 23 ? index : index + 1
            return Aim(place: place, before: at < items.count ? items[at].id : nil)
        }
        func validateDrop(info: DropInfo) -> Bool { view.held != nil && !(place == .noDate && view.held?.repeat != nil) }
        func dropUpdated(info: DropInfo) -> DropProposal? {
            let to = target(info.location.y)
            if view.aim != to { view.aim = to }
            return DropProposal(operation: .move)
        }
        func dropExited(info: DropInfo) { if view.aim?.place == place { view.aim = nil } }
        func performDrop(info: DropInfo) -> Bool {
            guard let task = view.held, let id = task.id else { return false }
            let to = target(info.location.y)
            var row = items.compactMap(\.id)
            if to.before != id { // dropped where it was: nothing moves
                row.removeAll { $0 == id }
                row.insert(id, at: to.before.flatMap { row.firstIndex(of: $0) } ?? row.count)
            }
            view.held = nil
            view.aim = nil
            view.model.move(task, to: place, row: row)
            return true
        }
    }

    /// "Tomorrow", "Fri 25" within the week, "Jan 14" after it.
    static func day(_ d: Day, today: Day) -> String {
        if d == today + 1 { return "Tomorrow" }
        return d < today + 7 ? d.start.formatted(.dateTime.weekday(.abbreviated)) + " \(d.day)" : d.start.formatted(.dateTime.month(.abbreviated).day())
    }
}

/// Where a dragged task would land.
private struct DropLine: View {
    @Environment(\.palette) private var palette
    var body: some View { Capsule().fill(palette.ink).frame(height: 2) }
}

/// What a drag carries. iOS doesn't tell SwiftUI (before 26) that a drag was let go of outside a drop
/// target, but it lets go of this then.
private final class HeldItem: NSItemProvider, @unchecked Sendable {
    private var end: (@MainActor () -> Void)?
    convenience init(end: @escaping @MainActor () -> Void) {
        self.init()
        registerObject("task" as NSString, visibility: .ownProcess)
        self.end = end
    }
    deinit { if let end { DispatchQueue.main.async { end() } } }
}

extension InboxView {
    /// What's been done, by day, at the bottom; older days load as they scroll into view.
    @ViewBuilder
    func history(today: Day) -> some View {
        fold("Done", count: model.doneCount, open: showDone) { showDone.toggle() }
        if showDone {
            let days = Dictionary(grouping: model.doneTasks) { Day.from(millis: $0.completedAt ?? 0) }
            ForEach(days.keys.sorted(by: >), id: \.self) { day in
                VStack(alignment: .leading, spacing: 2) {
                    Text(Words.longDate(day, today: today)).font(Type.labelLarge).foregroundStyle(palette.dim).padding(.top, 8)
                    VStack(spacing: 0) {
                        ForEach(days[day] ?? []) { task in
                            DoneRow(task: task, onReopen: { model.reopen(task) }, onOpen: { onOpen(task) })
                        }
                    }
                }
                .transition(.opacity)
            }
            // The end of what's loaded came into view: load the next page.
            if model.doneTasks.count < model.doneCount {
                Color.clear.frame(height: 1).onAppear { model.moreDone() }.id(model.doneTasks.count)
            }
        }
    }
}

/// A done task in the history: struck through; its filled check takes it back to the Inbox.
struct DoneRow: View {
    let task: Task
    let onReopen: () -> Void
    let onOpen: () -> Void
    @Environment(\.palette) private var palette
    var body: some View {
        HStack(spacing: 12) {
            CheckButton(done: true, size: 28, onTap: onReopen)
                .opacity(0.5)
                .accessibilityLabel("Not done: \(task.title)")
            Text(task.title).font(Type.bodyLarge).foregroundStyle(palette.dim).strikethrough().lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
        .onTapGesture(perform: onOpen)
    }
}

/// An empty Inbox: a short row of done dots and one quiet line, instead of a bare "No tasks".
struct EmptyInbox: View {
    var onAdd: (() -> Void)? = nil
    @Environment(\.palette) private var palette
    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 6) {
                ForEach(0..<7, id: \.self) { i in
                    Circle().fill(i < 6 ? palette.ink : palette.tint).frame(width: 10, height: 10)
                }
            }
            .accessibilityHidden(true)
            VStack(spacing: 4) {
                Text("All clear").font(Type.titleMedium)
                Text("Something to do once? Add it here.").font(Type.bodyMedium).foregroundStyle(palette.dim)
            }
            if let onAdd {
                Button(action: onAdd) {
                    Text("New task").font(Type.titleSmall).foregroundStyle(palette.onInk)
                        .padding(.horizontal, 20).padding(.vertical, 10)
                        .background(palette.ink, in: Capsule())
                }
                .buttonStyle(Bouncy(scale: 0.95))
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.top, 72)
    }
}

/// Tapping the check plays it first, then the task leaves the list (or moves on, when it repeats).
struct TaskRow: View {
    let task: Task
    let today: Day
    let onComplete: () -> Void
    let onOpen: () -> Void
    /// Swiped left. (Right is the way back to the habits.)
    var onWhen: (() -> Void)? = nil
    @State private var pulled: CGFloat = 0
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    /// None for the row in flight: it is drawn in a window of its own, which inherits nothing.
    @Environment(Confetti.self) private var confetti: Confetti?
    @State private var completing = false
    /// Where the check is, for the burst; a plain box, so scrolling redraws nothing.
    @State private var place = Place()
    private final class Place { var check = CGRect.zero }
    /// Pulled this far, letting go asks when.
    private static let far: CGFloat = 64

    var body: some View {
        let now = Calendar.current.dateComponents([.hour, .minute], from: Date())
        let overdue = task.overdue(today: today, now: ClockTime(now.hour ?? 0, now.minute ?? 0))
        let meta = [
            task.dueDate.flatMap { $0 == today ? nil : $0 < today ? "from \($0.start.formatted(.dateTime.month(.abbreviated).day()))" : InboxView.day($0, today: today) },
            task.dueTime?.description,
            Repeat.decode(task.repeat).map { Words.repeat($0) },
        ].compactMap { $0 }.joined(separator: "  ·  ")
        HStack(spacing: 12) {
            CheckButton(done: completing, size: 28) {
                guard !completing else { return }
                completing = true
                confetti?.fire(at: CGPoint(x: place.check.midX, y: place.check.midY))
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.52) { onComplete() }
            }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { place.check = $0 }
            .accessibilityLabel("Complete \(task.title)")
            let title = Text(task.title).font(Type.bodyLarge).strikethrough(completing)
            if meta.isEmpty { title.lineLimit(2); Spacer(minLength: 0) } else {
                let note = HStack(spacing: 5) {
                    if task.dueTime != nil, let style = task.id.flatMap({ app.taskStyles[$0] }) {
                        StyleGlyph(style: style, size: 13).accessibilityHidden(false).accessibilityLabel("\(style.label) reminder")
                    }
                    // A reminder gone by today is bold ink, never red: the app stays black and white.
                    Text(meta).font(overdue && task.dueDate == today ? Type.text(12, .bold) : Type.labelMedium)
                }
                .foregroundStyle(overdue && task.dueDate == today ? palette.ink : palette.dim)
                // Beside the title; under it when both don't fit.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) { title.lineLimit(1); Spacer(minLength: 0); note.lineLimit(1) }
                    VStack(alignment: .leading, spacing: 1) { title.lineLimit(2); note }.frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(.vertical, 6)
        .frame(minHeight: 46)
        .background { if pulled < 0 { palette.background } }
        .offset(x: pulled)
        .background(alignment: .trailing) {
            if pulled < 0 {
                Text("When").font(Type.labelLarge).foregroundStyle(-pulled > Self.far ? palette.onInk : palette.ink)
                    .frame(maxHeight: .infinity).frame(width: max(-pulled - 8, 0)).clipped()
                    .background(-pulled > Self.far ? palette.ink : palette.tile, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .padding(.vertical, 2)
            }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: -pulled > Self.far) { _, now in now }
        .opacity(completing ? 0.45 : 1)
        .animation(.easeOut(duration: 0.4), value: completing)
        .contentShape(Rectangle())
        .onTapGesture(perform: onOpen)
        .gesture(SwipeLeft { x, ended in
            guard let onWhen, !completing else { return }
            if ended {
                if -pulled > Self.far { onWhen() }
                withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { pulled = 0 }
            } else {
                pulled = x > -110 ? min(x, 0) : -110 + (x + 110) * 0.25
            }
        })
        .accessibilityAction(named: "Change the day") { onWhen?() }
        .onChange(of: task.dueDate) { _, _ in completing = false } // a repeating task came back with its next date
        // Undo brings the task back: the row may be the same view, so the check plays again from open.
        .onChange(of: task.done) { _, done in if !done { completing = false } }
        .onAppear { completing = false }
    }
}

/// Todoist-style quick add / edit: a small card above the keyboard with the title and chips for
/// date, time and repeat, and send at the end. "Call mom tomorrow 14:43" fills the chips as it's typed.
struct TaskSheet: View {
    let initial: Task
    let today: Day
    let onSave: (Task, ReminderStyle) -> Void
    let onDelete: (() -> Void)?
    /// How its reminder rings.
    @State var style: ReminderStyle = .normal
    @State private var title = ""
    @State private var date: Day?
    @State private var time: ClockTime?
    @State private var rule: Repeat?
    /// The day was picked from the menu (or is the saved task's), so a typed time alone doesn't move it.
    @State private var datePicked = false
    /// Phrases the user took back: they stay in the title.
    @State private var kept: Set<String> = []
    @State private var field = CGRect.zero
    @State private var pickingDate = false
    @State private var pickingTime = false
    @State private var pickingDays = false
    @FocusState private var focused: Bool
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var palette

    private var canSave: Bool { !title.trimmingCharacters(in: .whitespaces).isEmpty }

    private var typed: QuickAdd {
        let now = Calendar.current.dateComponents([.hour, .minute], from: Date())
        return QuickAdd(title, today: today, now: ClockTime(now.hour ?? 0, now.minute ?? 0), ignoring: kept)
    }

    /// What the chips show and save writes: typed words win over the pickers.
    private func due(_ q: QuickAdd) -> Day? { q.dateImplied && datePicked ? date ?? q.date : q.date ?? date }

    private func keep(_ phrase: String) {
        Haptics.tick()
        kept.insert(phrase)
    }

    var body: some View {
        let typed = typed, due = due(typed)
        VStack(alignment: .leading, spacing: 10) {
            TextField("e.g. Call mom tomorrow 14:30", text: $title)
                .font(Type.titleMedium)
                .focused($focused)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { field = $0 }
                .submitLabel(.done)
                .onSubmit(save)
                .onChange(of: title) { _, v in if v.count > textMax { title = String(v.prefix(textMax)) } }
            HStack(spacing: 8) {
                if let onDelete {
                    Button { onDelete(); dismiss() } label: {
                        Image("Icons/ui-trash").resizable().frame(width: 20, height: 20).foregroundStyle(palette.error)
                    }
                    .accessibilityLabel("Delete")
                }
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        if let phrase = typed.datePhrase, let due {
                            TypedChip(label: Words.due(due, today: today), phrase: phrase) { keep(phrase) }
                        } else {
                            Menu {
                                Button("Today") { date = today; datePicked = true }
                                Button("Tomorrow") { date = today + 1; datePicked = true }
                                Button("Pick a date…") { pickingDate = true }
                                Button("No date") { date = nil; datePicked = false }
                            } label: { Chip(label: due.map { Words.due($0, today: today) } ?? "Date", icon: "ui-calendar-blank", active: due != nil) }
                        }
                        if let phrase = typed.timePhrase, let time = typed.time {
                            TypedChip(label: time.description, phrase: phrase) { keep(phrase) }
                        } else {
                            Button { pickingTime = true } label: { Chip(label: time?.description ?? "Reminder", icon: "ui-bell", active: time != nil) }
                        }
                        if Alarms.available, (typed.time ?? time) != nil {
                            Menu {
                                Picker("Reminder style", selection: $style) {
                                    ForEach(ReminderStyle.allCases, id: \.self) { Text($0.label) }
                                }
                            } label: {
                                HStack(spacing: 6) {
                                    StyleGlyph(style: style, size: 18)
                                    Text(style.label).font(Type.labelLarge)
                                }
                                .foregroundStyle(palette.ink)
                                .padding(.horizontal, 12).padding(.vertical, 8)
                                .background(palette.tile, in: Capsule())
                            }
                            .accessibilityLabel("Reminder style, \(style.label)")
                            .onChange(of: style) { _, s in if s == .loud { _Concurrency.Task { _ = await Alarms.askPermission() } } }
                            .transition(.scale(scale: 0.85).combined(with: .opacity))
                        }
                        if let phrase = typed.rulePhrase, let rule = typed.rule {
                            TypedChip(label: Words.repeat(rule), phrase: phrase) { keep(phrase) }
                        } else { Menu {
                            let anchor = due ?? today
                            Button("Doesn't repeat") { rule = nil }
                            ForEach([Repeat.daily, .weekly(Repeat.workdays), .weekly([anchor.weekday]), .monthly(anchor.day)], id: \.self) { r in
                                Button(Words.repeat(r)) { rule = r }
                            }
                            Button("Pick days…") { pickingDays = true }
                            Menu("Every N days…") {
                                ForEach(2...14, id: \.self) { n in Button("Every \(n) days") { rule = .everyDays(n) } }
                            }
                        } label: { Chip(label: rule.map { Words.repeat($0) } ?? "Repeat", icon: "ui-arrows-clockwise", active: rule != nil) } }
                    }
                    .animation(.snappy(duration: 0.25), value: typed)
                    .animation(.snappy(duration: 0.25), value: time)
                    .padding(.trailing, 24) // room for the fade, so the last chip can scroll fully into view
                }
                .scrollIndicators(.hidden)
                // The row is longer than the sheet: a fade at the end says so instead of a chip cut in half.
                .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.88), .init(color: .clear, location: 1)],
                                     startPoint: .leading, endPoint: .trailing))
                Button(action: save) {
                    // Always ink, so the sheet's one action stands out; empty, the arrow fades instead.
                    Image("Icons/ui-arrow-left").resizable().frame(width: 22, height: 22)
                        .rotationEffect(.degrees(90))
                        .foregroundStyle(palette.onInk.opacity(canSave ? 1 : 0.4))
                        .frame(width: 46, height: 46)
                        .background(palette.ink, in: Circle())
                }
                .disabled(!canSave)
                .accessibilityLabel("Save")
            }
        }
        .padding(16)
        .presentationDetents([.height(132)])
        .textCap()
        .glassSheet(fallback: palette.surfaceLow)
        .onAppear {
            title = initial.title; date = initial.dueDate; time = initial.dueTime; rule = Repeat.decode(initial.repeat)
            if initial.id != nil {
                datePicked = date != nil
                // A saved title is as the user wants it: only words added now are read.
                let q = self.typed
                kept = Set([q.datePhrase, q.timePhrase, q.rulePhrase].compactMap { $0 })
            }
            focused = true
            #if DEBUG
            if initial.id == nil, let line = TypeDemo.pop() {
                _Concurrency.Task {
                    try? await _Concurrency.Task.sleep(for: .milliseconds(700))
                    for ch in line { title.append(ch); try? await _Concurrency.Task.sleep(for: .milliseconds(85)) }
                    try? await _Concurrency.Task.sleep(for: .milliseconds(1400))
                    save()
                    try? await _Concurrency.Task.sleep(for: .milliseconds(2600))
                    if !TypeDemo.lines.isEmpty { TypeDemo.open?() }
                }
            }
            #endif
        }
        .sheet(isPresented: $pickingDate) {
            DateSheet(day: date ?? today, from: today) { date = $0; datePicked = true }
        }
        .sheet(isPresented: $pickingDays) {
            let current: Set<Int> = if case .weekly(let d) = rule { d } else { [(date ?? today).weekday] }
            WeekdaysSheet(days: current) { rule = .weekly($0) }
        }
        .sheet(isPresented: $pickingTime) {
            TimeSheet(time: time ?? ClockTime((Calendar.current.component(.hour, from: Date()) + 1) % 24, 0), style: style,
                      onStyle: { style = $0 }, onRemove: time == nil ? nil : { time = nil }) { time = $0; Reminders.askPermission() }
        }
    }

    private func save() {
        guard canSave else { return }
        var t = initial
        let typed = typed, time = typed.time ?? time, rule = typed.rule ?? rule
        t.title = typed.title.trimmingCharacters(in: .whitespaces)
        // A time or a repeat needs a day to hang on: today when none was picked.
        t.dueDate = due(typed) ?? ((time != nil || rule != nil) ? today : nil)
        t.dueTime = time
        t.repeat = rule?.encode()
        if typed.time != nil && !isTypeDemo {
            // Once the task has landed: the system's question would cover it.
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) { Reminders.askPermission() }
        }
        if initial.id == nil { Flight.shared.launch(t, today: today, from: field, palette: palette) }
        onSave(t, t.dueTime == nil ? .normal : style)
        dismiss()
    }
}

#if DEBUG
private var isTypeDemo: Bool { ProcessInfo.processInfo.arguments.contains("-typedemo") }
#else
private let isTypeDemo = false
#endif

private struct Chip: View {
    let label: String
    let icon: String
    let active: Bool
    @Environment(\.palette) private var palette
    var body: some View {
        HStack(spacing: 6) {
            Image("Icons/\(icon)").resizable().frame(width: 18, height: 18)
            Text(label).font(Type.labelLarge)
        }
        .foregroundStyle(active ? palette.ink : palette.dim)
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(palette.tile, in: Capsule())
    }
}

/// A date, time or repeat read from the title, in solid ink; a tap puts its words back in the title.
private struct TypedChip: View {
    let label: String
    let phrase: String
    let onKeep: () -> Void
    @Environment(\.palette) private var palette
    var body: some View {
        Button(action: onKeep) {
            HStack(spacing: 6) {
                Text(label).font(Type.labelLarge)
                Image("Icons/ui-x").resizable().frame(width: 14, height: 14).opacity(0.7)
            }
            .foregroundStyle(palette.onInk)
            .padding(.horizontal, 12).padding(.vertical, 8)
            .frame(minHeight: 34)
            .background(palette.ink, in: Capsule())
        }
        .buttonStyle(.plain)
        .transition(.scale(scale: 0.85).combined(with: .opacity))
        .accessibilityLabel("\(label), from “\(phrase)”")
        .accessibilityHint("Keeps the words in the title instead")
    }
}

struct DateSheet: View {
    @State var day: Day
    let from: Day
    let onPick: (Day) -> Void
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            DatePicker("", selection: Binding(
                get: { Calendar.current.date(from: DateComponents(year: day.year, month: day.month, day: day.day)) ?? Date() },
                set: { day = .from(date: $0) }
            ), displayedComponents: .date)
            .datePickerStyle(.graphical)
            .labelsHidden()
            .padding(.horizontal)
            .navigationTitle("Date")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { ConfirmButton("Set") { onPick(day); dismiss() } }
            }
        }
        .presentationDetents([.medium])
        .textCap()
    }
}

extension Task: @retroactive Identifiable {}

/// Whether today's tasks come before overdue ones, in the Inbox and its widget.
enum InboxOrder {
    static let key = "inboxTodayFirst"
}

/// The Inbox header's order menu, beside the add button where the card style button sits for habits.
struct InboxOrderButton: View {
    @AppStorage(InboxOrder.key, store: Shared.defaults) private var todayFirst = false
    @Environment(\.palette) private var palette
    var body: some View {
        Menu {
            Picker("Order", selection: $todayFirst) {
                Text("Overdue first").tag(false)
                Text("Today first").tag(true)
            }
        } label: {
            Image("Icons/ui-funnel-simple").resizable().frame(width: 22, height: 22)
                .foregroundStyle(palette.ink)
                .frame(width: 44, height: 44)
                .glassCircle(fallback: palette.tile)
        }
        .accessibilityLabel("Order")
        .onChange(of: todayFirst) { WidgetKind.reload(WidgetKind.tasks) }
    }
}
