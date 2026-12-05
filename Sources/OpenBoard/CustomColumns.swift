import OpenBoardCore
import SwiftUI

extension CustomFieldType {
    var title: String {
        switch self {
        case .text: "Text"
        case .singleSelect: "Single select"
        case .multiSelect: "Multi-select"
        case .date: "Date"
        }
    }

    var symbol: String {
        switch self {
        case .text: "textformat"
        case .singleSelect: "circle.circle"
        case .multiSelect: "checklist"
        case .date: "calendar"
        }
    }

    static let all: [CustomFieldType] = [.text, .singleSelect, .multiSelect, .date]
}

/// Colored pill for a custom select option (same look as labels).
struct OptionChip: View {
    let option: CustomFieldOption

    var body: some View {
        Chip {
            Circle()
                .fill(Palette.color(option.color))
                .frame(width: 7, height: 7)
            Text(option.name)
                .lineLimit(1)
                .foregroundStyle(.secondary)
        }
    }
}

/// Create / rename / delete custom list columns and their select options.
struct CustomColumnsEditor: View {
    let model: AppModel
    let project: Project
    @ViewState private var newName = ""
    @ViewState private var newType: CustomFieldType = .text

    private var fields: [CustomField] {
        model.customFields.filter { $0.projectId == project.id }
    }

    var body: some View {
        Section("Custom columns") {
            ForEach(fields, id: \.id) { field in
                CustomFieldRow(model: model, field: field)
            }
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Picker("Type", selection: $newType) {
                        ForEach(CustomFieldType.all, id: \.self) { type in
                            Label(type.title, systemImage: type.symbol).tag(type)
                        }
                    }
                    .labelsHidden()
                    .frame(maxWidth: 160)
                    TextField("New column", text: $newName, prompt: Text("New column"))
                        .labelsHidden()
                        .textFieldStyle(.plain)
                        .onSubmit(addField)
                    Button("Add", action: addField)
                        .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                Text("Text, single- or multi-select with colors, or a date. Shown as List columns.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func addField() {
        let name = newName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        model.createCustomField(named: name, type: newType, in: project)
        newName = ""
        newType = .text
    }
}

private struct CustomFieldRow: View {
    let model: AppModel
    let field: CustomField
    @ViewState private var name: String
    @ViewState private var newOptionName = ""
    @ViewState private var newOptionColor = "blue"
    @ViewState private var isExpanded = false

    init(model: AppModel, field: CustomField) {
        self.model = model
        self.field = field
        _name = State(initialValue: field.name)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: field.fieldType.symbol)
                    .foregroundStyle(.secondary)
                    .frame(width: 16)
                TextField("Column", text: $name)
                    .labelsHidden()
                    .textFieldStyle(.plain)
                    .onSubmit(saveName)
                Text(field.fieldType.title)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                if field.fieldType == .singleSelect || field.fieldType == .multiSelect {
                    Button {
                        isExpanded.toggle()
                    } label: {
                        Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                    }
                    .glassButton(circle: true)
                    .controlSize(.small)
                    .help("Options")
                }
                Button(role: .destructive) {
                    model.deleteCustomField(field)
                } label: {
                    Image(systemName: "trash")
                }
                .glassButton(circle: true)
                .controlSize(.small)
                .help("Delete column")
            }
            if isExpanded, field.fieldType == .singleSelect || field.fieldType == .multiSelect {
                optionsEditor
            }
        }
        .onChange(of: field.name) { _, new in name = new }
    }

    private var optionsEditor: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(field.options, id: \.id) { option in
                CustomOptionRow(model: model, option: option)
            }
            HStack(spacing: 8) {
                ColorDotPicker(selection: $newOptionColor)
                TextField("New option", text: $newOptionName, prompt: Text("New option"))
                    .labelsHidden()
                    .textFieldStyle(.plain)
                    .onSubmit(addOption)
                Button("Add", action: addOption)
                    .disabled(newOptionName.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(.leading, 24)
        }
    }

    private func saveName() {
        var edited = field
        edited.name = name
        model.updateCustomField(edited)
    }

    private func addOption() {
        let optionName = newOptionName.trimmingCharacters(in: .whitespaces)
        guard !optionName.isEmpty else { return }
        model.createCustomFieldOption(named: optionName, color: newOptionColor, on: field)
        newOptionName = ""
    }
}

private struct CustomOptionRow: View {
    let model: AppModel
    let option: CustomFieldOption
    @ViewState private var name: String
    @ViewState private var color: String

    init(model: AppModel, option: CustomFieldOption) {
        self.model = model
        self.option = option
        _name = State(initialValue: option.name)
        _color = State(initialValue: option.color)
    }

    var body: some View {
        HStack(spacing: 8) {
            ColorDotPicker(selection: $color)
            TextField("Option", text: $name)
                .labelsHidden()
                .textFieldStyle(.plain)
                .onSubmit(save)
            Button(role: .destructive) {
                model.deleteCustomFieldOption(option)
            } label: {
                Image(systemName: "trash")
            }
            .glassButton(circle: true)
            .controlSize(.small)
        }
        .padding(.leading, 24)
        .onChange(of: color) { save() }
    }

    private func save() {
        var edited = option
        edited.name = name
        edited.color = color
        model.updateCustomFieldOption(edited)
    }
}

/// Color dot that opens swatches (shared by labels and custom options).
struct ColorDotPicker: View {
    @Binding var selection: String
    @ViewState private var isPicking = false

    var body: some View {
        Button {
            isPicking = true
        } label: {
            Circle()
                .fill(Palette.color(selection).gradient)
                .frame(width: 14, height: 14)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help("Color")
        .appKitPopover(isPresented: $isPicking, arrowEdge: .bottom) {
            ColorSwatches(selection: Binding(
                get: { selection },
                set: {
                    selection = $0
                    isPicking = false
                }
            ))
            .padding(12)
        }
    }
}

/// Editable cell for one custom field on a list row or in Details.
struct CustomFieldControl: View {
    let model: AppModel
    let task: TaskItem
    let field: CustomField

    var body: some View {
        switch field.fieldType {
        case .text:
            CustomTextCell(model: model, task: task, field: field)
        case .date:
            CustomDateCell(model: model, task: task, field: field)
        case .singleSelect, .multiSelect:
            CustomSelectCell(model: model, task: task, field: field)
        }
    }
}

private struct CustomTextCell: View {
    let model: AppModel
    let task: TaskItem
    let field: CustomField
    @ViewState private var text: String
    @FocusState private var focused: Bool

    init(model: AppModel, task: TaskItem, field: CustomField) {
        self.model = model
        self.task = task
        self.field = field
        _text = State(initialValue: model.customValue(for: task, field: field)?.textValue ?? "")
    }

    var body: some View {
        TextField("—", text: $text)
            .textFieldStyle(.plain)
            .lineLimit(1)
            .focused($focused)
            .onSubmit(commit)
            .onChange(of: focused) { _, isFocused in
                if !isFocused { commit() }
            }
            .onChange(of: model.customValue(for: task, field: field)?.textValue) { _, new in
                if !focused { text = new ?? "" }
            }
    }

    private func commit() {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let current = model.customValue(for: task, field: field)?.textValue ?? ""
        guard trimmed != current else { return }
        model.setCustomText(trimmed.isEmpty ? nil : trimmed, field: field, on: task)
    }
}

private struct CustomDateCell: View {
    let model: AppModel
    let task: TaskItem
    let field: CustomField

    private var day: String? {
        model.customValue(for: task, field: field)?.dateValue
    }

    var body: some View {
        Menu {
            Button("Today") { model.setCustomDate(Day.today, field: field, on: task) }
            Button("Tomorrow") { model.setCustomDate(Day.string(daysFromToday: 1), field: field, on: task) }
            Button("In a week") { model.setCustomDate(Day.string(daysFromToday: 7), field: field, on: task) }
            if day != nil {
                Divider()
                Button("Clear") { model.setCustomDate(nil, field: field, on: task) }
            }
        } label: {
            Group {
                if let day {
                    DueChip(dueDate: day, isDone: task.status == .done)
                } else {
                    Text("—").foregroundStyle(.tertiary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
    }
}

private struct CustomSelectCell: View {
    let model: AppModel
    let task: TaskItem
    let field: CustomField

    private var chosen: [CustomFieldOption] {
        model.options(of: field, for: task)
    }

    var body: some View {
        Menu {
            if field.options.isEmpty {
                Text("Add options in Project Settings")
            } else {
                ForEach(field.options, id: \.id) { option in
                    Toggle(option.name, isOn: Binding(
                        get: { chosen.contains(where: { $0.id == option.id }) },
                        set: { _ in model.toggle(option, field: field, on: task) }
                    ))
                }
                if !chosen.isEmpty {
                    Divider()
                    Button("Clear") { model.setCustomOptions([], field: field, on: task) }
                }
            }
        } label: {
            Group {
                if chosen.isEmpty {
                    Text("—").foregroundStyle(.tertiary)
                } else if chosen.count > 2 {
                    Chip {
                        Circle().fill(Palette.color(chosen[0].color)).frame(width: 7, height: 7)
                        Text("\(chosen.count)").foregroundStyle(.secondary)
                    }
                    .help(chosen.map(\.name).joined(separator: ", "))
                } else {
                    HStack(spacing: 4) {
                        ForEach(chosen, id: \.id) { OptionChip(option: $0) }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
    }
}
