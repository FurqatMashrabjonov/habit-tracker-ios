import SwiftUI
import StoreKit
import AuthenticationServices
import UniformTypeIdentifiers
import HabitData
import HabitDesign
import HabitDomain

/// Settings as a sheet, HabitKit-style: one list of rows, each opening its own page inside the sheet.
struct SettingsSheet: View {
    let onOpenHabit: (Int64) -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var palette
    @AppStorage("theme") private var theme = ThemeMode.system
    @State private var store = Store.shared
    @State private var noMail = false
    @State private var paywall = false
    @State private var archived: [Tracker] = []
    @State private var trash: [TrashedHabit] = []
    @AppStorage("nudge", store: Shared.defaults) private var nudge = false
    @AppStorage("nudgeAt", store: Shared.defaults) private var nudgeAt = 21 * 3600

    var body: some View {
        NavigationStack {
            Page {
                // Owned: one quiet row with the plan; the big dark card is for selling only.
                if store.active {
                    RowGroup {
                        NavRow(label: "HabitDots Pro", icon: "ui-sparkle-fill", value: store.plan.map { $0 == Store.lifetime ? "Lifetime" : "Yearly" }, pro: true) { ProPage() }
                    }
                } else {
                    ProCard { paywall = true }
                }
                if Pro.debuggable {
                    RowGroup {
                        Row(label: "Pretend Pro (debug)", chevron: false, checked: store.pretend) { store.pretend.toggle() }
                        // Runs onboarding again over the current data (its habits are added), then the paywall.
                        // Opens the paywall even while Pro is active (a synced account can carry a real purchase).
                        Row(label: "Show paywall (debug)", chevron: false) { paywall = true }
                        Row(label: "Replay onboarding (debug)", chevron: false) {
                            dismiss()
                            UserDefaults.standard.set(false, forKey: "onboarded")
                        }
                    }
                }
                GroupTitle("App")
                RowGroup {
                    NavRow(label: "Appearance", icon: "ui-palette-line", value: theme.label) { AppearancePage() }
                    NavRow(label: "Archive", icon: "ui-archive", value: "\(archived.count)") {
                        ArchivedPage(archived: archived, onUnarchive: unarchive)
                    }
                    NavRow(label: "Recently deleted", icon: "ui-trash", value: "\(trash.count)") { TrashPage() }
                }
                // Pro rows carry the Pro mark: solid while locked (a tap opens the paywall), outlined once owned.
                RowGroup {
                    if store.active {
                        NavRow(label: "Evening check-in", icon: "ui-bell", value: nudge ? ClockTime(secondOfDay: nudgeAt).description : "Off", pro: true) { NudgePage() }
                    } else {
                        Row(label: "Evening check-in", icon: "ui-bell", pro: false) { paywall = true }
                    }
                }
                GroupTitle("Data")
                RowGroup {
                    if Sync.shared.available {
                        NavRow(label: "Sync", icon: "ui-cloud", value: Sync.shared.email ?? "Off", pro: store.active) { SyncPage() }
                    }
                    NavRow(label: "Backup & restore", icon: "ui-database") { DataPage() }
                }
                GroupTitle("About")
                RowGroup {
                    if let rate = AskReview.rateURL { Row(label: "Rate on the App Store") { UIApplication.shared.open(rate) } }
                    Row(label: "Send feedback") {
                        guard let mail = AskReview.feedbackURL else { return }
                        UIApplication.shared.open(mail) { ok in if !ok { noMail = true } }
                    }
                    Row(label: "Privacy policy") { open("https://habitdots.app/privacy") }
                    Row(label: "Terms of use") { open("https://habitdots.app/terms") }
                    NavRow(label: "Open-source licenses") { LicensesPage() }
                }
                Text("HabitDots \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")")
                    .font(Type.bodySmall).foregroundStyle(palette.dim)
                    .frame(maxWidth: .infinity).padding(.top, 16)
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image("Icons/ui-x").resizable().frame(width: 18, height: 18) }.accessibilityLabel("Close")
                }
            }
        }
        .presentationDetents([.large])
        .textCap()
        .presentationCornerRadius(Radius.sheet)
        .presentationBackground(palette.surfaceLow)
        .fullScreenCover(isPresented: $paywall) { Paywall() }
        .alert("No mail app", isPresented: $noMail) { Button("OK", role: .cancel) {} } message: {
            Text("Write to hello@habitdots.app from any mail app.")
        }
        .task { await load() }
    }

    private func load() async {
        let store = model.store
        async let a = store.trackers(includeArchived: true)
        async let t = store.trash()
        archived = ((try? await a) ?? []).filter(\.archived)
        trash = (try? await t) ?? []
    }

    /// Back onto the home screen; past the free limit that's a Pro feature.
    private func unarchive(_ t: Tracker) {
        // The paywall has to be this sheet's own: one presented from the root can't show over Settings.
        guard Store.shared.canAddHabit(activeHabits: model.rows?.count ?? 0) else { paywall = true; return }
        var t = t
        t.archived = false
        let store = model.store
        _Concurrency.Task {
            do { _ = try await store.save(t) } catch { Fault.report(error, "unarchive a habit") }
            await load()
        }
    }

    private func open(_ url: String) { UIApplication.shared.open(URL(string: url)!) }
}

// --- Pages ---------------------------------------------------------------------------------------


private struct LicensesPage: View {
    var body: some View {
        Page {
            Text("""
            HabitDots is built with:

            Firebase (Auth, Cloud Firestore), GoogleSignIn and their Google dependencies: Apache License 2.0.

            GRDB.swift: MIT License.

            RevenueCat Purchases: MIT License.

            Phosphor Icons: MIT License.

            Full license texts: apache.org/licenses/LICENSE-2.0 and opensource.org/license/mit.
            """)
            .font(Type.bodyMedium)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(4)
        }
        .navigationTitle("Licenses")
    }
}

/// Only the app's theme: card styles live on the home screen, widget themes in each widget's settings.
private struct AppearancePage: View {
    @AppStorage("theme") private var theme = ThemeMode.system
    var body: some View {
        Page {
            RowGroup {
                ForEach(ThemeMode.allCases, id: \.self) { m in Row(label: m.label, chevron: false, checked: theme == m) { theme = m } }
            }
        }
        .navigationTitle("Appearance")
    }
}

private struct ArchivedPage: View {
    let archived: [Tracker]
    let onUnarchive: (Tracker) -> Void
    @Environment(\.palette) private var palette
    var body: some View {
        Page {
            if archived.isEmpty {
                Text("Nothing archived. Archived habits keep their history and leave the home screen.")
                    .font(Type.bodyMedium).foregroundStyle(palette.dim).padding(4)
            } else {
                RowGroup { ForEach(archived, id: \.uuid) { t in Row(label: t.name, icon: nil, value: "Unarchive", chevron: false) { onUnarchive(t) } } }
                Text("Tap a habit to bring it back to the home screen with its whole history.")
                    .font(Type.bodySmall).foregroundStyle(palette.dim).padding(.horizontal, 4)
            }
        }
        .navigationTitle("Archive")
    }
}

private struct TrashPage: View {
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette
    @State private var items: [TrashedHabit] = []
    @State private var restored: String?
    @State private var paywall = false
    var body: some View {
        Page {
            if !items.isEmpty {
                RowGroup {
                    ForEach(items, id: \.uuid) { item in
                        let left = max(Trash.keepDays - Int((Clock.nowMillis() - item.deletedAt) / 86_400_000), 1)
                        Row(label: item.name, value: "\(left) days left", chevron: false) {
                            // Bringing one back counts against the free limit, like unarchiving.
                            guard Store.shared.canAddHabit(activeHabits: model.rows?.count ?? 0) else { paywall = true; return }
                            _Concurrency.Task {
                                do { try await model.store.restore(item); restored = "Restored “\(item.name)”" }
                                catch { Fault.report(error, "restore a deleted habit"); restored = "Couldn't restore “\(item.name)”" }
                                items = (try? await model.store.trash()) ?? []
                            }
                        }
                    }
                }
            }
            FootNote(items.isEmpty ? "Nothing here. Deleted habits stay for 30 days." : "Tap a habit to bring it back with its whole history.")
        }
        .navigationTitle("Recently deleted")
        .fullScreenCover(isPresented: $paywall) { Paywall() }
        .task { items = (try? await model.store.trash()) ?? [] }
        .overlay(alignment: .bottom) {
            if let restored { Toast(text: restored).task { try? await _Concurrency.Task.sleep(for: .seconds(2)); self.restored = nil } }
        }
        .animation(.snappy, value: restored)
    }
}

private struct DataPage: View {
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette
    @State private var share: URL?
    @State private var importing = false
    @State private var pending: URL?
    @State private var message: String?
    @State private var copies: [Backups.Copy] = []

    var body: some View {
        Page {
            RowGroup {
                Row(label: "Back up") { share = try? Backups.exportCopy(model.store) }
                Row(label: "Restore from file") { importing = true }
                Row(label: "Export as CSV") { _Concurrency.Task { share = try? await Backups.csv(model.store) } }
            }
            GroupTitle("Automatic backups")
            if !copies.isEmpty {
                RowGroup {
                    ForEach(copies) { c in
                        Row(label: c.modified.formatted(date: .abbreviated, time: .omitted),
                            value: c.url.lastPathComponent.contains("before-restore") ? "Before restore" : nil) { pending = c.url }
                    }
                }
            }
            FootNote("Once a week a copy goes to Files › On My iPhone › HabitDots, the last five are kept. A backup from the Android app opens here too.")
        }
        .navigationTitle("Backup & restore")
        .onAppear { copies = Backups.list() }
        .sheet(item: $share) { url in ShareSheet(items: [url]).presentationDetents([.medium, .large]) }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.data, .item]) { result in
            guard case .success(let picked) = result else { return }
            do { pending = try Backups.picked(picked) } catch { message = "Not a valid backup file" }
        }
        .confirmationDialog("Restore this backup?", isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }), titleVisibility: .visible) {
            Button("Restore", role: .destructive) {
                guard let url = pending else { return }
                do { try model.restore(from: url); message = "Backup restored"; copies = Backups.list() }
                catch { Fault.report(error, "restore a backup"); message = "Couldn't restore. Nothing has changed." }
                pending = nil
            }
        } message: {
            Text("It replaces all habits, days and notes on this phone. The current data is saved to the automatic backups first, so you can go back.")
        }
        .overlay(alignment: .bottom) {
            if let message { Toast(text: message).task { try? await _Concurrency.Task.sleep(for: .seconds(2)); self.message = nil } }
        }
        .animation(.snappy, value: message)
    }
}

extension URL: @retroactive Identifiable { public var id: String { absoluteString } }

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: items, applicationActivities: nil) }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}

// --- Building blocks (Android's RowGroup / GroupTitle) -------------------------------------------

/// A scrolling settings page on the sheet's background.
struct Page<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.palette) private var palette
    var body: some View {
        ScrollView { VStack(alignment: .leading, spacing: 0) { content }.padding(.horizontal, 16).padding(.bottom, 32) }
            .background(palette.surfaceLow)
            .navigationBarTitleDisplayMode(.inline)
    }
}

/// Section title above a `RowGroup`.
struct GroupTitle: View {
    let text: String
    init(_ text: String) { self.text = text }
    @Environment(\.palette) private var palette
    var body: some View {
        Text(text.uppercased()).font(Type.labelMedium).tracking(0.4).foregroundStyle(palette.dim)
            .padding(.leading, 4).padding(.top, 16).padding(.bottom, 6)
    }
}

/// Small print under a group.
struct FootNote: View {
    let text: String
    init(_ text: String) { self.text = text }
    @Environment(\.palette) private var palette
    var body: some View { Text(text).font(Type.bodySmall).foregroundStyle(palette.dim).padding(.leading, 4).padding(.top, 8) }
}

/// Rounded group of rows with hairline dividers between them.
struct RowGroup<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.palette) private var palette
    var body: some View {
        VStack(spacing: 0) {
            Group(subviews: content) { rows in
                ForEach(Array(rows.enumerated()), id: \.offset) { i, row in
                    if i > 0 { Divider().overlay(palette.hairline).padding(.leading, 16) }
                    row
                }
            }
        }
        .background(palette.background, in: RoundedRectangle(cornerRadius: Radius.medium, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Radius.medium, style: .continuous).stroke(palette.softBorder, lineWidth: 1))
    }
}

/// A settings row: icon tile, label, optional value, and a chevron when it opens something.
struct Row: View {
    let label: String
    var icon: String? = nil
    var value: String? = nil
    var chevron = true
    var checked = false
    /// The Pro mark: nil for a free row, false while locked, true once owned.
    var pro: Bool? = nil
    let action: () -> Void
    var body: some View { Button(action: action) { RowLabel(label: label, icon: icon, value: value, chevron: chevron, checked: checked, pro: pro) }.buttonStyle(RowPress()) }
}

/// A row that pushes a page.
struct NavRow<Destination: View>: View {
    let label: String
    var icon: String? = nil
    var value: String? = nil
    var pro: Bool? = nil
    @ViewBuilder let destination: () -> Destination
    var body: some View {
        NavigationLink(destination: destination) { RowLabel(label: label, icon: icon, value: value, chevron: true, checked: false, pro: pro) }.buttonStyle(RowPress())
    }
}

/// The Pro mark: solid with a sparkle while locked, outlined once owned.
struct ProBadge: View {
    let owned: Bool
    var onDark = false
    @Environment(\.palette) private var palette
    var body: some View {
        let ink = onDark ? Color(hex: 0xF2F2F0) : palette.ink
        let paper = onDark ? Color(hex: 0x111111) : palette.background
        HStack(spacing: 4) {
            if !owned { Image("Icons/ui-sparkle-fill").resizable().frame(width: 10, height: 10) }
            Text("PRO").font(Type.text(11, .bold))
        }
        .foregroundStyle(owned ? ink : paper)
        .padding(.horizontal, 8).padding(.vertical, 4)
        .background { if !owned { Capsule().fill(ink) } }
        .overlay { if owned { Capsule().stroke(ink, lineWidth: 1) } }
        .accessibilityLabel(owned ? "Pro" : "Pro, locked")
    }
}

/// The top of Settings without Pro: a dark card that opens the paywall.
private struct ProCard: View {
    let onTap: () -> Void
    @Environment(\.palette) private var palette
    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 4) {
                ProBadge(owned: false, onDark: true)
                Text("Get HabitDots Pro").font(Type.text(16, .bold)).foregroundStyle(Color(hex: 0xF2F2F0)).padding(.top, 6)
                Text("Unlimited habits, evening check-in and sync.")
                    .font(Type.bodySmall).foregroundStyle(Color(hex: 0x9B9B97))
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(Color(hex: 0x0E0E0E), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            // On the dark theme the card sits on near-black: a faint edge keeps it a card.
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(palette.softBorder, lineWidth: 1))
        }
        .buttonStyle(RowPress())
    }
}

struct RowLabel: View {
    let label: String
    let icon: String?
    let value: String?
    let chevron: Bool
    let checked: Bool
    var pro: Bool? = nil
    @Environment(\.palette) private var palette
    var body: some View {
        HStack(spacing: 14) {
            if let icon {
                Image("Icons/\(icon)").resizable().frame(width: 18, height: 18)
                    .frame(width: 32, height: 32)
                    .background(palette.tile, in: RoundedRectangle(cornerRadius: Radius.small, style: .continuous))
            }
            Text(label).font(Type.bodyLarge).foregroundStyle(palette.ink).lineLimit(1).layoutPriority(1)
            if let pro { ProBadge(owned: pro).layoutPriority(1) }
            Spacer(minLength: 8)
            // A long value (an email) truncates instead of squeezing the label.
            if let value { Text(value).font(Type.bodyMedium).foregroundStyle(palette.dim).lineLimit(1) }
            if checked { Image("Icons/ui-check").resizable().frame(width: 20, height: 20) }
            if chevron { Image("Icons/ui-caret-right").resizable().frame(width: 16, height: 16).foregroundStyle(palette.dim) }
        }
        .foregroundStyle(palette.ink)
        .padding(.horizontal, 14).padding(.vertical, 12)
        .contentShape(Rectangle())
    }
}

private struct RowPress: ButtonStyle {
    @Environment(\.palette) private var palette
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.background(configuration.isPressed ? palette.tile : .clear)
    }
}

/// A short message at the bottom of the screen.
struct Toast: View {
    let text: String
    @Environment(\.palette) private var palette
    var body: some View {
        Text(text).font(Type.labelLarge).foregroundStyle(glassInk(palette))
            .padding(.horizontal, 16).padding(.vertical, 12)
            .glassPanel(Capsule(), fallback: palette.ink)
            .padding(.bottom, 24)
            .transition(.move(edge: .bottom).combined(with: .opacity))
    }
}

// ---- Sync -----------------------------------------------------------------------------------------


/// Sign in for sync (Google), the sync state, sign-out and account deletion.
struct SyncPage: View {
    @Environment(\.palette) private var palette
    @State private var sync = Sync.shared
    @State private var store = Store.shared
    @State private var busy = false
    @State private var confirmDelete = false
    @State private var paywall = false
    @State private var message: String?

    var body: some View {
        Page {
            if sync.email == nil {
                Text("Keep your habits on every phone you sign in to, Android or iPhone. Nothing leaves this phone until you sign in."
                     + (store.active ? "" : " Sync is part of Pro."))
                    .font(Type.bodyMedium).foregroundStyle(palette.dim).padding(.horizontal, 4).padding(.bottom, 12)
                if store.active {
                    AppleSignInButton { act("Couldn't sign in", "Signed in") { try await sync.signInWithApple() } }
                    RowGroup { Row(label: "Sign in with Google", icon: "google-g", chevron: false) { act("Couldn't sign in", "Signed in") { try await sync.signInWithGoogle() } } }
                    FootNote("Use Google if you also use HabitDots on Android.")
                } else {
                    RowGroup { Row(label: "Get Pro", icon: "ui-sparkle-fill") { paywall = true } }
                }
            } else {
                // Signed in but Pro lapsed: say why nothing syncs, and offer Pro instead of a button that does nothing.
                if !store.active {
                    Text("Sync is paused: it's part of HabitDots Pro. Everything stays on this phone, and syncs again with Pro.")
                        .font(Type.bodyMedium).foregroundStyle(palette.dim).padding(.horizontal, 4).padding(.bottom, 12)
                }
                GroupTitle("Account")
                RowGroup {
                    Row(label: sync.email ?? "", icon: "ui-cloud", chevron: false) {}
                    if !store.active {
                        Row(label: "Get Pro", icon: "ui-sparkle-fill") { paywall = true }
                    } else {
                        Row(label: "Sync now", value: sync.running ? "Syncing…" : sync.lastSynced.map { $0.formatted(.relative(presentation: .named)) } ?? "Never", chevron: false) {
                            act("Sync failed", "Synced") { try await sync.manual() }
                        }
                    }
                }
                Spacer().frame(height: 12)
                RowGroup {
                    Row(label: "Sign out", chevron: false) { sync.signOut(); message = "Signed out" }
                    Row(label: "Delete account", chevron: false) { confirmDelete = true }
                }
            }
        }
        .navigationTitle("Sync")
        .disabled(busy)
        .fullScreenCover(isPresented: $paywall) { Paywall() }
        .confirmationDialog("Delete your account?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { act("Couldn't delete the account", "Account deleted") { try await sync.deleteAccount() } }
        } message: {
            Text("Your habits are removed from the cloud and your account is closed. The habits on this phone stay.")
        }
        .overlay(alignment: .bottom) {
            if let message { Toast(text: message).task { try? await _Concurrency.Task.sleep(for: .seconds(2)); self.message = nil } }
        }
        .animation(.snappy, value: message)
    }

    private func act(_ failure: String, _ success: String, _ work: @escaping () async throws -> Void) {
        guard !busy else { return }
        busy = true
        _Concurrency.Task {
            do { try await work(); message = success } catch { message = failure }
            busy = false
        }
    }
}

/// Pro's evening check-in: on or off, and when.
private struct NudgePage: View {
    @Environment(AppModel.self) private var model
    @AppStorage("nudge", store: Shared.defaults) private var on = false
    @AppStorage("nudgeAt", store: Shared.defaults) private var at = 21 * 3600
    @State private var picking = false
    var body: some View {
        Page {
            RowGroup {
                // A switch, so on / off reads at a glance (a check row looked like a label).
                Toggle("Evening check-in", isOn: Binding(get: { on }, set: { new in
                    on = new
                    if new { Reminders.askPermission() }
                    model.remindersChanged()
                }))
                .font(Type.bodyLarge)
                .padding(.horizontal, 14).padding(.vertical, 8)
                if on { Row(label: "Time", value: ClockTime(secondOfDay: at).description) { picking = true } }
            }
            FootNote("At this time, if any of today's habits is still open, one quiet notification lists them. On days you're done, nothing comes.")
        }
        .navigationTitle("Evening check-in")
        .sheet(isPresented: $picking) {
            TimeSheet(time: ClockTime(secondOfDay: at), title: "Evening check-in") { at = $0.secondOfDay; model.remindersChanged() }
        }
    }
}

/// Apple's own button (App Review checks its look), in ink on the app's light or dark page. The tap
/// runs our flow, so sign-in and the re-auth before deleting share one path.
struct AppleSignInButton: View {
    let action: () -> Void
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        SignInWithAppleButton(.signIn, onRequest: { _ in }, onCompletion: { _ in })
            .signInWithAppleButtonStyle(scheme == .dark ? .white : .black)
            .frame(height: 50)
            .clipShape(RoundedRectangle(cornerRadius: Radius.small, style: .continuous))
            .allowsHitTesting(false)
            .overlay { Color.clear.contentShape(Rectangle()).onTapGesture(perform: action) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Sign in with Apple")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { action() }
            .padding(.bottom, 8)
    }
}

/// What the owned Pro is: the plan, when it renews or ends, and where to change it. Cancelling and
/// refunds stay with Apple (or Google Play, when bought on Android).
struct ProPage: View {
    @Environment(\.palette) private var palette
    @State private var store = Store.shared
    @State private var manage = false
    @State private var message: String?

    var body: some View {
        // Debug "Pretend Pro" has no purchase behind it: show a sample trial so the page can be seen.
        let m = store.membership ?? (Pro.debuggable && store.pretend ? Store.Membership(since: .now, ends: .now.addingTimeInterval(7 * 86400), renews: true, trial: true, billingIssue: false, play: false) : nil)
        let lifetime = store.plan == Store.lifetime
        Page {
            VStack(alignment: .leading, spacing: 4) {
                Image("Icons/ui-sparkle-fill").resizable().frame(width: 26, height: 26).padding(.bottom, 8)
                Text("HabitDots Pro").font(Type.headlineSmall)
                Text(lifetime ? "Lifetime: yours for good" : store.active ? "Yearly" : "Not active")
                    .font(Type.bodyLarge).foregroundStyle(palette.dim)
            }
            .padding(.horizontal, 4).padding(.top, 8).padding(.bottom, 4)
            if let m {
                if m.billingIssue {
                    Text("The last payment didn't go through. Update your payment method to keep Pro.")
                        .font(Type.bodyMedium).padding(14).frame(maxWidth: .infinity, alignment: .leading)
                        .background(palette.tile, in: RoundedRectangle(cornerRadius: Radius.medium, style: .continuous)).padding(.top, 12)
                }
                GroupTitle("Plan")
                RowGroup {
                    if let status = m.status { Row(label: status, icon: "ui-calendar-blank", chevron: false) {} }
                    if !lifetime, !m.play, let price = store.price(Store.yearly) { Row(label: "Price", value: "\(price) a year", chevron: false) {} }
                    if let since = m.since { Row(label: "Pro since", value: since.formatted(date: .abbreviated, time: .omitted), chevron: false) {} }
                }
                if m.trial { FootNote(m.renews ? "Then it renews yearly. Cancel at least a day before the trial ends and you won't be charged." : "It won't renew, so you won't be charged.") }
                if m.yearlyToo { FootNote("You also have a yearly plan. Lifetime doesn't need it: cancel it below so it doesn't renew.") }
            }
            GroupTitle("Included")
            RowGroup {
                Row(label: "Unlimited habits", icon: "ui-check", chevron: false) {}
                Row(label: "Evening check-in", icon: "ui-bell", chevron: false) {}
                Row(label: "Sync between phones", icon: "ui-cloud", chevron: false) {}
            }
            Spacer().frame(height: 12)
            RowGroup {
                if m?.play == true {
                    Row(label: "Manage on Google Play", icon: "ui-gear-six") {
                        UIApplication.shared.open(URL(string: "https://play.google.com/store/account/subscriptions")!)
                    }
                } else if let m, !lifetime || m.yearlyToo {
                    Row(label: "Manage subscription", icon: "ui-gear-six") { manage = true }
                }
                Row(label: "Restore purchase", chevron: false) {
                    _Concurrency.Task { message = await store.restore() ? "Pro restored" : "No purchase found for this Apple Account" }
                }
            }
            if m?.play == true { FootNote("Bought on Android with this account, so it's changed or cancelled on Google Play.") }
        }
        .navigationTitle("HabitDots Pro")
        // Apple's own sheet: change, cancel or resubscribe without leaving the app.
        .manageSubscriptionsSheet(isPresented: $manage)
        .onChange(of: manage) { _, open in if !open { _Concurrency.Task { await store.refresh() } } }
        .task { await store.refresh() }
        .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) { Button("OK") {} }
    }
}
