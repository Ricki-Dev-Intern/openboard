import AppKit
import OpenBoardCore
import SwiftUI

/// A project: header with its tabs, then Overview, Board, Modules, or Labels.
struct ProjectView: View {
    @Bindable var model: AppModel
    let project: Project

    var body: some View {
        VStack(spacing: 0) {
            ProjectHeader(model: model, project: project)
            Divider()
            Group {
                switch model.projectTab {
                case .overview: OverviewView(model: model, project: project)
                case .workItems: WorkItemsView(model: model)
                case .modules: ModulesView(model: model)
                case .labels: LabelsView(model: model)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

private struct ProjectHeader: View {
    @Bindable var model: AppModel
    let project: Project

    var body: some View {
        HStack(spacing: 14) {
            ProjectTitle(model: model, project: project)
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
            Label(model.projectTab.title, systemImage: model.projectTab.symbol)
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
            if model.projectTab == .workItems {
                ActiveScopeChips(model: model)
            }
            Spacer()
            TabActions(model: model, project: project)
        }
        .controlSize(.regular)
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
    }
}

/// The open tab's actions, on the right of the header: the board's layout, filters, display, and Add
/// work item; New Module; Edit Labels; Edit Project. (The project menu is a right-click on its name.)
private struct TabActions: View {
    @Bindable var model: AppModel
    let project: Project
    @AppStorage(SettingKey.workLayout) private var layout: WorkLayout = .kanban

    var body: some View {
        switch model.projectTab {
        case .overview:
            Button("Edit Project…") { model.projectBeingEdited = project }
                .glassButton()
        case .workItems:
            HStack(spacing: 10) {
                Menu {
                    Picker("Layout", selection: $layout) {
                        ForEach(WorkLayout.allCases) { Label($0.title, systemImage: $0.symbol).tag($0) }
                    }
                    .pickerStyle(.inline)
                } label: {
                    Label(layout.title, systemImage: layout.symbol)
                }
                .glassMenu()
                .help("Layout")
                FilterMenu(model: model)
                DisplayMenu(model: model)
                Button("Add work item") { model.beginNewTask() }
                    .glassButton(prominent: true)
                    .help("Add work item (⌘N)")
            }
        case .modules:
            Button("New Module") { model.isCreatingModule = true }
                .glassButton(prominent: true)
        case .labels:
            Button("Edit Labels") { model.projectBeingEdited = project }
                .glassButton(prominent: true)
        }
    }
}

/// The work items as a board or a list; their controls sit in the project header (`TabActions`).
struct WorkItemsView: View {
    @Bindable var model: AppModel
    @AppStorage(SettingKey.workLayout) private var layout: WorkLayout = .kanban

    var body: some View {
        switch layout {
        case .kanban: BoardView(model: model)
        case .list: ListLayoutView(model: model)
        }
    }
}

/// Shows the module or label the work items are narrowed to, with a button to clear it.
private struct ActiveScopeChips: View {
    let model: AppModel

    var body: some View {
        if let id = model.moduleFilter, let module = model.modules.first(where: { $0.id == id }) {
            scope("shippingbox", module.name) { model.moduleFilter = nil }
        }
    }

    private func scope(_ symbol: String, _ name: String, clear: @escaping () -> Void) -> some View {
        HStack(spacing: 4) {
            Image(systemName: symbol)
            Text(name).lineLimit(1)
            Button(action: clear) {
                Image(systemName: "xmark.circle.fill")
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .help("Show all work items")
        }
        .font(.caption.weight(.medium))
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(Capsule().fill(.quaternary.opacity(0.7)))
    }
}

struct FilterMenu: View {
    @Bindable var model: AppModel

    var body: some View {
        Menu {
            Section("Type") {
                ForEach(TaskKind.all, id: \.self) { kind in
                    Toggle(kind.title, isOn: membership(\.kindFilter, kind))
                }
            }
            Section("Priority") {
                ForEach(Priority.all, id: \.self) { priority in
                    Toggle(priority.title, isOn: membership(\.priorityFilter, priority))
                }
            }
            if !model.labels.isEmpty {
                Section("Labels") {
                    ForEach(model.labels, id: \.id) { label in
                        Toggle(label.name, isOn: membership(\.labelFilter, label.id))
                    }
                }
            }
            if !model.modules.isEmpty {
                Picker("Module", selection: $model.moduleFilter) {
                    Text("Any").tag(String?.none)
                    ForEach(model.modules, id: \.id) { Text($0.name).tag(Optional($0.id)) }
                }
            }
            Divider()
            Button("Clear Filters") { model.clearFilters() }
                .disabled(!model.hasActiveFilters)
        } label: {
            Image(systemName: model.hasActiveFilters
                ? "line.3.horizontal.decrease.circle.fill"
                : "line.3.horizontal.decrease")
        }
        .glassMenu(circle: true)
        .help("Filters")
    }

    private func membership<Value: Hashable>(_ keyPath: ReferenceWritableKeyPath<AppModel, Set<Value>>, _ value: Value) -> Binding<Bool> {
        Binding(
            get: { model[keyPath: keyPath].contains(value) },
            set: { isOn in
                if isOn { model[keyPath: keyPath].insert(value) } else { model[keyPath: keyPath].remove(value) }
            }
        )
    }
}

struct DisplayMenu: View {
    var model: AppModel
    @AppStorage(SettingKey.workLayout) private var layout: WorkLayout = .kanban
    @AppStorage(SettingKey.density) private var density: CardDensity = .comfortable
    @AppStorage(SettingKey.doneWindow) private var doneWindow: DoneWindow = .month
    @AppStorage(SettingKey.showBacklogColumn) private var showsBacklog = true

    var body: some View {
        Menu {
            if layout == .list {
                Section("Show columns") {
                    ListColumnToggles(model: model)
                }
            } else {
                Section("Show on cards") {
                    CardPropertyToggles()
                }
                Toggle("Backlog column", isOn: $showsBacklog)
                Picker("Density", selection: $density) {
                    ForEach(CardDensity.allCases) { Text($0.title).tag($0) }
                }
            }
            Picker("Done lanes show", selection: $doneWindow) {
                ForEach(DoneWindow.allCases) { Text($0.title).tag($0) }
            }
        } label: {
            Image(systemName: "slider.horizontal.3")
        }
        .glassMenu(circle: true)
        .help("Display options")
    }
}

/// List column grid metrics: insets and the live widths for one layout pass.
private enum ListGrid {
    /// Space reserved for the vertical separator + drag hit target between columns.
    static let divider: CGFloat = ListColumnDividerHandle.hitWidth
    static let rowInset: CGFloat = 16
}

/// One visible custom list column and its preferred width.
private struct ListCustomColumn {
    var field: CustomField
    var width: CGFloat
}

/// Which built-in list columns are visible (Name is always on) and how wide each is.
private struct ListColumnLayout {
    var showsID: Bool
    var showsType: Bool
    var showsStatus: Bool
    var showsPriority: Bool
    var showsDue: Bool
    var showsLabels: Bool
    var showsModule: Bool
    var name: CGFloat
    var id: CGFloat
    var type: CGFloat
    var status: CGFloat
    var priority: CGFloat
    var due: CGFloat
    var labels: CGFloat
    var module: CGFloat
    var custom: [ListCustomColumn]

    private var optionalCount: Int {
        [showsID, showsType, showsStatus, showsPriority, showsDue, showsLabels, showsModule]
            .filter(\.self).count + custom.count
    }

    /// One divider after Name plus one after each optional column except the last trailing edge
    /// still gets a divider so every column can be resized from its right edge.
    var dividersWidth: CGFloat {
        CGFloat(1 + optionalCount) * ListGrid.divider
    }

    var optionalWidth: CGFloat {
        var width: CGFloat = 0
        if showsID { width += id }
        if showsType { width += type }
        if showsStatus { width += status }
        if showsPriority { width += priority }
        if showsDue { width += due }
        if showsLabels { width += labels }
        if showsModule { width += module }
        width += custom.reduce(0) { $0 + $1.width }
        return width
    }

    /// Full grid width at the stored preferred sizes (before spanning the page).
    var preferredWidth: CGFloat {
        ListGrid.rowInset * 2 + name + optionalWidth + dividersWidth
    }

    /// Row/header frame width so the grid spans the page when the window is wider.
    func spanningWidth(pageWidth: CGFloat) -> CGFloat {
        max(preferredWidth, pageWidth)
    }
}

/// Vertical rule between list columns; header instances take the drag via AppKit.
private struct ListColumnDivider: View {
    @Binding var width: Double
    var range: ClosedRange<Double>
    /// When false, draw the rule only (row cells); header dividers take the drag.
    var isResizable: Bool = true
    /// Persist live widths to UserDefaults when the drag ends (header only).
    var onCommit: (() -> Void)? = nil

    var body: some View {
        ListColumnDividerHandle(
            width: $width,
            range: range,
            isResizable: isResizable,
            lineOpacity: isResizable ? 0.45 : 0.34,
            onCommit: onCommit
        )
        .frame(width: ListGrid.divider)
        .frame(minHeight: 22)
        .frame(maxHeight: .infinity)
        .help(isResizable ? "Drag to resize column" : "")
    }
}

/// The list layout: a column header plus one section per lane, rows aligned as a grid.
struct ListLayoutView: View {
    @Bindable var model: AppModel
    @AppStorage(SettingKey.doneWindow) private var doneWindow: DoneWindow = .month
    @AppStorage(SettingKey.listShowID) private var showsID = true
    @AppStorage(SettingKey.listShowType) private var showsType = true
    @AppStorage(SettingKey.listShowStatus) private var showsStatus = true
    @AppStorage(SettingKey.listShowPriority) private var showsPriority = true
    @AppStorage(SettingKey.listShowDue) private var showsDue = true
    @AppStorage(SettingKey.listShowLabels) private var showsLabels = true
    @AppStorage(SettingKey.listShowModule) private var showsModule = true
    @AppStorage(SettingKey.listHiddenCustomFields) private var hiddenCustomFields = ""
    // Persisted widths — written on drag end so mid-drag layout doesn't thrash UserDefaults.
    @AppStorage(SettingKey.listWidthName) private var storedWidthName = ListColumnWidth.nameDefault
    @AppStorage(SettingKey.listWidthID) private var storedWidthID = ListColumnWidth.idDefault
    @AppStorage(SettingKey.listWidthType) private var storedWidthType = ListColumnWidth.typeDefault
    @AppStorage(SettingKey.listWidthStatus) private var storedWidthStatus = ListColumnWidth.statusDefault
    @AppStorage(SettingKey.listWidthPriority) private var storedWidthPriority = ListColumnWidth.priorityDefault
    @AppStorage(SettingKey.listWidthDue) private var storedWidthDue = ListColumnWidth.dueDefault
    @AppStorage(SettingKey.listWidthLabels) private var storedWidthLabels = ListColumnWidth.labelsDefault
    @AppStorage(SettingKey.listWidthModule) private var storedWidthModule = ListColumnWidth.moduleDefault
    // Live widths drive layout during drag; stay in memory until commit.
    @ViewState private var widthName = ListColumnWidth.nameDefault
    @ViewState private var widthID = ListColumnWidth.idDefault
    @ViewState private var widthType = ListColumnWidth.typeDefault
    @ViewState private var widthStatus = ListColumnWidth.statusDefault
    @ViewState private var widthPriority = ListColumnWidth.priorityDefault
    @ViewState private var widthDue = ListColumnWidth.dueDefault
    @ViewState private var widthLabels = ListColumnWidth.labelsDefault
    @ViewState private var widthModule = ListColumnWidth.moduleDefault
    @ViewState private var customWidths: [String: Double] = [:]

    private var preferredName: CGFloat { widthName.clamped(to: ListColumnWidth.nameRange) }
    private var preferredID: CGFloat { widthID.clamped(to: ListColumnWidth.idRange) }
    private var preferredType: CGFloat { widthType.clamped(to: ListColumnWidth.typeRange) }
    private var preferredStatus: CGFloat { widthStatus.clamped(to: ListColumnWidth.statusRange) }
    private var preferredPriority: CGFloat { widthPriority.clamped(to: ListColumnWidth.priorityRange) }
    private var preferredDue: CGFloat { widthDue.clamped(to: ListColumnWidth.dueRange) }
    private var preferredLabels: CGFloat { widthLabels.clamped(to: ListColumnWidth.labelsRange) }
    private var preferredModule: CGFloat { widthModule.clamped(to: ListColumnWidth.moduleRange) }

    private var hiddenCustomIDs: Set<String> {
        Set(hiddenCustomFields.split(separator: ",").map(String.init).filter { !$0.isEmpty })
    }

    private var visibleCustom: [ListCustomColumn] {
        model.customFields.compactMap { field in
            guard !hiddenCustomIDs.contains(field.id) else { return nil }
            let width = (customWidths[field.id] ?? ListColumnWidth.customDefault)
                .clamped(to: ListColumnWidth.customRange)
            return ListCustomColumn(field: field, width: width)
        }
    }

    private var columns: ListColumnLayout {
        ListColumnLayout(
            showsID: showsID, showsType: showsType, showsStatus: showsStatus,
            showsPriority: showsPriority, showsDue: showsDue, showsLabels: showsLabels,
            showsModule: showsModule,
            name: preferredName, id: preferredID, type: preferredType, status: preferredStatus,
            priority: preferredPriority, due: preferredDue, labels: preferredLabels,
            module: preferredModule,
            custom: visibleCustom
        )
    }

    var body: some View {
        let layout = columns
        // GeometryReader takes the page width so the grid can span when the window is wider than
        // the preferred columns; a dual-axis ScrollView alone sizes to content.
        // Pin scroll content to the top-leading corner: a bi-axis ScrollView otherwise centers
        // short content, which left a void under the page header when the window was tall.
        GeometryReader { geometry in
            let rowWidth = layout.spanningWidth(pageWidth: geometry.size.width)
            ScrollView([.horizontal, .vertical]) {
                LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
                    Section {
                        ForEach(model.lanes, id: \.id) { lane in
                            let tasks = model.visibleTasks(in: lane, doneCutoff: doneWindow.cutoffMillis)
                            ListLaneBlock(
                                model: model, lane: lane, tasks: tasks,
                                columns: layout, rowWidth: rowWidth
                            )
                        }
                    } header: {
                        ListColumnHeader(
                            columns: layout,
                            widthName: $widthName,
                            widthID: $widthID,
                            widthType: $widthType,
                            widthStatus: $widthStatus,
                            widthPriority: $widthPriority,
                            widthDue: $widthDue,
                            widthLabels: $widthLabels,
                            widthModule: $widthModule,
                            customWidths: $customWidths,
                            onCommit: persistLiveWidths
                        )
                        .padding(.horizontal, ListGrid.rowInset)
                        .padding(.vertical, 6)
                        .frame(width: rowWidth, alignment: .leading)
                        .background(.background.opacity(0.94))
                        .overlay(alignment: .bottom) { Divider() }
                    }
                }
                .frame(width: rowWidth, alignment: .leading)
                .frame(
                    minWidth: geometry.size.width,
                    minHeight: geometry.size.height,
                    alignment: .topLeading
                )
                .padding(.bottom, 12)
            }
            .scrollIndicators(.automatic)
            .frame(width: geometry.size.width, height: geometry.size.height, alignment: .topLeading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear(perform: syncLiveWidthsFromStorage)
        .onChange(of: storedWidthName) { _, _ in syncLiveWidthsFromStorage() }
        .onChange(of: storedWidthID) { _, _ in syncLiveWidthsFromStorage() }
        .onChange(of: storedWidthType) { _, _ in syncLiveWidthsFromStorage() }
        .onChange(of: storedWidthStatus) { _, _ in syncLiveWidthsFromStorage() }
        .onChange(of: storedWidthPriority) { _, _ in syncLiveWidthsFromStorage() }
        .onChange(of: storedWidthDue) { _, _ in syncLiveWidthsFromStorage() }
        .onChange(of: storedWidthLabels) { _, _ in syncLiveWidthsFromStorage() }
        .onChange(of: storedWidthModule) { _, _ in syncLiveWidthsFromStorage() }
        .onChange(of: model.customFields.map(\.id)) { _, _ in syncLiveWidthsFromStorage() }
        .onDeleteCommand {
            if let task = model.selectedTask { model.requestDelete(task) }
        }
    }

    private func syncLiveWidthsFromStorage() {
        widthName = storedWidthName.clamped(to: ListColumnWidth.nameRange)
        widthID = storedWidthID.clamped(to: ListColumnWidth.idRange)
        widthType = storedWidthType.clamped(to: ListColumnWidth.typeRange)
        widthStatus = storedWidthStatus.clamped(to: ListColumnWidth.statusRange)
        widthPriority = storedWidthPriority.clamped(to: ListColumnWidth.priorityRange)
        widthDue = storedWidthDue.clamped(to: ListColumnWidth.dueRange)
        widthLabels = storedWidthLabels.clamped(to: ListColumnWidth.labelsRange)
        widthModule = storedWidthModule.clamped(to: ListColumnWidth.moduleRange)
        var next: [String: Double] = [:]
        for field in model.customFields {
            let stored = model.defaults.object(forKey: SettingKey.listWidthCustom(field.id)) as? Double
                ?? ListColumnWidth.customDefault
            next[field.id] = stored.clamped(to: ListColumnWidth.customRange)
        }
        customWidths = next
    }

    private func persistLiveWidths() {
        storedWidthName = widthName.clamped(to: ListColumnWidth.nameRange)
        storedWidthID = widthID.clamped(to: ListColumnWidth.idRange)
        storedWidthType = widthType.clamped(to: ListColumnWidth.typeRange)
        storedWidthStatus = widthStatus.clamped(to: ListColumnWidth.statusRange)
        storedWidthPriority = widthPriority.clamped(to: ListColumnWidth.priorityRange)
        storedWidthDue = widthDue.clamped(to: ListColumnWidth.dueRange)
        storedWidthLabels = widthLabels.clamped(to: ListColumnWidth.labelsRange)
        storedWidthModule = widthModule.clamped(to: ListColumnWidth.moduleRange)
        for field in model.customFields {
            let width = (customWidths[field.id] ?? ListColumnWidth.customDefault)
                .clamped(to: ListColumnWidth.customRange)
            model.defaults.set(width, forKey: SettingKey.listWidthCustom(field.id))
        }
    }
}

private struct ListLaneBlock: View {
    @Bindable var model: AppModel
    let lane: Lane
    let tasks: [TaskItem]
    let columns: ListColumnLayout
    let rowWidth: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                StatusIcon(status: lane.status)
                Text(lane.name)
                    .font(.system(size: 13, weight: .semibold))
                Text("\(tasks.count)")
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.secondary)
                Spacer(minLength: 8)
                Button {
                    model.beginNewTask(in: lane)
                } label: {
                    Image(systemName: "plus")
                }
                .glassButton(circle: true)
                .controlSize(.small)
                .help("Add a work item to \(lane.name)")
            }
            .padding(.horizontal, ListGrid.rowInset)
            .padding(.top, 14)
            .padding(.bottom, 6)

            if tasks.isEmpty {
                Text("No work items")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .padding(.horizontal, ListGrid.rowInset)
                    .padding(.bottom, 6)
            } else {
                ForEach(tasks, id: \.id) { task in
                    ListColumnRow(model: model, task: task, columns: columns, rowWidth: rowWidth)
                }
            }
        }
        .frame(width: rowWidth, alignment: .leading)
    }
}

private struct ListColumnHeader: View {
    let columns: ListColumnLayout
    @Binding var widthName: Double
    @Binding var widthID: Double
    @Binding var widthType: Double
    @Binding var widthStatus: Double
    @Binding var widthPriority: Double
    @Binding var widthDue: Double
    @Binding var widthLabels: Double
    @Binding var widthModule: Double
    @Binding var customWidths: [String: Double]
    var onCommit: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            headerCell("Name", width: columns.name, alignment: .leading)
            ListColumnDivider(width: $widthName, range: ListColumnWidth.nameRange, onCommit: onCommit)
            if columns.showsID {
                headerCell("ID", width: columns.id, alignment: .leading)
                ListColumnDivider(width: $widthID, range: ListColumnWidth.idRange, onCommit: onCommit)
            }
            if columns.showsType {
                headerCell("Type", width: columns.type, alignment: .center)
                ListColumnDivider(width: $widthType, range: ListColumnWidth.typeRange, onCommit: onCommit)
            }
            if columns.showsStatus {
                headerCell("Status", width: columns.status, alignment: .leading)
                ListColumnDivider(width: $widthStatus, range: ListColumnWidth.statusRange, onCommit: onCommit)
            }
            if columns.showsPriority {
                headerCell("Priority", width: columns.priority, alignment: .leading)
                ListColumnDivider(width: $widthPriority, range: ListColumnWidth.priorityRange, onCommit: onCommit)
            }
            if columns.showsDue {
                headerCell("Due", width: columns.due, alignment: .leading)
                ListColumnDivider(width: $widthDue, range: ListColumnWidth.dueRange, onCommit: onCommit)
            }
            if columns.showsLabels {
                headerCell("Labels", width: columns.labels, alignment: .leading)
                ListColumnDivider(width: $widthLabels, range: ListColumnWidth.labelsRange, onCommit: onCommit)
            }
            if columns.showsModule {
                headerCell("Module", width: columns.module, alignment: .leading)
                ListColumnDivider(width: $widthModule, range: ListColumnWidth.moduleRange, onCommit: onCommit)
            }
            ForEach(columns.custom, id: \.field.id) { column in
                headerCell(column.field.name, width: column.width, alignment: .leading)
                ListColumnDivider(
                    width: customWidthBinding(column.field.id),
                    range: ListColumnWidth.customRange,
                    onCommit: onCommit
                )
            }
            Spacer(minLength: 0)
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(.secondary)
        .textCase(.uppercase)
    }

    private func headerCell(_ title: String, width: CGFloat, alignment: Alignment) -> some View {
        Text(title)
            .lineLimit(1)
            .frame(width: width, alignment: alignment)
    }

    private func customWidthBinding(_ fieldID: String) -> Binding<Double> {
        Binding(
            get: { customWidths[fieldID] ?? ListColumnWidth.customDefault },
            set: { customWidths[fieldID] = $0 }
        )
    }
}

/// One work item as aligned cells under the list column header.
private struct ListColumnRow: View {
    @Bindable var model: AppModel
    let task: TaskItem
    let columns: ListColumnLayout
    let rowWidth: CGFloat
    @ViewState private var isHovered = false

    private var isSelected: Bool {
        model.selectedTaskID == task.id
    }

    private var isDone: Bool {
        task.status == .done
    }

    private var lanes: [Lane] {
        model.lanes(forProject: task.projectId)
    }

    private var labels: [TaskLabel] {
        model.labels(forProject: task.projectId)
    }

    private var modules: [Module] {
        model.modules(forProject: task.projectId)
    }

    /// Non-interactive rule matching the header divider width so cells stay aligned.
    private var rowRule: some View {
        ListColumnDivider(
            width: .constant(0),
            range: 0...0,
            isResizable: false
        )
    }

    var body: some View {
        HStack(spacing: 0) {
            nameCell
            rowRule
            if columns.showsID {
                idCell
                rowRule
            }
            if columns.showsType {
                typeCell
                rowRule
            }
            if columns.showsStatus {
                statusCell
                rowRule
            }
            if columns.showsPriority {
                priorityCell
                rowRule
            }
            if columns.showsDue {
                dueCell
                rowRule
            }
            if columns.showsLabels {
                labelsCell
                rowRule
            }
            if columns.showsModule {
                moduleCell
                rowRule
            }
            ForEach(columns.custom, id: \.field.id) { column in
                CustomFieldControl(model: model, task: task, field: column.field)
                    .frame(width: column.width, alignment: .leading)
                rowRule
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, ListGrid.rowInset)
        .padding(.vertical, 5)
        .frame(width: rowWidth, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(rowFill)
                .padding(.horizontal, 6)
        }
        .contentShape(Rectangle())
        .simultaneousGesture(TapGesture().onEnded { select() })
        .onHover { isHovered = $0 }
        .contextMenu { TaskMenu(model: model, task: task) }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func select() {
        model.selectedTaskID = task.id
    }

    private var rowFill: AnyShapeStyle {
        if isSelected {
            AnyShapeStyle(Color.accentColor.opacity(0.14))
        } else if isHovered {
            AnyShapeStyle(.quaternary.opacity(0.55))
        } else {
            AnyShapeStyle(.clear)
        }
    }

    private var nameCell: some View {
        Group {
            if model.renamingTaskID == task.id {
                TitleField(title: task.title, font: .body) { title in
                    if let title { model.renameTask(task, to: title) } else { model.renamingTaskID = nil }
                }
            } else {
                Text(task.title)
                    .lineLimit(1)
                    .foregroundStyle(isDone ? .secondary : .primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                    .onTapGesture(count: 2) {
                        select()
                        model.renamingTaskID = task.id
                    }
            }
        }
        .frame(width: columns.name, alignment: .leading)
    }

    private var idCell: some View {
        Text(model.identifier(of: task))
            .font(.system(size: 12, weight: .medium).monospacedDigit())
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .frame(width: columns.id, alignment: .leading)
            .help("Copy ID")
            .onTapGesture {
                select()
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(model.identifier(of: task), forType: .string)
            }
    }

    private var typeCell: some View {
        Menu {
            Picker("Type", selection: Binding(get: { task.kind }, set: { kind in
                var edited = task
                edited.kind = kind
                model.save(edited)
            })) {
                ForEach(TaskKind.all, id: \.self) { Label($0.title, systemImage: $0.symbol).tag($0) }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            KindIcon(kind: task.kind)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .frame(width: columns.type, alignment: .center)
        .help(task.kind.title)
    }

    private var statusCell: some View {
        Menu {
            Picker("Status", selection: Binding(
                get: { task.laneId },
                set: { laneID in
                    if let lane = lanes.first(where: { $0.id == laneID }) {
                        model.moveTask(task.id, to: lane, at: 0)
                    }
                }
            )) {
                ForEach(lanes, id: \.id) { lane in
                    Label(lane.name, systemImage: lane.status.symbol).tag(lane.id)
                }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            HStack(spacing: 6) {
                StatusIcon(status: task.status)
                Text(lanes.first { $0.id == task.laneId }?.name ?? task.status.title)
                    .lineLimit(1)
                    .foregroundStyle(.primary)
                Spacer(minLength: 0)
            }
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .frame(width: columns.status, alignment: .leading)
    }

    private var priorityCell: some View {
        Menu {
            Picker("Priority", selection: Binding(
                get: { task.priority },
                set: { model.setPriority($0, of: task) }
            )) {
                ForEach(Priority.all, id: \.self) { Text($0.title).tag($0) }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            HStack(spacing: 6) {
                PriorityIcon(priority: task.priority)
                Text(task.priority.title)
                    .lineLimit(1)
                    .foregroundStyle(task.priority == .noPriority ? .tertiary : .secondary)
                Spacer(minLength: 0)
            }
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .frame(width: columns.priority, alignment: .leading)
    }

    private var dueCell: some View {
        Menu {
            Button("Today") { setDue(Day.today) }
            Button("Tomorrow") { setDue(Day.string(daysFromToday: 1)) }
            Button("In a week") { setDue(Day.string(daysFromToday: 7)) }
            Button("In two weeks") { setDue(Day.string(daysFromToday: 14)) }
            if task.dueDate != nil {
                Divider()
                Button("No due date") { setDue(nil) }
            }
        } label: {
            Group {
                if let dueDate = task.dueDate {
                    DueChip(dueDate: dueDate, isDone: isDone)
                } else {
                    Text("—").foregroundStyle(.tertiary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .frame(width: columns.due, alignment: .leading)
    }

    private var labelsCell: some View {
        Menu {
            if labels.isEmpty {
                Text("No labels in this project")
            } else {
                ForEach(labels, id: \.id) { label in
                    Toggle(label.name, isOn: Binding(
                        get: { task.labelIds.contains(label.id) },
                        set: { _ in model.toggle(label, on: task) }
                    ))
                }
            }
        } label: {
            Group {
                let chosen = model.labels(of: task)
                if chosen.isEmpty {
                    Text("—").foregroundStyle(.tertiary)
                } else if chosen.count > 2 {
                    Chip {
                        Circle().fill(Palette.color(chosen[0].color)).frame(width: 7, height: 7)
                        Text("\(chosen.count) labels").foregroundStyle(.secondary)
                    }
                    .help(chosen.map(\.name).joined(separator: ", "))
                } else {
                    HStack(spacing: 4) {
                        ForEach(chosen, id: \.id) { LabelChip(label: $0) }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .frame(width: columns.labels, alignment: .leading)
    }

    private var moduleCell: some View {
        Menu {
            Picker("Module", selection: Binding(
                get: { task.moduleId },
                set: { moduleID in
                    var edited = task
                    edited.moduleId = moduleID
                    model.save(edited)
                }
            )) {
                Text("No module").tag(String?.none)
                ForEach(modules, id: \.id) { Text($0.name).tag(Optional($0.id)) }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            Group {
                if let module = model.module(of: task) {
                    Chip {
                        Image(systemName: "shippingbox")
                        Text(module.name).lineLimit(1)
                    }
                    .foregroundStyle(.secondary)
                } else {
                    Text("—").foregroundStyle(.tertiary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .frame(width: columns.module, alignment: .leading)
    }

    private func setDue(_ day: String?) {
        var edited = task
        edited.dueDate = day
        model.save(edited)
    }
}

struct WorkItemRow: View {
    let model: AppModel
    let task: TaskItem
    var showsProject = false
    /// For narrow cards: only the project icon and the due date next to the title.
    var isCompact = false

    var body: some View {
        if isCompact { compact } else { full }
    }

    private var compact: some View {
        HStack(spacing: 10) {
            KindIcon(kind: task.kind)
            Text(model.identifier(of: task))
                .font(.system(size: 12, weight: .medium).monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(minWidth: 56, alignment: .leading)
            Text(task.title)
                .lineLimit(1)
                .foregroundStyle(task.status == .done ? .secondary : .primary)
            Spacer(minLength: 8)
            if task.priority == .urgent || task.priority == .high {
                PriorityIcon(priority: task.priority)
            }
            if let dueDate = task.dueDate {
                DueChip(dueDate: dueDate, isDone: task.status == .done)
            }
            if showsProject, let project = model.project(of: task) {
                ProjectTile(icon: project.icon, size: 16)
                    .help(project.name)
            }
        }
        .padding(.vertical, 3)
    }

    private var full: some View {
        HStack(spacing: 10) {
            KindIcon(kind: task.kind)
            Text(model.identifier(of: task))
                .font(.system(size: 12, weight: .medium).monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(minWidth: 56, alignment: .leading)
            if model.renamingTaskID == task.id && !showsProject {
                TitleField(title: task.title, font: .body) { title in
                    if let title { model.renameTask(task, to: title) } else { model.renamingTaskID = nil }
                }
            } else {
                Text(task.title)
                    .lineLimit(1)
                    .foregroundStyle(task.status == .done ? .secondary : .primary)
                    .simultaneousGesture(TapGesture(count: 2).onEnded {
                        if !showsProject { model.renamingTaskID = task.id }
                    })
            }
            Spacer(minLength: 8)
            if showsProject, let project = model.project(of: task) {
                HStack(spacing: 4) {
                    ProjectTile(icon: project.icon, size: 14)
                    Text(project.name).lineLimit(1)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            if let module = model.module(of: task) {
                Chip {
                    Image(systemName: "shippingbox")
                    Text(module.name).lineLimit(1)
                }
                .foregroundStyle(.secondary)
            }
            ForEach(model.labels(of: task).prefix(2), id: \.id) { LabelChip(label: $0) }
            if let dueDate = task.dueDate {
                DueChip(dueDate: dueDate, isDone: task.status == .done)
            }
            if task.priority != .noPriority {
                Chip { PriorityIcon(priority: task.priority) }
            }
        }
        .padding(.vertical, 3)
    }
}

struct ProgressBar: View {
    let fraction: Double
    var tint: Color = .accentColor

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(.quaternary.opacity(0.7))
                Capsule()
                    .fill(tint.gradient)
                    .frame(width: max(geometry.size.width * min(max(fraction, 0), 1), fraction > 0 ? 6 : 0))
            }
        }
        .frame(height: 6)
        .accessibilityValue("\(Int(fraction * 100)) percent")
    }
}

/// Done and total counts for a set of tasks.
struct TaskProgress {
    let done: Int
    let total: Int

    init(_ tasks: [TaskItem]) {
        done = tasks.filter { $0.status == .done }.count
        total = tasks.count
    }

    var fraction: Double {
        total == 0 ? 0 : Double(done) / Double(total)
    }

    var percent: String {
        "\(Int((fraction * 100).rounded()))%"
    }
}

/// The project's icon and name in the page breadcrumb. Rename (⌃⌘R, or a double-click) edits the name
/// in place; Return saves, Escape cancels. The icon opens the icon popover.
struct ProjectTitle: View {
    let model: AppModel
    let project: Project
    @ViewState private var name = ""
    @FocusState private var isFocused: Bool

    private var isRenaming: Bool {
        model.renamingProjectID == project.id
    }

    var body: some View {
        HStack(spacing: 8) {
            Button {
                model.iconEditorProjectID = project.id
            } label: {
                ProjectTile(icon: project.icon, size: 24)
            }
            .buttonStyle(.plain)
            .focusEffectDisabled()
            .help("Change Icon…")
            .appKitPopover(isPresented: isEditingIcon, arrowEdge: .bottom) {
                IconPicker(icon: saving(\.icon))
            }
            if isRenaming {
                TextField("Project name", text: $name)
                    .textFieldStyle(.plain)
                    .frame(minWidth: 140, maxWidth: 320)
                    .font(.title3.weight(.semibold))
                    .focused($isFocused)
                    .onSubmit(save)
                    .onExitCommand { model.renamingProjectID = nil }
                    .onChange(of: isFocused) { if !isFocused { save() } }
                    .task {
                        name = project.name
                        try? await Task.sleep(for: .milliseconds(60))
                        isFocused = true
                    }
            } else {
                Text(project.name)
                    .font(.title3.weight(.semibold))
                    .lineLimit(1)
                    .onTapGesture(count: 2) { model.beginRename(project) }
                    .help("Double-click to rename")
            }
        }
        .contextMenu { ProjectMenu(model: model, project: project) }
    }

    private var isEditingIcon: Binding<Bool> {
        Binding(
            get: { model.iconEditorProjectID == project.id },
            set: { if !$0 && model.iconEditorProjectID == project.id { model.iconEditorProjectID = nil } }
        )
    }

    /// Saves each pick right away, so the sidebar and bottom bar update while the popover is open.
    private func saving(_ keyPath: WritableKeyPath<Project, String>) -> Binding<String> {
        Binding(
            get: { model.project(withID: project.id)?[keyPath: keyPath] ?? project[keyPath: keyPath] },
            set: { value in
                guard var current = model.project(withID: project.id) else { return }
                current[keyPath: keyPath] = value
                model.updateProject(current)
            }
        )
    }

    private func save() {
        guard model.renamingProjectID == project.id else { return }
        model.renamingProjectID = nil
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        if !trimmed.isEmpty && trimmed != project.name {
            model.renameProject(project, to: trimmed)
        }
    }
}
