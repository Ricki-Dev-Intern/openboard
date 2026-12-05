import AppKit
import SwiftUI

/// Notes and descriptions are Markdown under the hood, shown as WYSIWYG: markers (`**`, `- `,
/// `[text](url)`, …) stay hidden and you see the effect (bold, bullets, clickable links) while typing.
/// Storage is still plain Markdown, so export, CLI, MCP, and older builds keep working.
///
/// Covered: `#` headings, `-`/`*`/`+` bullets, numbered lists, `- [ ]` and `- [x]` checklists, `>`
/// quotes, fenced code, `---` rules, and inline **bold**, *italic*, `code`, ~~strikethrough~~, and
/// [links](https://example.com). A Teams-style format toggle (top-right) reveals Bold, Italic,
/// Bullets, and Link; ⌘B / ⌘I toggle emphasis without ever showing `*` / `**`.
struct MarkdownEditor: View {
    @Binding var text: String
    var placeholder = ""
    /// Section label on the left of the header row (e.g. "Notes"). Uses the same body font as
    /// Status / Type / Priority so the Notes block matches the property list above it.
    var title: String? = nil
    /// When false, only the WYSIWYG field shows (no format toggle or tools).
    var showsFormatBar = true
    /// Called when the editor gains (true) or loses (false) the keyboard.
    var onFocusChange: (Bool) -> Void = { _ in }

    @ViewState private var bridge = MarkdownEditorBridge()
    /// Format tools stay collapsed until the A+pen toggle is clicked (Teams-style).
    @ViewState private var formatExpanded = false

    var body: some View {
        // Header chrome (label + A+pen) sits in the top corners; a hairline separates it from the editor.
        VStack(alignment: .leading, spacing: 0) {
            if title != nil || showsFormatBar {
                HStack(spacing: 4) {
                    if let title {
                        Text(title)
                    }
                    Spacer(minLength: 0)
                    if showsFormatBar {
                        if formatExpanded {
                            MarkdownFormatTools(bridge: bridge)
                        }
                        FormatToggleButton(isExpanded: formatExpanded) {
                            formatExpanded.toggle()
                        }
                    }
                }
                .frame(minHeight: 24)
                .accessibilityElement(children: .contain)
                .accessibilityLabel(title.map { "\($0) formatting" } ?? "Notes formatting")

                // Light hairline under the header row — chrome above, notes content below.
                Rectangle()
                    .fill(Color.primary.opacity(0.12))
                    .frame(height: 1)
                    .padding(.top, 4)
            }
            // Top-leading content (not vertically centered in the tall Notes box).
            MarkdownTextEditor(text: $text, placeholder: placeholder, bridge: bridge, onFocusChange: onFocusChange)
                .padding(.top, 8)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }
}

/// Holds the AppKit text view so the SwiftUI format controls can run Bold / Italic / Bullets / Link.
final class MarkdownEditorBridge {
    weak var textView: MarkdownTextView?
}

/// Teams-style A+pen control: expands or collapses Bold / Italic / Bullets / Link on the Notes header row.
private struct FormatToggleButton: View {
    var isExpanded: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            // A with a small pencil — reads like Teams' format toggle; glass circle matches panel chrome.
            // Pencil badge sits low-right, so nudge the composite up/left for optical center in the circle.
            ZStack {
                Text("A")
                    .font(.system(size: 12, weight: .semibold))
                    .offset(x: -1.5, y: -1.5)
                Image(systemName: "pencil")
                    .font(.system(size: 6.5, weight: .bold))
                    .offset(x: 4.5, y: 3.5)
            }
            .offset(x: -0.5, y: -1)
            .foregroundStyle(isExpanded ? Color.accentColor : Color.primary)
            .frame(width: 26, height: 26)
            .contentShape(Circle())
            .liquidGlass(in: Circle(), interactive: true)
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
        .help(isExpanded ? "Hide formatting" : "Show formatting")
        .accessibilityLabel(isExpanded ? "Hide formatting" : "Show formatting")
        .accessibilityAddTraits(isExpanded ? .isSelected : [])
    }
}

/// Bold, italic, bullet list, and hyperlink tools revealed by `FormatToggleButton`.
private struct MarkdownFormatTools: View {
    let bridge: MarkdownEditorBridge

    var body: some View {
        HStack(spacing: 2) {
            FormatBarButton(symbol: "bold", help: "Bold (⌘B)") {
                bridge.textView?.window?.makeFirstResponder(bridge.textView)
                bridge.textView?.applyBold()
            }
            FormatBarButton(symbol: "italic", help: "Italic (⌘I)") {
                bridge.textView?.window?.makeFirstResponder(bridge.textView)
                bridge.textView?.applyItalic()
            }
            FormatBarButton(symbol: "list.bullet", help: "Bullet list") {
                bridge.textView?.window?.makeFirstResponder(bridge.textView)
                bridge.textView?.toggleBulletList()
            }
            FormatBarButton(symbol: "link", help: "Add or edit hyperlink") {
                bridge.textView?.window?.makeFirstResponder(bridge.textView)
                bridge.textView?.insertOrEditLink()
            }
        }
    }
}

private struct FormatBarButton: View {
    let symbol: String
    let help: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .frame(width: 26, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help)
        .accessibilityLabel(help)
    }
}

/// AppKit WYSIWYG field used by `MarkdownEditor` (Markdown storage, visual rendering).
private struct MarkdownTextEditor: NSViewRepresentable {
    @Binding var text: String
    var placeholder = ""
    var bridge: MarkdownEditorBridge
    var onFocusChange: (Bool) -> Void = { _ in }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        // TextKit 1, for the layout manager delegate that hides Markdown characters.
        let storage = NSTextStorage()
        let layout = NSLayoutManager()
        storage.addLayoutManager(layout)
        let container = NSTextContainer(size: NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude))
        container.widthTracksTextView = true
        layout.addTextContainer(container)
        let view = MarkdownTextView(frame: .zero, textContainer: container)
        layout.delegate = context.coordinator
        view.delegate = context.coordinator
        view.coordinator = context.coordinator
        view.isRichText = false
        view.allowsUndo = true
        view.drawsBackground = false
        view.isAutomaticQuoteSubstitutionEnabled = false
        view.isAutomaticDashSubstitutionEnabled = false
        // Small top inset so “Add notes…” sits at the top-left of the content area (not centered).
        view.textContainerInset = NSSize(width: 0, height: 0)
        view.textContainer?.lineFragmentPadding = 0
        view.isVerticallyResizable = true
        view.isHorizontallyResizable = false
        view.autoresizingMask = [.width, .height]
        view.minSize = NSSize(width: 0, height: 0)
        view.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        view.placeholder = placeholder
        view.string = text
        view.typingAttributes = MarkdownStyler.baseAttributes

        let scroll = NSScrollView()
        scroll.documentView = view
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = false
        scroll.hasHorizontalScroller = false
        scroll.autohidesScrollers = true
        context.coordinator.view = view
        bridge.textView = view
        context.coordinator.restyle()
        return scroll
    }

    /// Grows with its text, but also fills a taller proposal so empty notes stay top-aligned in the Notes box
    /// (a short document view inside a tall `NSScrollView` would otherwise sit vertically centered).
    func sizeThatFits(_ proposal: ProposedViewSize, nsView scroll: NSScrollView, context: Context) -> CGSize? {
        guard let view = scroll.documentView as? NSTextView, let layout = view.layoutManager, let container = view.textContainer,
              let width = proposal.width, width > 0
        else { return nil }
        container.size = NSSize(width: width - view.textContainerInset.width * 2, height: .greatestFiniteMagnitude)
        layout.ensureLayout(for: container)
        let contentHeight = layout.usedRect(for: container).height + view.textContainerInset.height * 2 + 6
        let height = max(ceil(contentHeight), proposal.height.map(ceil) ?? ceil(contentHeight))
        let size = CGSize(width: width, height: height)
        // Keep the text view as tall as the scroll clip so the caret / placeholder stay at the top.
        view.minSize = NSSize(width: 0, height: height)
        view.frame.size = size
        return size
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        context.coordinator.parent = self
        bridge.textView = scroll.documentView as? MarkdownTextView
        guard let view = scroll.documentView as? MarkdownTextView else { return }
        view.placeholder = placeholder
        if view.string != text {
            let selection = view.selectedRanges
            // New text from outside (another work item, an agent): the old undo steps no longer fit it.
            view.undoManager?.removeAllActions(withTarget: view)
            if let storage = view.textStorage { view.undoManager?.removeAllActions(withTarget: storage) }
            view.string = text
            let length = (text as NSString).length
            view.selectedRanges = selection.map { NSValue(range: NSRange(location: min($0.rangeValue.location, length), length: 0)) }
            context.coordinator.restyle()
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate, NSLayoutManagerDelegate {
        var parent: MarkdownTextEditor
        weak var view: MarkdownTextView?

        init(_ parent: MarkdownTextEditor) { self.parent = parent }

        func textDidChange(_ notification: Notification) {
            guard let view else { return }
            parent.text = view.string
            restyle()
        }

        func focusChanged(_ isFocused: Bool) {
            parent.onFocusChange(isFocused)
        }

        /// Always hide markers (`active: nil`) so Notes stay WYSIWYG while focused.
        func restyle() {
            guard let view, let storage = view.textStorage else { return }
            MarkdownStyler.style(storage, active: nil)
            // Empty `**|**` / `*|*` shells (caret between delimiters) are not matched by the
            // bold/italic regexes; keep those markers hidden so Bold/Italic never flash raw stars.
            MarkdownStyler.hideEmptyEmphasisShell(around: view.selectedRange(), in: storage)
            if let layout = view.layoutManager {
                let all = NSRange(location: 0, length: storage.length)
                layout.invalidateGlyphs(forCharacterRange: all, changeInLength: 0, actualCharacterRange: nil)
                layout.invalidateLayout(forCharacterRange: all, actualCharacterRange: nil)
            }
            // Pending Bold/Italic (empty caret) keeps the trait on typingAttributes; otherwise reset.
            if let marker = view.pendingEmphasisMarker {
                view.typingAttributes = MarkdownStyler.attributes(having: marker == "**" || marker == "__" ? .boldFontMask : .italicFontMask)
            } else if MarkdownStyler.isCaretInEmptyEmphasisShell(view.selectedRange(), in: storage) {
                // Keep the visual trait while the caret sits in a hidden empty shell.
                let trait = MarkdownStyler.emphasisTraitAroundCaret(view.selectedRange(), in: storage) ?? []
                view.typingAttributes = trait.isEmpty ? MarkdownStyler.baseAttributes : MarkdownStyler.attributes(having: trait)
            } else {
                view.typingAttributes = MarkdownStyler.baseAttributes
            }
            view.needsDisplay = true
        }

        // Hides the Markdown characters marked by the styler, and draws a bullet or a box in place
        // of a list marker.
        func layoutManager(
            _ layoutManager: NSLayoutManager, shouldGenerateGlyphs glyphs: UnsafePointer<CGGlyph>,
            properties: UnsafePointer<NSLayoutManager.GlyphProperty>, characterIndexes: UnsafePointer<Int>,
            font: NSFont, forGlyphRange glyphRange: NSRange
        ) -> Int {
            guard let storage = layoutManager.textStorage else { return 0 }
            let count = glyphRange.length
            var newGlyphs = Array(UnsafeBufferPointer(start: glyphs, count: count))
            var newProperties = Array(UnsafeBufferPointer(start: properties, count: count))
            var changed = false
            for index in 0..<count {
                let character = characterIndexes[index]
                guard character < storage.length else { continue }
                if storage.attribute(.markdownHidden, at: character, effectiveRange: nil) != nil {
                    newProperties[index] = .null
                    changed = true
                } else if let symbol = storage.attribute(.markdownSymbol, at: character, effectiveRange: nil) as? String {
                    let glyphFont = storage.attribute(.font, at: character, effectiveRange: nil) as? NSFont ?? font
                    var unichars = Array(symbol.utf16)
                    var glyph = CGGlyph()
                    if CTFontGetGlyphsForCharacters(glyphFont as CTFont, &unichars, &glyph, 1) {
                        newGlyphs[index] = glyph
                        changed = true
                    }
                }
            }
            guard changed else { return 0 }
            layoutManager.setGlyphs(newGlyphs, properties: newProperties, characterIndexes: characterIndexes, font: font, forGlyphRange: glyphRange)
            return count
        }
    }
}

/// One Markdown hyperlink in the notes field (`[label](url)`), used for Edit Link.
private final class MarkdownLinkMatch: NSObject {
    let range: NSRange
    let label: String
    let url: String

    init(range: NSRange, label: String, url: String) {
        self.range = range
        self.label = label
        self.url = url
    }
}

final class MarkdownTextView: NSTextView {
    // fileprivate: Coordinator is private to this file; default internal fails outside the type.
    fileprivate weak var coordinator: MarkdownTextEditor.Coordinator?
    var placeholder = "" { didSet { needsDisplay = true } }
    private(set) var isFocused = false
    /// When Bold/Italic is toggled with an empty caret, defer inserting `**`/`*` until the next
    /// character so the editor never flashes raw markers. Storage still becomes Markdown on type.
    fileprivate var pendingEmphasisMarker: String?

    override func becomeFirstResponder() -> Bool {
        let accepted = super.becomeFirstResponder()
        if accepted {
            isFocused = true
            coordinator?.focusChanged(true)
        }
        return accepted
    }

    override func resignFirstResponder() -> Bool {
        let accepted = super.resignFirstResponder()
        if accepted {
            isFocused = false
            pendingEmphasisMarker = nil
            coordinator?.focusChanged(false)
        }
        return accepted
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard isFocused, event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command else {
            return super.performKeyEquivalent(with: event)
        }
        switch event.charactersIgnoringModifiers {
        case "b": applyBold()
        case "i": applyItalic()
        default: return super.performKeyEquivalent(with: event)
        }
        return true
    }

    /// Toggles `**…**` on the selection. Empty caret: arm/disarm pending bold, or unwrap enclosing bold.
    func applyBold() {
        applyEmphasis(marker: "**")
    }

    /// Toggles `*…*` on the selection. Empty caret: arm/disarm pending italic, or unwrap enclosing italic.
    func applyItalic() {
        applyEmphasis(marker: "*")
    }

    private func applyEmphasis(marker: String) {
        let range = selectedRange()
        if range.length == 0 {
            // Caret inside existing emphasis of this kind → unwrap (toggle off), still no raw markers.
            if let span = emphasisSpan(around: range, marker: marker) {
                pendingEmphasisMarker = nil
                unwrapEmphasis(span)
                return
            }
            // Toggle pending format — never insert an empty `**|**` / `*|*` shell (those flash as stars).
            if pendingEmphasisMarker == marker {
                pendingEmphasisMarker = nil
                typingAttributes = MarkdownStyler.baseAttributes
            } else {
                pendingEmphasisMarker = marker
                let trait: NSFontTraitMask = marker == "**" || marker == "__" ? .boldFontMask : .italicFontMask
                typingAttributes = MarkdownStyler.attributes(having: trait)
            }
            return
        }
        pendingEmphasisMarker = nil
        toggleSelection(marker: marker)
    }

    /// First character after pending Bold/Italic becomes `**char**` / `*char*` in one WYSIWYG edit.
    override func insertText(_ insertString: Any, replacementRange: NSRange) {
        let range = replacementRange.location == NSNotFound ? selectedRange() : replacementRange
        let text: String? = {
            if let string = insertString as? String { return string }
            if let attributed = insertString as? NSAttributedString { return attributed.string }
            return nil
        }()
        if let marker = pendingEmphasisMarker, range.length == 0, let text, !text.isEmpty,
           text.rangeOfCharacter(from: .newlines) == nil
        {
            pendingEmphasisMarker = nil
            wrapInsertedText(text, marker: marker, at: range.location)
            return
        }
        super.insertText(insertString, replacementRange: replacementRange)
    }

    /// Toggles a `- ` bullet on each selected paragraph. Keeps checklist lines as-is when adding
    /// bullets; removing a bullet leaves the rest of the line intact.
    func toggleBulletList() {
        let ns = string as NSString
        let selection = selectedRange()
        if ns.length == 0 {
            insertText("- ", replacementRange: NSRange(location: 0, length: 0))
            return
        }
        let block = ns.paragraphRange(for: selection)
        var lines: [String] = []
        ns.enumerateSubstrings(in: block, options: [.byParagraphs, .substringNotRequired]) { _, range, _, _ in
            lines.append(ns.substring(with: range))
        }
        if lines.isEmpty {
            insertText("- ", replacementRange: selection)
            return
        }
        let bullet = try! NSRegularExpression(pattern: #"^(\s*)([-*+])\s+"#)
        let check = try! NSRegularExpression(pattern: #"^(\s*)([-*+])\s+\[[ xX]\]\s+"#)
        let nonEmpty = lines.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        let allBulleted = !nonEmpty.isEmpty && nonEmpty.allSatisfy { line in
            let body = line.hasSuffix("\n") ? String(line.dropLast()) : line
            let local = NSRange(location: 0, length: (body as NSString).length)
            return bullet.firstMatch(in: body, range: local) != nil
                || check.firstMatch(in: body, range: local) != nil
        }
        let replacement = lines.map { raw -> String in
            let hasNewline = raw.hasSuffix("\n")
            let body = hasNewline ? String(raw.dropLast()) : raw
            let local = NSRange(location: 0, length: (body as NSString).length)
            let next: String
            if allBulleted {
                if let match = check.firstMatch(in: body, range: local) {
                    next = (body as NSString).substring(from: match.range.length)
                } else if let match = bullet.firstMatch(in: body, range: local) {
                    next = (body as NSString).substring(from: match.range.length)
                } else {
                    next = body
                }
            } else if body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                next = body
            } else if check.firstMatch(in: body, range: local) != nil || bullet.firstMatch(in: body, range: local) != nil {
                next = body
            } else {
                next = "- " + body
            }
            return next + (hasNewline ? "\n" : "")
        }.joined()
        insertText(replacement, replacementRange: block)
        setSelectedRange(NSRange(location: block.location, length: (replacement as NSString).length))
    }

    /// Prompts for display text and a URL (Outlook-style), then inserts or replaces `[text](url)`.
    /// When the caret/selection sits on an existing Markdown link, fields are pre-filled for edit.
    func insertOrEditLink() {
        presentLinkDialog(editing: markdownLink(at: selectedRange()))
    }

    /// Right-click on a hyperlink offers Edit Link, which opens the same dialog pre-filled.
    override func menu(for event: NSEvent) -> NSMenu? {
        let point = convert(event.locationInWindow, from: nil)
        var fraction: CGFloat = 0
        let index: Int
        if let layout = layoutManager, let container = textContainer {
            let glyph = layout.glyphIndex(
                for: NSPoint(x: point.x - textContainerOrigin.x, y: point.y - textContainerOrigin.y),
                in: container, fractionOfDistanceThroughGlyph: &fraction
            )
            index = layout.characterIndexForGlyph(at: glyph)
        } else {
            index = characterIndexForInsertion(at: point)
        }
        guard let link = markdownLink(at: NSRange(location: index, length: 0)) else {
            return super.menu(for: event)
        }
        let menu = NSMenu(title: "")
        let edit = NSMenuItem(title: "Edit Link", action: #selector(editLinkFromContextMenu(_:)), keyEquivalent: "")
        edit.target = self
        edit.representedObject = link
        menu.addItem(edit)
        if let base = super.menu(for: event) {
            menu.addItem(.separator())
            for item in base.items {
                guard let copy = item.copy() as? NSMenuItem else { continue }
                menu.addItem(copy)
            }
        }
        return menu
    }

    @objc private func editLinkFromContextMenu(_ sender: NSMenuItem) {
        let existing = sender.representedObject as? MarkdownLinkMatch
        presentLinkDialog(editing: existing)
    }

    /// Outlook-style Add/Edit Link dialog. Storage stays Markdown; WYSIWYG restyles after insert.
    private func presentLinkDialog(editing existing: MarkdownLinkMatch?) {
        let selection = selectedRange()
        let selected = (string as NSString).substring(with: selection)
        let alert = NSAlert()
        alert.messageText = existing == nil ? "Add Link" : "Edit Link"
        alert.addButton(withTitle: existing == nil ? "Add" : "Save")
        alert.addButton(withTitle: "Cancel")

        // Frame-based accessory: an unconstrained NSStackView lets NSAlert crush empty fields.
        let width: CGFloat = 340
        let labelH: CGFloat = 16
        let fieldH: CGFloat = 22
        let gap: CGFloat = 4
        let section: CGFloat = 10
        // Bottom → top (AppKit y grows upward): URL field, URL label, Display field, Display label.
        var y: CGFloat = 0
        let urlField = NSTextField(frame: NSRect(x: 0, y: y, width: width, height: fieldH))
        urlField.placeholderString = "https://…"
        urlField.stringValue = existing?.url ?? ""
        urlField.cell?.wraps = false
        urlField.cell?.isScrollable = true
        y += fieldH + gap
        let urlLabel = NSTextField(labelWithString: "Web address (URL)")
        urlLabel.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        urlLabel.frame = NSRect(x: 0, y: y, width: width, height: labelH)
        y += labelH + section
        let displayField = NSTextField(frame: NSRect(x: 0, y: y, width: width, height: fieldH))
        displayField.placeholderString = "Text to display"
        if let existing {
            displayField.stringValue = existing.label
        } else {
            displayField.stringValue = selected.isEmpty ? "" : selected
        }
        displayField.cell?.wraps = false
        displayField.cell?.isScrollable = true
        y += fieldH + gap
        let displayLabel = NSTextField(labelWithString: "Display as")
        displayLabel.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        displayLabel.frame = NSRect(x: 0, y: y, width: width, height: labelH)
        y += labelH

        let accessory = NSView(frame: NSRect(x: 0, y: 0, width: width, height: y))
        accessory.addSubview(urlField)
        accessory.addSubview(urlLabel)
        accessory.addSubview(displayField)
        accessory.addSubview(displayLabel)
        alert.accessoryView = accessory
        let focusURL = existing != nil || !selected.isEmpty
        alert.window.initialFirstResponder = focusURL ? urlField : displayField

        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let label = displayField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        var target = urlField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !label.isEmpty, !target.isEmpty else { return }
        // Escape Markdown link metacharacters lightly so the note stays valid text.
        let safeLabel = label.replacingOccurrences(of: "[", with: "\\[").replacingOccurrences(of: "]", with: "\\]")
        if target.contains(" "), !target.hasPrefix("<") { target = "<\(target)>" }
        let markdown = "[\(safeLabel)](\(target))"
        let replaceRange = existing?.range ?? selection
        insertText(markdown, replacementRange: replaceRange)
        let inserted = (markdown as NSString).length
        setSelectedRange(NSRange(location: replaceRange.location + inserted, length: 0))
        coordinator?.restyle()
    }

    /// Finds a Markdown `[label](url)` whose full span contains `range` (caret or selection).
    private func markdownLink(at range: NSRange) -> MarkdownLinkMatch? {
        let ns = string as NSString
        let all = NSRange(location: 0, length: ns.length)
        guard all.length > 0 else { return nil }
        let pattern = try! NSRegularExpression(pattern: #"\[([^\]\n]+)\]\(([^)\s]+)\)"#)
        let probe = range.length == 0
            ? NSRange(location: min(range.location, max(all.length - 1, 0)), length: all.length == 0 ? 0 : 1)
            : range
        for match in pattern.matches(in: string, range: all) {
            if NSIntersectionRange(match.range, probe).length > 0
                || (range.length == 0 && range.location >= match.range.location
                    && range.location <= NSMaxRange(match.range))
            {
                return MarkdownLinkMatch(
                    range: match.range,
                    label: ns.substring(with: match.range(at: 1)),
                    url: ns.substring(with: match.range(at: 2))
                )
            }
        }
        return nil
    }

    /// Toggle wrap/unwrap for a non-empty selection. Always batched so `*`/`**` never paint.
    private func toggleSelection(marker: String) {
        let range = selectedRange()
        if let span = emphasisSpan(around: range, marker: marker) {
            unwrapEmphasis(span)
            return
        }
        let selected = (string as NSString).substring(with: range)
        replaceWithEmphasis(
            marker + selected + marker,
            replacing: range,
            marker: marker,
            innerLength: (selected as NSString).length
        )
    }

    /// Inserts `marker + text + marker` at `location` (pending Bold/Italic path) without flashing markers.
    private func wrapInsertedText(_ text: String, marker: String, at location: Int) {
        let range = NSRange(location: location, length: 0)
        replaceWithEmphasis(marker + text + marker, replacing: range, marker: marker, innerLength: (text as NSString).length)
    }

    /// Finds a bold/italic span whose inner text or full `marker…marker` equals `range`, or that
    /// encloses a caret. Matching the styler's patterns keeps toggle on/off in sync with WYSIWYG.
    private func emphasisSpan(around range: NSRange, marker: String) -> (full: NSRange, inner: NSRange)? {
        let isBold = marker == "**" || marker == "__"
        let pattern = isBold
            ? #"(\*\*|__)(?=\S)(.+?)(?<=\S)\1"#
            : #"(?<![*_\w])([*_])(?=[^\s*_])(.+?)(?<=[^\s*_])\1(?![*_\w])"#
        let regex = try! NSRegularExpression(pattern: pattern)
        let ns = string as NSString
        let all = NSRange(location: 0, length: ns.length)
        guard all.length > 0 else { return nil }
        for match in regex.matches(in: string, range: all) {
            let full = match.range
            let inner = match.range(at: 2)
            if range.length == 0 {
                if range.location >= inner.location && range.location <= NSMaxRange(inner) {
                    return (full, inner)
                }
            } else if NSEqualRanges(range, inner) || NSEqualRanges(range, full) {
                return (full, inner)
            }
        }
        // Fallback: markers of exactly this delimiter immediately outside the selection
        // (covers nested shells like `****hello****` the regex may not treat as one span).
        return adjacentEmphasisMarkers(around: range, marker: marker)
    }

    /// True when `marker` sits immediately outside `range` (and isn't half of a longer delimiter).
    private func adjacentEmphasisMarkers(around range: NSRange, marker: String) -> (full: NSRange, inner: NSRange)? {
        let ns = string as NSString
        let len = (marker as NSString).length
        guard range.length > 0, range.location >= len, NSMaxRange(range) + len <= ns.length else { return nil }
        let open = NSRange(location: range.location - len, length: len)
        let close = NSRange(location: NSMaxRange(range), length: len)
        guard ns.substring(with: open) == marker, ns.substring(with: close) == marker else { return nil }
        if len == 1 {
            // Don't treat the inner stars of `**…**` as italic.
            if open.location > 0, ns.substring(with: NSRange(location: open.location - 1, length: 1)) == marker {
                return nil
            }
            if NSMaxRange(close) < ns.length, ns.substring(with: NSRange(location: NSMaxRange(close), length: 1)) == marker {
                return nil
            }
        }
        return (NSRange(location: open.location, length: range.length + len * 2), range)
    }

    /// Removes open/close markers in one paint cycle; selection lands on the plain inner text.
    private func unwrapEmphasis(_ span: (full: NSRange, inner: NSRange)) {
        let innerText = (string as NSString).substring(with: span.inner)
        replacePlain(innerText, replacing: span.full, selectLength: (innerText as NSString).length)
    }

    /// Single paint cycle: replace → style → hide delimiters → select inner → notify.
    /// Avoids `insertText`, which painted raw `*`/`**` for a frame before `textDidChange` restyled.
    private func replaceWithEmphasis(_ wrapped: String, replacing range: NSRange, marker: String, innerLength: Int) {
        guard let storage = textStorage else { return }
        guard shouldChangeText(in: range, replacementString: wrapped) else { return }
        let markerLength = (marker as NSString).length
        let trait: NSFontTraitMask = markerLength >= 2 ? .boldFontMask : .italicFontMask

        storage.beginEditing()
        storage.replaceCharacters(in: range, with: wrapped)
        let full = NSRange(location: range.location, length: (wrapped as NSString).length)
        storage.setAttributes(MarkdownStyler.baseAttributes, range: full)
        MarkdownStyler.style(storage, active: nil)
        let open = NSRange(location: range.location, length: markerLength)
        let close = NSRange(location: range.location + markerLength + innerLength, length: markerLength)
        MarkdownStyler.hideEmphasisDelimiters(open: open, close: close, trait: trait, innerLength: innerLength, in: storage)
        storage.endEditing()

        setSelectedRange(NSRange(location: range.location + markerLength, length: innerLength))
        typingAttributes = MarkdownStyler.attributes(having: trait)
        // didChangeText → coordinator restyle; markers stay hidden (regex match or empty-shell helper).
        didChangeText()
    }

    /// Plain replace (unwrap path): style in the same edit so leftover markers never flash.
    private func replacePlain(_ text: String, replacing range: NSRange, selectLength: Int) {
        guard let storage = textStorage else { return }
        guard shouldChangeText(in: range, replacementString: text) else { return }

        storage.beginEditing()
        storage.replaceCharacters(in: range, with: text)
        let full = NSRange(location: range.location, length: (text as NSString).length)
        if full.length > 0 {
            storage.setAttributes(MarkdownStyler.baseAttributes, range: full)
        }
        MarkdownStyler.style(storage, active: nil)
        storage.endEditing()

        setSelectedRange(NSRange(location: range.location, length: selectLength))
        typingAttributes = MarkdownStyler.baseAttributes
        didChangeText()
    }

    /// The code blocks on screen: their panels and the code a copy button copies.
    private var codeBlocks: [(panel: NSRect, code: String)] = []
    private var copiedBlock: Int?

    private func copyButtonRect(for panel: NSRect) -> NSRect {
        NSRect(x: panel.maxX - 28, y: panel.minY + 6, width: 20, height: 20)
    }

    /// Each code block is one rounded panel across the editor's width, behind its text.
    override func drawBackground(in rect: NSRect) {
        super.drawBackground(in: rect)
        codeBlocks = []
        guard let layout = layoutManager, let container = textContainer, let storage = textStorage, storage.length > 0 else { return }
        let text = storage.string as NSString
        // A block's lines are separate runs (the newlines between them carry no attribute): join them.
        var ranges: [(block: Int, range: NSRange)] = []
        storage.enumerateAttribute(.markdownCodeBlock, in: NSRange(location: 0, length: storage.length)) { value, range, _ in
            guard let block = value as? Int else { return }
            if let last = ranges.last, last.block == block {
                ranges[ranges.count - 1].range = NSUnionRange(last.range, range)
            } else {
                ranges.append((block, range))
            }
        }
        for (_, range) in ranges {
            let glyphs = layout.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
            var panel = layout.boundingRect(forGlyphRange: glyphs, in: container)
            panel.origin.x = 0
            panel.size.width = container.size.width
            panel = panel.offsetBy(dx: textContainerOrigin.x, dy: textContainerOrigin.y).insetBy(dx: 0, dy: -3)
            // The space before the block's first line is a gap above the panel, not part of it.
            if let first = storage.attribute(.paragraphStyle, at: range.location, effectiveRange: nil) as? NSParagraphStyle {
                panel.origin.y += first.paragraphSpacingBefore
                panel.size.height -= first.paragraphSpacingBefore
            }
            NSColor.secondaryLabelColor.withAlphaComponent(0.1).setFill()
            NSBezierPath(roundedRect: panel, xRadius: 8, yRadius: 8).fill()
            // The code: the block's lines without its fence lines.
            var lines = text.substring(with: range).components(separatedBy: "\n")
            if lines.first?.trimmingCharacters(in: .whitespaces).hasPrefix("```") == true { lines.removeFirst() }
            while let last = lines.last, last.isEmpty || last.trimmingCharacters(in: .whitespaces).hasPrefix("```") { lines.removeLast() }
            codeBlocks.append((panel, lines.joined(separator: "\n")))
        }
        window?.invalidateCursorRects(for: self)
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        if let index = codeBlocks.firstIndex(where: { copyButtonRect(for: $0.panel).insetBy(dx: -4, dy: -4).contains(point) }) {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(codeBlocks[index].code, forType: .string)
            copiedBlock = index
            needsDisplay = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
                self?.copiedBlock = nil
                self?.needsDisplay = true
            }
            return
        }
        super.mouseDown(with: event)
    }

    override func resetCursorRects() {
        super.resetCursorRects()
        for block in codeBlocks { addCursorRect(copyButtonRect(for: block.panel), cursor: .pointingHand) }
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        // A copy button in each code block's top right corner; a check for a moment after a copy.
        for (index, block) in codeBlocks.enumerated() {
            let symbol = copiedBlock == index ? "checkmark" : "doc.on.doc"
            let configuration = NSImage.SymbolConfiguration(pointSize: 11, weight: .medium)
                .applying(.init(paletteColors: [copiedBlock == index ? .controlAccentColor : .secondaryLabelColor]))
            if let image = NSImage(systemSymbolName: symbol, accessibilityDescription: "Copy code")?.withSymbolConfiguration(configuration) {
                let button = copyButtonRect(for: block.panel)
                let size = image.size
                image.draw(in: NSRect(x: button.midX - size.width / 2, y: button.midY - size.height / 2, width: size.width, height: size.height))
            }
        }
        guard string.isEmpty, !placeholder.isEmpty else { return }
        let attributes: [NSAttributedString.Key: Any] = [
            .font: MarkdownStyler.bodyFont,
            .foregroundColor: NSColor.tertiaryLabelColor,
        ]
        (placeholder as NSString).draw(at: NSPoint(x: textContainerInset.width, y: textContainerInset.height), withAttributes: attributes)
    }
}

extension NSAttributedString.Key {
    /// A Markdown character drawn with no width (WYSIWYG; storage still holds the raw marker).
    static let markdownHidden = NSAttributedString.Key("OAMarkdownHidden")
    /// A list marker drawn as this symbol (a bullet, a box) instead of `-` / `- [ ]`.
    static let markdownSymbol = NSAttributedString.Key("OAMarkdownSymbol")
    /// The number of the code block a line belongs to, its fence lines included.
    static let markdownCodeBlock = NSAttributedString.Key("OAMarkdownCodeBlock")
}

/// Sets WYSIWYG attributes: styles everywhere, and hidden characters / list symbols on lines outside
/// `active`. Pass `active: nil` (the Notes editor does) to hide markers on every line.
enum MarkdownStyler {
    static let bodyFont = NSFont.systemFont(ofSize: NSFont.systemFontSize + 1)
    static let codeFont = NSFont.monospacedSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
    static var baseAttributes: [NSAttributedString.Key: Any] {
        [.font: bodyFont, .foregroundColor: NSColor.labelColor]
    }

    /// Body font with a trait — used for pending Bold/Italic typing and emphasis shells.
    static func attributes(having trait: NSFontTraitMask) -> [NSAttributedString.Key: Any] {
        [.font: NSFontManager.shared.convert(bodyFont, toHaveTrait: trait), .foregroundColor: NSColor.labelColor]
    }

    /// Hides open/close emphasis delimiters and applies `trait` to the inner span (if any).
    static func hideEmphasisDelimiters(
        open: NSRange, close: NSRange, trait: NSFontTraitMask, innerLength: Int, in storage: NSTextStorage
    ) {
        for marker in [open, close] where marker.length > 0 && NSMaxRange(marker) <= storage.length {
            storage.addAttribute(.foregroundColor, value: NSColor.secondaryLabelColor, range: marker)
            storage.addAttribute(.markdownHidden, value: true, range: marker)
        }
        guard innerLength > 0 else { return }
        let inner = NSRange(location: NSMaxRange(open), length: innerLength)
        guard NSMaxRange(inner) <= storage.length else { return }
        storage.enumerateAttribute(.font, in: inner) { value, subrange, _ in
            let font = value as? NSFont ?? bodyFont
            storage.addAttribute(.font, value: NSFontManager.shared.convert(font, toHaveTrait: trait), range: subrange)
        }
    }

    /// Empty `**|**` / `*|*` (caret between matching markers, no content) — regexes require `\S`.
    static func hideEmptyEmphasisShell(around selection: NSRange, in storage: NSTextStorage) {
        guard selection.length == 0,
              let found = emptyEmphasisShell(at: selection.location, in: storage)
        else { return }
        hideEmphasisDelimiters(
            open: found.open, close: found.close, trait: found.trait, innerLength: 0, in: storage
        )
    }

    static func isCaretInEmptyEmphasisShell(_ selection: NSRange, in storage: NSTextStorage) -> Bool {
        selection.length == 0 && emptyEmphasisShell(at: selection.location, in: storage) != nil
    }

    static func emphasisTraitAroundCaret(_ selection: NSRange, in storage: NSTextStorage) -> NSFontTraitMask? {
        guard selection.length == 0 else { return nil }
        return emptyEmphasisShell(at: selection.location, in: storage)?.trait
    }

    private static func emptyEmphasisShell(
        at caret: Int, in storage: NSTextStorage
    ) -> (open: NSRange, close: NSRange, trait: NSFontTraitMask)? {
        let text = storage.string as NSString
        guard text.length > 0, caret >= 0, caret <= text.length else { return nil }
        // Longer delimiters first so `****` is bold, not italic `*` inside.
        let candidates: [(String, NSFontTraitMask)] = [
            ("**", .boldFontMask), ("__", .boldFontMask),
            ("*", .italicFontMask), ("_", .italicFontMask),
        ]
        for (marker, trait) in candidates {
            let len = (marker as NSString).length
            guard caret >= len, caret + len <= text.length else { continue }
            let before = text.substring(with: NSRange(location: caret - len, length: len))
            let after = text.substring(with: NSRange(location: caret, length: len))
            guard before == marker, after == marker else { continue }
            if len == 1 {
                // Reject the middle of `****` / `____` (those are empty bold shells).
                if caret >= 2,
                   text.substring(with: NSRange(location: caret - 2, length: 1)) == marker
                {
                    continue
                }
                if caret + 1 < text.length,
                   text.substring(with: NSRange(location: caret + 1, length: 1)) == marker
                {
                    continue
                }
            }
            return (
                open: NSRange(location: caret - len, length: len),
                close: NSRange(location: caret, length: len),
                trait: trait
            )
        }
        return nil
    }

    private static func regex(_ pattern: String) -> NSRegularExpression {
        // The patterns are constants; a typo should fail loudly in development.
        try! NSRegularExpression(pattern: pattern)
    }

    private static let heading = regex(#"^(#{1,6})\s+"#)
    private static let check = regex(#"^(\s*)([-*+])\s+\[([ xX])\]\s+"#)
    private static let bullet = regex(#"^(\s*)([-*+])\s+"#)
    private static let numbered = regex(#"^(\s*)\d+[.)]\s+"#)
    private static let quote = regex(#"^>\s?"#)
    private static let rule = regex(#"^\s*(-{3,}|\*{3,}|_{3,})\s*$"#)
    private static let code = regex(#"`([^`\n]+)`"#)
    private static let fence = regex(#"^\s*(```)"#)
    private static let oneLineFence = regex(#"^\s*(```)(.+?)(```)\s*$"#)
    private static let bold = regex(#"(\*\*|__)(?=\S)(.+?)(?<=\S)\1"#)
    private static let italic = regex(#"(?<![*_\w])([*_])(?=[^\s*_])(.+?)(?<=[^\s*_])\1(?![*_\w])"#)
    private static let strike = regex(#"~~(?=\S)(.+?)(?<=\S)~~"#)
    private static let link = regex(#"\[([^\]\n]+)\]\(([^)\s]+)\)"#)

    static func style(_ storage: NSTextStorage, active: NSRange?) {
        let text = storage.string as NSString
        let all = NSRange(location: 0, length: text.length)
        storage.beginEditing()
        storage.setAttributes(baseAttributes, range: all)
        var inFence = false
        var language = ""
        var block = 0
        text.enumerateSubstrings(in: all, options: [.byParagraphs, .substringNotRequired]) { _, line, _, _ in
            let isActive = active.map { NSIntersectionRange($0, line).length > 0 || ($0.length == 0 && $0.location == line.location) } ?? false
            let raw = text.substring(with: line)
            let local = NSRange(location: 0, length: (raw as NSString).length)
            func absolute(_ range: NSRange) -> NSRange { NSRange(location: line.location + range.location, length: range.length) }
            // ```code``` on one line is inline code, not a fence.
            if !inFence, let match = oneLineFence.firstMatch(in: raw, range: local) {
                storage.addAttributes([.font: codeFont, .backgroundColor: codeBackground], range: absolute(match.range(at: 2)))
                for marker in [match.range(at: 1), match.range(at: 3)] {
                    storage.addAttributes([.font: codeFont, .foregroundColor: NSColor.secondaryLabelColor], range: absolute(marker))
                    if !isActive { storage.addAttribute(.markdownHidden, value: true, range: absolute(marker)) }
                }
                return
            }
            // A fence line opens or closes a code block, drawn as one panel (`MarkdownTextView`). Its
            // backticks hide while you're elsewhere; the language name stays as the panel's label.
            if let match = fence.firstMatch(in: raw, range: local) {
                if !inFence {
                    block += 1
                    language = (raw as NSString).substring(from: NSMaxRange(match.range(at: 1)))
                        .trimmingCharacters(in: .whitespaces).lowercased()
                }
                inFence.toggle()
                storage.addAttributes([
                    .font: codeFont, .foregroundColor: NSColor.secondaryLabelColor,
                    .paragraphStyle: codeParagraph, .markdownCodeBlock: block,
                ], range: line)
                if !isActive {
                    storage.addAttribute(.markdownHidden, value: true, range: absolute(match.range(at: 1)))
                    // Away from the caret a fence takes little room: a small language label on top, or
                    // just the panel's edge when there's nothing to show.
                    let label = (raw as NSString).substring(from: NSMaxRange(match.range(at: 1))).trimmingCharacters(in: .whitespaces)
                    storage.addAttributes(label.isEmpty ? fenceGap : fenceLabel, range: line)
                }
                return
            }
            if inFence {
                storage.addAttributes([.font: codeFont, .paragraphStyle: codeParagraph, .markdownCodeBlock: block], range: line)
                for (range, color) in SyntaxHighlighter.colors(for: raw, language: language) {
                    storage.addAttribute(.foregroundColor, value: color, range: absolute(range))
                }
                return
            }
            styleLine(storage, raw: raw, line: line, isActive: isActive)
        }
        storage.endEditing()
    }

    private static var codeBackground: NSColor { NSColor.secondaryLabelColor.withAlphaComponent(0.12) }

    /// A fence line with a language, away from the caret: the language, small.
    private static let fenceLabel: [NSAttributedString.Key: Any] = {
        let style = NSMutableParagraphStyle()
        style.firstLineHeadIndent = codePadding
        style.headIndent = codePadding
        style.maximumLineHeight = 16
        style.paragraphSpacingBefore = 8
        return [.font: NSFont.monospacedSystemFont(ofSize: 10, weight: .medium), .paragraphStyle: style]
    }()

    /// An empty fence line, away from the caret: a sliver, so the panel hugs its code.
    private static let fenceGap: [NSAttributedString.Key: Any] = {
        let style = NSMutableParagraphStyle()
        style.maximumLineHeight = 6
        style.minimumLineHeight = 6
        return [.font: NSFont.systemFont(ofSize: 4), .paragraphStyle: style]
    }()

    /// Lines of a code block sit inset in their panel.
    static let codePadding: CGFloat = 12
    private static let codeParagraph: NSParagraphStyle = {
        let style = NSMutableParagraphStyle()
        style.firstLineHeadIndent = codePadding
        style.headIndent = codePadding
        style.tailIndent = -codePadding
        style.lineSpacing = 2
        return style
    }()

    private static func styleLine(_ storage: NSTextStorage, raw: String, line: NSRange, isActive: Bool) {
        let local = NSRange(location: 0, length: (raw as NSString).length)
        func absolute(_ range: NSRange) -> NSRange { NSRange(location: line.location + range.location, length: range.length) }
        func hide(_ range: NSRange) {
            if !isActive, range.length > 0 { storage.addAttribute(.markdownHidden, value: true, range: absolute(range)) }
        }
        func dim(_ range: NSRange) {
            storage.addAttribute(.foregroundColor, value: NSColor.secondaryLabelColor, range: absolute(range))
        }
        var contentStart = 0

        if let match = heading.firstMatch(in: raw, range: local) {
            let level = match.range(at: 1).length
            let size: CGFloat = [22, 18, 16, 15, 14, 14][level - 1]
            storage.addAttribute(.font, value: NSFont.systemFont(ofSize: size, weight: .semibold), range: line)
            dim(match.range)
            hide(match.range)
            contentStart = match.range.length
        } else if let match = check.firstMatch(in: raw, range: local) {
            let isDone = (raw as NSString).substring(with: match.range(at: 3)) != " "
            let box = NSRange(location: match.range(at: 2).location, length: match.range.length - match.range(at: 2).location + match.range.location)
            dim(box)
            if !isActive {
                // "- [ ] " becomes one box: the dash draws the symbol, the rest takes no room.
                storage.addAttribute(.markdownSymbol, value: isDone ? "☑" : "□", range: absolute(NSRange(location: box.location, length: 1)))
                storage.addAttribute(.foregroundColor, value: isDone ? NSColor.controlAccentColor : NSColor.secondaryLabelColor, range: absolute(NSRange(location: box.location, length: 1)))
                hide(NSRange(location: box.location + 1, length: box.length - 2))
            }
            let rest = NSRange(location: match.range.length, length: local.length - match.range.length)
            if isDone, rest.length > 0 {
                storage.addAttributes([
                    .strikethroughStyle: NSUnderlineStyle.single.rawValue,
                    .foregroundColor: NSColor.secondaryLabelColor,
                ], range: absolute(rest))
            }
            contentStart = match.range.length
        } else if let match = bullet.firstMatch(in: raw, range: local) {
            let marker = match.range(at: 2)
            dim(marker)
            if !isActive {
                storage.addAttribute(.markdownSymbol, value: "•", range: absolute(marker))
                storage.addAttribute(.foregroundColor, value: NSColor.secondaryLabelColor, range: absolute(marker))
            }
            contentStart = match.range.length
        } else if let match = numbered.firstMatch(in: raw, range: local) {
            storage.addAttribute(.foregroundColor, value: NSColor.secondaryLabelColor, range: absolute(match.range))
            contentStart = match.range.length
        } else if let match = quote.firstMatch(in: raw, range: local) {
            dim(match.range)
            hide(match.range)
            storage.addAttribute(.foregroundColor, value: NSColor.secondaryLabelColor, range: absolute(NSRange(location: match.range.length, length: local.length - match.range.length)))
            let style = NSMutableParagraphStyle()
            style.firstLineHeadIndent = 10
            style.headIndent = 10
            storage.addAttribute(.paragraphStyle, value: style, range: line)
            contentStart = match.range.length
        } else if rule.firstMatch(in: raw, range: local) != nil {
            storage.addAttributes([.foregroundColor: NSColor.tertiaryLabelColor], range: line)
            if !isActive {
                storage.addAttribute(.strikethroughStyle, value: NSUnderlineStyle.single.rawValue, range: line)
                storage.addAttribute(.strikethroughColor, value: NSColor.separatorColor, range: line)
            }
            return
        }

        let content = NSRange(location: contentStart, length: local.length - contentStart)
        guard content.length > 0 else { return }

        // Inline code first; nothing else applies inside it.
        var codeRanges: [NSRange] = []
        for match in code.matches(in: raw, range: content) {
            codeRanges.append(match.range)
            storage.addAttributes([.font: codeFont, .backgroundColor: codeBackground], range: absolute(match.range(at: 1)))
            let open = NSRange(location: match.range.location, length: 1)
            let close = NSRange(location: NSMaxRange(match.range) - 1, length: 1)
            for marker in [open, close] {
                dim(marker)
                hide(marker)
            }
        }
        func outsideCode(_ range: NSRange) -> Bool {
            !codeRanges.contains { NSIntersectionRange($0, range).length > 0 }
        }
        func markers(_ match: NSTextCheckingResult, inner: Int) {
            let body = match.range(at: inner)
            let open = NSRange(location: match.range.location, length: body.location - match.range.location)
            let close = NSRange(location: NSMaxRange(body), length: NSMaxRange(match.range) - NSMaxRange(body))
            for marker in [open, close] {
                dim(marker)
                hide(marker)
            }
        }
        func addTrait(_ trait: NSFontTraitMask, to range: NSRange) {
            storage.enumerateAttribute(.font, in: absolute(range)) { value, subrange, _ in
                let font = value as? NSFont ?? bodyFont
                storage.addAttribute(.font, value: NSFontManager.shared.convert(font, toHaveTrait: trait), range: subrange)
            }
        }

        for match in bold.matches(in: raw, range: content) where outsideCode(match.range) {
            addTrait(.boldFontMask, to: match.range(at: 2))
            markers(match, inner: 2)
        }
        for match in italic.matches(in: raw, range: content) where outsideCode(match.range) {
            addTrait(.italicFontMask, to: match.range(at: 2))
            markers(match, inner: 2)
        }
        for match in strike.matches(in: raw, range: content) where outsideCode(match.range) {
            storage.addAttribute(.strikethroughStyle, value: NSUnderlineStyle.single.rawValue, range: absolute(match.range(at: 1)))
            markers(match, inner: 1)
        }
        for match in link.matches(in: raw, range: content) where outsideCode(match.range) {
            let label = match.range(at: 1)
            let target = (raw as NSString).substring(with: match.range(at: 2))
            if let url = URL(string: target) {
                storage.addAttribute(.link, value: url, range: absolute(label))
            }
            storage.addAttribute(.foregroundColor, value: NSColor.linkColor, range: absolute(label))
            let open = NSRange(location: match.range.location, length: 1)
            let close = NSRange(location: NSMaxRange(label), length: NSMaxRange(match.range) - NSMaxRange(label))
            for marker in [open, close] {
                dim(marker)
                hide(marker)
            }
        }
    }
}

/// Colors code by language, a line at a time: keywords, strings, numbers, comments, and the keys and
/// tags of YAML, JSON, HTML, and CSS. Enough to read code in a note; not a parser.
enum SyntaxHighlighter {
    private struct Language {
        var keywords: Set<String> = []
        var caseInsensitive = false
        var lineComments: [String] = []
        var keys: NSRegularExpression?
        var tags = false
    }

    private static func regex(_ pattern: String) -> NSRegularExpression {
        try! NSRegularExpression(pattern: pattern)
    }

    private static let cLike = ["//"]
    private static let languages: [String: Language] = {
        func words(_ list: String) -> Set<String> { Set(list.split(separator: " ").map(String.init)) }
        let swift = Language(keywords: words("let var func if else guard return struct class enum protocol extension import for in while repeat switch case default break continue true false nil self Self init deinit throw throws rethrows try catch async await static private public internal fileprivate open some any where as is inout mutating final override lazy weak defer do"), lineComments: cLike)
        let script = Language(keywords: words("const let var function return if else for of in while do switch case default break continue new class extends import from export as async await try catch finally throw true false null undefined this typeof instanceof interface type enum implements readonly public private protected static yield delete void"), lineComments: cLike)
        let python = Language(keywords: words("def class return if elif else for while in import from as with try except finally raise True False None and or not is lambda yield pass break continue async await global nonlocal assert del self"), lineComments: ["#"])
        let go = Language(keywords: words("func package import var const type struct interface map chan go defer return if else for range switch case default break continue fallthrough select nil true false"), lineComments: cLike)
        let rust = Language(keywords: words("fn let mut pub struct enum impl trait use mod match if else for while loop return true false self Self as ref where async await crate super const static move dyn unsafe type in break continue"), lineComments: cLike)
        let jvm = Language(keywords: words("public private protected class interface extends implements static final abstract void int long double float boolean char byte short new return if else for while do switch case default break continue try catch finally throw throws import package true false null this super fun val var object when is in out data sealed override open companion suspend"), lineComments: cLike)
        let c = Language(keywords: words("int long short char float double void unsigned signed const static struct union enum typedef return if else for while do switch case default break continue sizeof include define class public private protected virtual template typename namespace using new delete true false nullptr auto"), lineComments: cLike)
        let ruby = Language(keywords: words("def end class module if elsif else unless do while until for in return require require_relative true false nil self yield begin rescue ensure then case when attr_accessor"), lineComments: ["#"])
        let shell = Language(keywords: words("if then else elif fi for do done while until case esac function return export local in echo cd exit source set unset readonly"), lineComments: ["#"])
        let sql = Language(keywords: words("select from where insert into update set delete create table alter drop join left right inner outer full on as and or not null is in order by group having limit offset values primary key foreign references distinct union all case when then else end count sum avg min max"), caseInsensitive: true, lineComments: ["--"])
        let yaml = Language(keywords: words("true false null yes no on off"), lineComments: ["#"], keys: regex(#"^\s*-?\s*([\w.-]+)\s*:"#))
        let json = Language(keywords: words("true false null"), keys: regex(#"("[^"\n]*")\s*:"#))
        let css = Language(lineComments: [], keys: regex(#"([\w-]+)\s*:"#))
        let html = Language(tags: true)
        return [
            "swift": swift, "js": script, "javascript": script, "ts": script, "typescript": script, "jsx": script, "tsx": script,
            "python": python, "py": python, "go": go, "golang": go, "rust": rust, "rs": rust,
            "java": jvm, "kotlin": jvm, "kt": jvm, "scala": jvm, "c": c, "cpp": c, "c++": c, "h": c, "objc": c, "cs": jvm, "csharp": jvm,
            "ruby": ruby, "rb": ruby, "sh": shell, "bash": shell, "zsh": shell, "shell": shell, "console": shell,
            "sql": sql, "yaml": yaml, "yml": yaml, "json": json, "css": css, "scss": css,
            "html": html, "xml": html, "svg": html, "vue": html,
        ]
    }()

    private static let string = regex(#""(?:[^"\\\n]|\\.)*"|'(?:[^'\\\n]|\\.)*'|`[^`\n]*`"#)
    private static let number = regex(#"\b\d+(?:\.\d+)?\b"#)
    private static let word = regex(#"\b[A-Za-z_][A-Za-z0-9_]*\b"#)
    private static let tag = regex(#"</?([\w:-]+)|/?>"#)
    private static let attribute = regex(#"\s([\w:-]+)="#)
    private static let htmlComment = regex(#"<!--.*?(-->|$)"#)

    static func colors(for line: String, language name: String) -> [(NSRange, NSColor)] {
        let language = languages[name] ?? Language(lineComments: ["//", "#"])
        let text = line as NSString
        let all = NSRange(location: 0, length: text.length)
        var colors: [(NSRange, NSColor)] = []

        for match in number.matches(in: line, range: all) { colors.append((match.range, .systemPurple)) }
        for match in word.matches(in: line, range: all) {
            let token = text.substring(with: match.range)
            if language.keywords.contains(language.caseInsensitive ? token.lowercased() : token) {
                colors.append((match.range, .systemPink))
            } else if token.first?.isUppercase == true, !language.caseInsensitive, !language.tags {
                colors.append((match.range, .systemTeal))
            }
        }
        if language.tags {
            for match in tag.matches(in: line, range: all) { colors.append((match.range, .systemBlue)) }
            for match in attribute.matches(in: line, range: all) { colors.append((match.range(at: 1), .systemOrange)) }
        }
        if let keys = language.keys {
            for match in keys.matches(in: line, range: all) { colors.append((match.range(at: 1), .systemTeal)) }
        }
        let strings = string.matches(in: line, range: all).map(\.range)
        for range in strings { colors.append((range, .systemRed)) }

        // Comments last: they win over anything inside them, but a marker inside a string isn't one.
        for marker in language.lineComments {
            var search = NSRange(location: 0, length: text.length)
            while case let found = text.range(of: marker, range: search), found.location != NSNotFound {
                if !strings.contains(where: { NSLocationInRange(found.location, $0) }) {
                    colors.append((NSRange(location: found.location, length: text.length - found.location), .secondaryLabelColor))
                    break
                }
                search = NSRange(location: NSMaxRange(found), length: text.length - NSMaxRange(found))
            }
        }
        if language.tags {
            for match in htmlComment.matches(in: line, range: all) { colors.append((match.range, .secondaryLabelColor)) }
        }
        return colors
    }
}
