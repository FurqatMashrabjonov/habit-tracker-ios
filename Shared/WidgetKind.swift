import WidgetKit

/// The widgets' ids, as iOS stores them for every placed widget: never rename one.
enum WidgetKind: String {
    case habit, checklist, year, yearHome, inbox

    static let habits: [WidgetKind] = [.habit, .checklist, .year, .yearHome]
    static let tasks: [WidgetKind] = [.inbox]

    static func reload(_ kinds: [WidgetKind]) {
        for kind in kinds { WidgetCenter.shared.reloadTimelines(ofKind: kind.rawValue) }
    }
}
