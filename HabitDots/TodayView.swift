import Foundation
import SwiftUI
import HabitData
import HabitDesign
import HabitDomain

/// HabitKit-like home, as on Android: round buttons on top (settings | add), the page title,
/// habit cards, and a floating glass pill at the bottom that switches between Habits and the Inbox.
struct TodayView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette
    @State private var inbox = false
    @State private var adding = false
    @State private var taskSheet: Task?
    @State private var settings = false
    @State private var path: [Int64] = []
    // From a card's long-press menu.
    @State private var editHabit: Tracker?
    @State private var shareHabit: Tracker?
    @State private var shareYear = false
    @State private var noteHabit: Tracker?
    @State private var deleteHabit: Tracker?
    /// Ids top to bottom while a card is dragged; saved on drop.
    @State private var order: [Int64]?
    @State private var dragged: Int64?
    /// A drag has entered a card. onDrag also runs for a long press that only opens the menu.
    @State private var moving = false
    @Namespace private var zoom
    @Environment(\.requestReview) private var requestReview
    @AppStorage("onboarded") private var onboarded = false
    /// How far each list is scrolled: once the big title has mostly gone under the button row, the small one shows.
    @State private var habitsScrolled = false
    @State private var inboxScrolled = false
    /// The pill shrinks to the current tab while a list scrolls down (iOS 26 tab bars), back on scroll up.
    @State private var pillMini = false
    private var folded: Bool { inbox ? inboxScrolled : habitsScrolled }
    /// On launch the cards rise in one after another; cards scrolled into view later just show.
    @State private var landed = false
    /// "All done today" is up.
    @State private var allDone = false

    var body: some View {
        NavigationStack(path: $path) {
            home
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: Int64.self) { id in
                    DetailView(id: id, store: model.store, today: model.today)
                        .navigationTransition(.zoom(sourceID: id, in: zoom))
                }
        }
        .overlay {
            if let row = model.milestone {
                MilestoneView(row: row, onShare: { shareHabit = row.tracker; model.milestone = nil }, onClose: { model.milestone = nil })
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.25), value: model.milestone?.id)
        .onChange(of: model.cheer) {
            allDone = true
            _Concurrency.Task {
                try? await _Concurrency.Task.sleep(for: .seconds(2.6))
                allDone = false
            }
        }
        // After the first-run screens, once the habit has stuck: Apple's rating sheet, asked once.
        .task(id: onboarded) { if onboarded { await AskReview.maybe(store: model.store, request: requestReview) } }
        .onOpenURL { url in
            // From widgets: habitdots://habit/<id>, habitdots://inbox, habitdots://add-task, habitdots://habits.
            switch url.host() {
            case "habit": if let id = Int64(url.lastPathComponent) { inbox = false; path = [id] }
            case "inbox": path = []; inbox = true
            case "habits": path = []; inbox = false
            case "add-task": path = []; inbox = true; var t = Task(title: ""); t.dueDate = model.today; taskSheet = t
            default: break
            }
        }
        .onChange(of: model.openHabit) { _, id in
            guard let id else { return }
            path = [id]
            model.openHabit = nil
        }
        .onAppear {
            Haptics.warmUp()
            // `-open <id>` opens a habit's page on launch (screenshots, deep links later).
            let args = ProcessInfo.processInfo.arguments
            if let i = args.firstIndex(of: "-open"), i + 1 < args.count, let id = Int64(args[i + 1]) { path = [id] }
            if args.contains("-add") { adding = true }
            if args.contains("-inbox") { inbox = true }
            if args.contains("-settings") { settings = true }
            #if DEBUG
            // `-restore <path>` runs a restore on launch, to check it without tapping through Settings.
            if let i = args.firstIndex(of: "-restore"), i + 1 < args.count { try? model.restore(from: URL(fileURLWithPath: args[i + 1])) }
            if let i = args.firstIndex(of: "-milestone"), i + 1 < args.count, let n = Int(args[i + 1]) {
                model.milestone = HabitRow(tracker: Tracker(name: "Morning run", icon: "person-simple-run"), progress: [:], todayCount: 1, streak: n, mustNotMiss: false)
            }
            if args.contains("-snack") { model.snack = .init(text: "“Read 10 pages” deleted") {} }
            if let i = args.firstIndex(of: "-typedemo"), i + 1 < args.count {
                TypeDemo.lines = args[i + 1].split(separator: "|").map(String.init)
                TypeDemo.open = { var t = Task(title: ""); t.dueDate = model.today; taskSheet = t }
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { TypeDemo.open?() }
            }
            #endif
        }
    }

    private var home: some View {
        VStack(spacing: 0) {
            header
            // Habits and the Inbox sit side by side and page like Telegram's tabs: a swipe drags the
            // next page in attached to the one leaving, and the pill scrolls there.
            GeometryReader { geo in
                ScrollView(.horizontal) {
                    HStack(spacing: 0) {
                        habits.frame(width: geo.size.width).id(0)
                        InboxView(onOpen: { taskSheet = $0 }, scrolled: $inboxScrolled, pillMini: $pillMini).frame(width: geo.size.width).id(1)
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.paging)
                .scrollIndicators(.hidden)
                .scrollPosition(id: Binding<Int?>(get: { inbox ? 1 : 0 }, set: { if let v = $0 { inbox = v == 1 } }))
                .animation(.spring(response: 0.38, dampingFraction: 0.86), value: inbox)
            }
        }
        .background(palette.background)
        .overlay(alignment: .bottom) { Pill(inbox: $inbox, mini: $pillMini).padding(.bottom, 8) }
        // Passive status sits at the top, under the Dynamic Island; undo stays at the bottom.
        .overlay(alignment: .top) {
            if let status = Sync.shared.pullStatus {
                HStack(spacing: 8) {
                    if status.hasPrefix("Syncing") { ProgressView().controlSize(.small) }
                    Text(status).font(Type.labelLarge)
                }
                .foregroundStyle(glassInk(palette))
                .padding(.horizontal, 16).padding(.vertical, 10)
                .glassPanel(Capsule(), fallback: palette.ink)
                .padding(.top, 4)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: Sync.shared.pullStatus)
        .overlay(alignment: .bottom) {
            if allDone {
                AllDonePill(habits: model.rows?.count ?? 0).padding(.bottom, 76).transition(.scale(scale: 0.8, anchor: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.7), value: allDone)
        .overlay(alignment: .bottom) {
            if let snack = model.snack {
                SnackBar(text: snack.text, onUndo: snack.undo.map { undo in { undo(); model.snack = nil } })
                    .padding(.bottom, 76)
                    .id(snack.id)
            }
        }
        .animation(.snappy, value: model.snack?.id)
        .sheet(isPresented: $adding) { EditSheet(existing: nil) }
        .sheet(item: $editHabit) { EditSheet(existing: $0) }
        .sheet(item: $shareHabit) { ShareYearSheet(tracker: $0) }
        .sheet(isPresented: $shareYear) { ShareYearSheet(tracker: nil) }
        .sheet(item: $noteHabit) { t in
            NoteSheet(title: "\(t.name) · \(Words.date(model.today))", initial: "") { model.saveNote($0, of: t, on: model.today) }
        }
        .deleteHabitDialog($deleteHabit) { model.delete($0) }
        .sheet(isPresented: $settings) { SettingsSheet { id in path.append(id) } }
        .sheet(item: $taskSheet) { task in
            TaskSheet(initial: task, today: model.today, onSave: { model.save($0, style: $1) },
                      onDelete: task.id == nil ? nil : { model.delete(task) },
                      style: task.id.flatMap { model.taskStyles[$0] } ?? .normal)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                RoundIconButton(icon: "ui-gear-six", label: "Settings") { settings = true }
                // On the left: three buttons on the right would run into the folded title.
                if !inbox, model.rows?.isEmpty == false {
                    RoundIconButton(icon: "ui-share-network", label: "Share your year") { shareYear = true }.transition(.opacity)
                }
                Spacer()
                // How the cards look sits by the list it changes, not three taps away in Settings.
                if !inbox { CardStyleButton(sample: sorted.first).transition(.opacity) }
                if inbox { InboxOrderButton().transition(.opacity) }
                AddButton(label: inbox ? "New task" : "New habit") {
                    if inbox { var t = Task(title: ""); t.dueDate = model.today; taskSheet = t }
                    // A new habit past the free limit opens the paywall instead of the editor.
                    else if Store.shared.canAddHabit(activeHabits: model.rows?.count ?? 0) || Store.shared.require() { adding = true }
                }
            }
            .padding(.vertical, 8)
            .overlay {
                // Folded: the title sits small between the buttons, as a large title does on iOS.
                Text(inbox ? "Inbox" : "Habits").font(Type.titleMedium)
                    .opacity(folded ? 1 : 0).offset(y: folded ? 0 : 8)
                    .allowsHitTesting(false)
            }
        }
        .padding(.horizontal, 16)
        .animation(.spring(response: 0.35, dampingFraction: 0.9), value: folded)
    }

    private func riseOrder(_ id: Int64) -> Int { min(sorted.firstIndex { $0.id == id } ?? 0, 6) }

    private var habits: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                BigTitle(text: "Habits")
                if let rows = model.rows, rows.isEmpty { EmptyHabits { adding = true } }
                ForEach(sorted) { row in
                    HabitCard(row: row, today: model.today, cheer: model.cheer, order: riseOrder(row.id)) { model.toggle(row.tracker) }
                        .rise(landed, order: riseOrder(row.id))
                        .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: Radius.medium, style: .continuous))
                        .contentShape(RoundedRectangle(cornerRadius: Radius.medium, style: .continuous))
                        .onTapGesture { path.append(row.id) }
                        .contextMenu { menu(row) }
                        .edgeSettle()
                        // VoiceOver: one element per card; activating opens it, the Check action marks today.
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(row.tracker.name), \(row.streak) day streak")
                        .accessibilityValue(row.progress(on: model.today) >= 1 ? "Done today"
                                            : row.tracker.target > 1 ? "\(row.todayCount) of \(row.tracker.target) today" : "Not done today")
                        .accessibilityAddTraits(.isButton)
                        .accessibilityAction { path.append(row.id) }
                        .accessibilityAction(named: "Check") { model.toggle(row.tracker) }
                        // Long-press and move: the card lifts and the others make room, as on Android.
                        .onDrag {
                            dragged = row.id
                            order = sorted.map(\.id)
                            return NSItemProvider(object: "\(row.id)" as NSString)
                        }
                        .onDrop(of: [.text], delegate: Reorder(target: row.id, dragged: $dragged, moving: $moving, order: $order) { model.reorder($0) })
                        .opacity(dragged == row.id && moving ? 0.4 : 1)
                        .matchedTransitionSource(id: row.id, in: zoom) { $0.clipShape(RoundedRectangle(cornerRadius: Radius.medium, style: .continuous)) }
                        .transition(.opacity)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, 96)
            .animation(.spring(response: 0.4, dampingFraction: 0.8), value: sorted.map(\.id))
        }
        .scrollIndicators(.hidden)
        .softScrollEdges()
        .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 30 } action: { _, now in habitsScrolled = now }
        .minimizesPill($pillMini)
        .pullToSync()
        .onChange(of: model.rows != nil, initial: true) { _, loaded in
            guard loaded, !landed else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { landed = true }
        }
        // A card let go between cards (not on one) still keeps its new place.
        // ponytail: one let go outside the list stays faded until the next drag; a drop there is rare.
        .onDrop(of: [.text], delegate: Reorder(target: -1, dragged: $dragged, moving: $moving, order: $order) { model.reorder($0) })
    }

    /// The rows, in the dragged order while a card moves.
    private var sorted: [HabitRow] {
        let rows = model.rows ?? []
        guard let order else { return rows }
        return rows.sorted { (order.firstIndex(of: $0.id) ?? .max) < (order.firstIndex(of: $1.id) ?? .max) }
    }

    @ViewBuilder
    private func menu(_ row: HabitRow) -> some View {
        let yesterday = model.today - 1
        // Only to catch up on a missed day; a wrong mark is undone from the habit's calendar.
        if row.progress(on: yesterday) < 1 {
            Button { model.complete(row.tracker, on: yesterday) } label: { Label("Complete yesterday", image: "Icons/ui-calendar-check-line") }
        }
        // Sick or away: today becomes a rest day the streak steps over (again to undo).
        if row.progress(on: model.today) < 1 {
            Button { model.toggleRest(row.tracker) } label: { Label(row.resting ? "Undo rest day" : "Rest day", image: "Icons/moon") }
        }
        Button { noteHabit = row.tracker } label: { Label("Add note", image: "Icons/ui-note-pencil-line") }
        Button { editHabit = row.tracker } label: { Label("Edit", image: "Icons/ui-pencil-simple") }
        Button { shareHabit = row.tracker } label: { Label("Share", image: "Icons/ui-share-network") }
        Button { model.archive(row.tracker) } label: { Label("Archive", image: "Icons/ui-archive") }
        Button(role: .destructive) { deleteHabit = row.tracker } label: { Label("Delete", image: "Icons/ui-trash") }
    }
}

extension Tracker: @retroactive Identifiable {}

/// Moves the dragged card to where it hovers; the new order is saved on drop.
private struct Reorder: DropDelegate {
    let target: Int64
    @Binding var dragged: Int64?
    @Binding var moving: Bool
    @Binding var order: [Int64]?
    let onDone: ([Int64]) -> Void

    func dropEntered(info: DropInfo) {
        moving = true
        guard let dragged, dragged != target, var o = order,
              let from = o.firstIndex(of: dragged), let to = o.firstIndex(of: target) else { return }
        o.move(fromOffsets: [from], toOffset: to > from ? to + 1 : to)
        withAnimation(.snappy) { order = o }
        Haptics.tick()
    }

    func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: .move) }

    func performDrop(info: DropInfo) -> Bool {
        if let order { onDone(order) }
        dragged = nil
        moving = false
        // The saved order comes back through the live query; until then keep showing this one.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { order = nil }
        return true
    }
}

/// "Task done · Undo" over the bottom pill.
struct SnackBar: View {
    let text: String
    var onUndo: (() -> Void)?
    @Environment(\.palette) private var palette
    var body: some View {
        HStack(spacing: 16) {
            Text(text).font(Type.bodyMedium).lineLimit(onUndo == nil ? 2 : 1)
            Spacer(minLength: 0)
            if let onUndo { Button("Undo", action: onUndo).font(Type.labelLarge) }
        }
        .foregroundStyle(glassInk(palette))
        .padding(.leading, 18).padding(.trailing, 14).padding(.vertical, 14)
        .glassPanel(RoundedRectangle(cornerRadius: Radius.small, style: .continuous), fallback: palette.ink)
        .padding(.horizontal, 16)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }
}

extension View {
    /// Pull down to sync now, for people signed in to sync; everyone else gets no refresh control
    /// at all (and never a paywall from the gesture). `Sync.manual` has its own 10 s cooldown.
    @ViewBuilder func pullToSync() -> some View {
        if Sync.shared.signedIn && Store.shared.active { refreshable { try? await Sync.shared.manual() } }
        else { self }
    }

    /// Scrolling down past the top shrinks the pill; scrolling up, or back near the top, restores it.
    func minimizesPill(_ mini: Binding<Bool>) -> some View {
        onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { old, new in
            if new < 40 { if mini.wrappedValue { mini.wrappedValue = false } }
            else if new - old > 6 { if !mini.wrappedValue { mini.wrappedValue = true } }
            else if old - new > 6 { if mini.wrappedValue { mini.wrappedValue = false } }
        }
    }
}

/// The large page title, first in the list so it scrolls away under the button row. It used to sit
/// in the header and fold to zero height, which resized the list: a short list then bounced between
/// folded and unfolded and shook.
struct BigTitle: View {
    let text: String
    var body: some View {
        Text(text).font(Type.titleLarge)
            .frame(maxWidth: .infinity, minHeight: 36, alignment: .topLeading)
            .accessibilityAddTraits(.isHeader)
    }
}

struct EmptyHabits: View {
    let onAdd: () -> Void
    @Environment(\.palette) private var palette
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Every day is a dot").font(Type.titleMedium)
            Text("Add a habit and check it off each day. Start with your own or pick one below.")
                .font(Type.bodyMedium).foregroundStyle(palette.dim)
            Button("New habit", action: onAdd).font(Type.labelLarge).padding(.top, 6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 24)
    }
}
