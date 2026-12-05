import AppKit
import SwiftUI

/// AppKit hit target for a list column divider. SwiftUI `DragGesture` inside a `ScrollView` loses
/// the drag to scrolling; this view tracks `mouseDragged` directly so resize stays reliable.
struct ListColumnDividerHandle: NSViewRepresentable {
    static let hitWidth: CGFloat = 12

    @Binding var width: Double
    var range: ClosedRange<Double>
    var isResizable: Bool = true
    /// Resting opacity of the 1pt rule (hover/drag raise it).
    var lineOpacity: CGFloat = 0.4

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> HandleView {
        let view = HandleView()
        view.wantsLayer = true
        context.coordinator.bind(view)
        return view
    }

    func updateNSView(_ view: HandleView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.bind(view)
        view.needsDisplay = true
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: HandleView, context: Context) -> CGSize? {
        CGSize(width: Self.hitWidth, height: max(22, proposal.height ?? 28))
    }

    final class Coordinator {
        var parent: ListColumnDividerHandle

        init(_ parent: ListColumnDividerHandle) { self.parent = parent }

        func bind(_ view: HandleView) {
            view.range = parent.range
            view.isResizable = parent.isResizable
            view.lineOpacity = parent.lineOpacity
            view.currentWidth = parent.width
            view.onWidthChange = { [weak self] value in
                self?.parent.width = value
            }
        }
    }

    final class HandleView: NSView {
        var range: ClosedRange<Double> = 0...1
        var isResizable = true
        var lineOpacity: CGFloat = 0.28
        var currentWidth: Double = 0
        var onWidthChange: ((Double) -> Void)?

        private var dragStartWidth: Double?
        private var dragStartX: CGFloat?
        private var isHovered = false

        override var isFlipped: Bool { true }

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override func updateTrackingAreas() {
            trackingAreas.forEach(removeTrackingArea)
            addTrackingArea(NSTrackingArea(
                rect: bounds,
                options: [.activeInKeyWindow, .mouseEnteredAndExited, .inVisibleRect, .cursorUpdate],
                owner: self,
                userInfo: nil
            ))
        }

        override func resetCursorRects() {
            if isResizable {
                addCursorRect(bounds, cursor: .resizeLeftRight)
            }
        }

        override func cursorUpdate(with event: NSEvent) {
            if isResizable {
                NSCursor.resizeLeftRight.set()
            } else {
                super.cursorUpdate(with: event)
            }
        }

        override func mouseEntered(with event: NSEvent) {
            isHovered = true
            needsDisplay = true
        }

        override func mouseExited(with event: NSEvent) {
            isHovered = false
            needsDisplay = true
        }

        override func mouseDown(with event: NSEvent) {
            guard isResizable else { return }
            dragStartWidth = currentWidth
            dragStartX = convert(event.locationInWindow, from: nil).x
            window?.disableCursorRects()
            NSCursor.resizeLeftRight.set()
            needsDisplay = true
        }

        override func mouseDragged(with event: NSEvent) {
            guard isResizable,
                  let startWidth = dragStartWidth,
                  let startX = dragStartX
            else { return }
            let x = convert(event.locationInWindow, from: nil).x
            let next = (startWidth + Double(x - startX)).clamped(to: range)
            currentWidth = next
            onWidthChange?(next)
            needsDisplay = true
        }

        override func mouseUp(with event: NSEvent) {
            dragStartWidth = nil
            dragStartX = nil
            window?.enableCursorRects()
            needsDisplay = true
        }

        override func draw(_ dirtyRect: NSRect) {
            let dragging = dragStartWidth != nil
            let active = isResizable && (isHovered || dragging)
            let opacity: CGFloat
            if dragging {
                opacity = 0.95
            } else if active {
                opacity = 0.62
            } else {
                opacity = lineOpacity
            }
            let color: NSColor = dragging
                ? NSColor.controlAccentColor.withAlphaComponent(opacity)
                : NSColor.secondaryLabelColor.withAlphaComponent(opacity)
            // Full-height hairline; slightly thicker while dragging so the grab is obvious.
            let lineWidth: CGFloat = dragging ? 2 : 1
            let line = NSRect(
                x: (bounds.width - lineWidth) / 2,
                y: bounds.minY,
                width: lineWidth,
                height: max(bounds.height, 1)
            )
            color.setFill()
            line.fill()
        }

        override var intrinsicContentSize: NSSize {
            NSSize(width: ListColumnDividerHandle.hitWidth, height: 28)
        }
    }
}
