import AppKit
import SwiftUI

enum SettingKey {
    static let appearance = "appearance"
    static let accent = "accent"
    static let appIcon = "appIcon"
    static let appIconLook = "appIconLook"
    static let density = "cardDensity"
    static let showTaskID = "showTaskID"
    static let showPriority = "showPriority"
    static let showDueDate = "showDueDate"
    static let showLabels = "showLabels"
    static let showModule = "showModule"
    /// List column visibility (separate from board card chips).
    static let listShowID = "listShowID"
    static let listShowType = "listShowType"
    static let listShowStatus = "listShowStatus"
    static let listShowPriority = "listShowPriority"
    static let listShowDue = "listShowDue"
    static let listShowLabels = "listShowLabels"
    static let listShowModule = "listShowModule"
    /// Preferred list column widths (points). Extra page width is trailing slack, not absorbed by Name.
    static let listWidthName = "listWidthName"
    static let listWidthID = "listWidthID"
    static let listWidthType = "listWidthType"
    static let listWidthStatus = "listWidthStatus"
    static let listWidthPriority = "listWidthPriority"
    static let listWidthDue = "listWidthDue"
    static let listWidthLabels = "listWidthLabels"
    static let listWidthModule = "listWidthModule"
    /// Comma-separated custom field ids hidden in the list grid.
    static let listHiddenCustomFields = "listHiddenCustomFields"
    static let showBacklogColumn = "showBacklogColumn"

    static func listWidthCustom(_ fieldID: String) -> String { "listWidthCustom.\(fieldID)" }

    static func isCustomFieldHidden(_ fieldID: String, in defaults: UserDefaults) -> Bool {
        hiddenCustomFieldIDs(in: defaults).contains(fieldID)
    }

    static func setCustomFieldHidden(_ fieldID: String, _ hidden: Bool, in defaults: UserDefaults) {
        var ids = hiddenCustomFieldIDs(in: defaults)
        if hidden { ids.insert(fieldID) } else { ids.remove(fieldID) }
        defaults.set(ids.sorted().joined(separator: ","), forKey: listHiddenCustomFields)
    }

    static func hiddenCustomFieldIDs(in defaults: UserDefaults) -> Set<String> {
        Set((defaults.string(forKey: listHiddenCustomFields) ?? "")
            .split(separator: ",")
            .map(String.init)
            .filter { !$0.isEmpty })
    }
    static let workLayout = "workLayout"
    static let doneWindow = "doneWindow"
    static let launchPage = "launchPage"
    static let lastProjectID = "lastProjectID"
    static let newTaskPosition = "newTaskPosition"
    static let confirmDeletes = "confirmDeletes"
    static let automaticBackups = "automaticBackups"
    static let lastBackupAt = "lastBackupAt"
    static let settingsTab = "settingsTab"
    static let swipeBetweenProjects = "swipeBetweenProjects"
    static let themeTint = "themeTint"
    static let sidebarShowsPlanning = "sidebarShowsPlanning"
    static let sidebarWidth = "sidebarWidth"
    static let foldedSidebarSections = "foldedSidebarSections"
    static let sidebarAutoHides = "sidebarAutoHides"
    static let cardStyle = "cardStyle"
    static let pageFrame = "pageFrame"
    static let pageFrameWidth = "pageFrameWidth"
    static let pageCornerRadius = "pageCornerRadius"
    static let pageFrameInFullScreen = "pageFrameInFullScreen"

    static func registerDefaults(in defaults: UserDefaults) {
        defaults.register(defaults: [
            appearance: AppAppearance.system.rawValue,
            accent: AccentChoice.blue.rawValue,
            appIcon: AppIconStyle.standard.rawValue,
            appIconLook: AppIconLook.light.rawValue,
            density: CardDensity.comfortable.rawValue,
            showTaskID: true,
            showPriority: true,
            showDueDate: true,
            showLabels: true,
            showModule: true,
            listShowID: true,
            listShowType: true,
            listShowStatus: true,
            listShowPriority: true,
            listShowDue: true,
            listShowLabels: true,
            listShowModule: true,
            listHiddenCustomFields: "",
            listWidthName: ListColumnWidth.nameDefault,
            listWidthID: ListColumnWidth.idDefault,
            listWidthType: ListColumnWidth.typeDefault,
            listWidthStatus: ListColumnWidth.statusDefault,
            listWidthPriority: ListColumnWidth.priorityDefault,
            listWidthDue: ListColumnWidth.dueDefault,
            listWidthLabels: ListColumnWidth.labelsDefault,
            listWidthModule: ListColumnWidth.moduleDefault,
            showBacklogColumn: true,
            workLayout: WorkLayout.kanban.rawValue,
            doneWindow: DoneWindow.month.rawValue,
            launchPage: LaunchPage.lastProject.rawValue,
            newTaskPosition: NewTaskPosition.bottom.rawValue,
            confirmDeletes: true,
            automaticBackups: true,
            swipeBetweenProjects: true,
            themeTint: ThemeTint.window.rawValue,
            sidebarShowsPlanning: true,
            sidebarWidth: Sidebar.defaultWidth,
            foldedSidebarSections: "",
            sidebarAutoHides: true,
            cardStyle: CardStyle.glass.rawValue,
            pageFrame: true,
            pageFrameWidth: PageFrame.defaultWidth,
            pageCornerRadius: PageFrame.defaultCornerRadius,
            pageFrameInFullScreen: FullScreenFrame.keep.rawValue,
        ])
    }
}

extension UserDefaults {
    func choice<Value: RawRepresentable>(_ key: String, default fallback: Value) -> Value where Value.RawValue == String {
        guard let raw = string(forKey: key) else { return fallback }
        return Value(rawValue: raw) ?? fallback
    }
}

enum AppAppearance: String, CaseIterable, Identifiable {
    case system, light, dark

    var id: Self { self }

    var title: String {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    var nsAppearance: NSAppearance? {
        switch self {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }
}

enum AccentChoice: String, CaseIterable, Identifiable {
    case system, indigo, blue, purple, pink, red, orange, green, teal, graphite

    var id: Self { self }

    var title: String {
        rawValue.prefix(1).uppercased() + rawValue.dropFirst()
    }

    /// `nil` follows the accent color chosen in System Settings.
    var color: Color? {
        switch self {
        case .system: nil
        case .indigo: .indigo
        case .blue: .blue
        case .purple: .purple
        case .pink: .pink
        case .red: .red
        case .orange: .orange
        case .green: .green
        case .teal: .teal
        case .graphite: .gray
        }
    }
}

enum CardDensity: String, CaseIterable, Identifiable {
    case comfortable, compact

    var id: Self { self }

    var title: String {
        switch self {
        case .comfortable: "Comfortable"
        case .compact: "Compact"
        }
    }

    var padding: CGFloat {
        self == .compact ? 8 : 12
    }

    var spacing: CGFloat {
        self == .compact ? 6 : 8
    }
}

enum DoneWindow: String, CaseIterable, Identifiable {
    case week, month, all

    var id: Self { self }

    var title: String {
        switch self {
        case .week: "Last 7 days"
        case .month: "Last 30 days"
        case .all: "All tasks"
        }
    }

    /// Done tasks completed before this moment are hidden from Done lanes.
    var cutoffMillis: Int64? {
        let days: Double? = switch self {
        case .week: 7
        case .month: 30
        case .all: nil
        }
        return days.map { Int64((Date.now.timeIntervalSince1970 - $0 * 86_400) * 1000) }
    }
}

enum LaunchPage: String, CaseIterable, Identifiable {
    case home, lastProject

    var id: Self { self }

    var title: String {
        switch self {
        case .home: "Home"
        case .lastProject: "Last viewed project"
        }
    }
}

enum WorkLayout: String, CaseIterable, Identifiable {
    case kanban, list

    var id: Self { self }

    var title: String {
        switch self {
        case .kanban: "Kanban"
        case .list: "List"
        }
    }

    var symbol: String {
        switch self {
        case .kanban: "rectangle.split.3x1"
        case .list: "list.bullet"
        }
    }
}

/// Defaults and clamps for List column widths (persisted in `SettingKey.listWidth*`).
enum ListColumnWidth {
    static let nameDefault = 220.0
    static let idDefault = 72.0
    static let typeDefault = 36.0
    static let statusDefault = 120.0
    static let priorityDefault = 92.0
    static let dueDefault = 108.0
    static let labelsDefault = 160.0
    static let moduleDefault = 128.0
    static let customDefault = 140.0

    static let nameRange = 140.0...2_400.0
    static let idRange = 56.0...160.0
    static let typeRange = 28.0...64.0
    static let statusRange = 80.0...240.0
    static let priorityRange = 72.0...180.0
    static let dueRange = 72.0...180.0
    static let labelsRange = 96.0...320.0
    static let moduleRange = 80.0...240.0
    static let customRange = 80.0...360.0
}

/// Board cards drawn solid, or as Liquid Glass over the lane.
enum CardStyle: String, CaseIterable, Identifiable {
    case solid, glass

    var id: Self { self }

    var title: String {
        switch self {
        case .solid: "Solid"
        case .glass: "Liquid Glass"
        }
    }
}


/// The themed frame around the content area, like Arc's page frame: the content sits on a rounded
/// card and the project's theme shows around it, continuing the sidebar's colors.
enum PageFrame {
    static let defaultWidth = 8.0
    static let defaultCornerRadius = 10.0
    static let widths = 2.0...16.0
    static let cornerRadii = 0.0...20.0
}

enum FullScreenFrame: String, CaseIterable, Identifiable {
    case keep, hide

    var id: Self { self }

    var title: String {
        switch self {
        case .keep: "Keep frame"
        case .hide: "Hide frame"
        }
    }
}

enum NewTaskPosition: String, CaseIterable, Identifiable {
    case top, bottom

    var id: Self { self }

    var title: String {
        switch self {
        case .top: "Top of the lane"
        case .bottom: "Bottom of the lane"
        }
    }
}

/// Applies the chosen accent and light or dark mode to a window's content.
struct Themed: ViewModifier {
    @AppStorage(SettingKey.accent) private var accent: AccentChoice = .blue
    @AppStorage(SettingKey.appearance) private var appearance: AppAppearance = .system

    func body(content: Content) -> some View {
        content
            .tint(accent.color)
            .onChange(of: appearance, initial: true) { NSApp.appearance = appearance.nsAppearance }
    }
}
