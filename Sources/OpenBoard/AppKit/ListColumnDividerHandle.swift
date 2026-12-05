import AppKit
import SwiftUI

/// AppKit hit target for a list column divider. SwiftUI `DragGesture` inside a `ScrollView` loses
/// the drag to scrolling; this view tracks `mouseDragged` directly so resize stays reliable.
///
/// Live width updates use **window** X (not view-local). Converting into the handle's bounds while
/// the handle itself slides with the column creates a feedback loop and reads as jitter. UserDefaults
/// persistence is deferred to mouse-up via `onCommit` so mid-drag layout isn't fighting disk I/O.
struct ListColumnDividerHandle: NSViewRepresentable {
    static let hitWidth: CGFloat = 12

    @Binding var width: Double
    var range: ClosedRange<Double>
    var isResizable: Bool = true
    /// Resting opacity of the 1pt rule (hover/drag raise it).
    var lineOpacity: CGFloat = 0.4
    /// Called once when the drag ends (persist widths here). Live `width` still updates during drag.
    var onCommit: (() -> Void)? = nil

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
            // While dragging, the handle owns width; overwriting from SwiftUI mid-drag reintroduces jitter.
            if !view.isDragging {
                view.currentWidth = parent.width
            }
            view.onWidthChange = { [weak self] value in
                guard let self else { return }
                // Skip no-ops so SwiftUI doesn't rebuild the list on every identical event.
                if abs(self.parent.width - value) < 0.5 { return }
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    self.parent.width = value
                }
            }
            view.onDragEnded = { [weak self] in
                self?.parent.onCommit?()
            }
        }
    }

    final class HandleView: NSView {
        var range: ClosedRange<Double> = 0...1
        var isResizable = true
        var lineOpacity: CGFloat = 0.28
        var currentWidth: Double = 0
        var onWidthChange: ((Double) -> Void)?
        var onDragEnded: (() -> Void)?

        private var dragStartWidth: Double?
        /// Window-space X at mouseDown — stable while the handle slides with the column.
        private var dragStartWindowX: CGFloat?
        private var isHovered = false
        /// Coalesce SwiftUI publishes to roughly one per display refresh.
        private var pendingPublish: Double?
        private var publishScheduled = false

        var isDragging: Bool { dragStartWidth != nil }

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
            dragStartWindowX = event.locationInWindow.x
            window?.disableCursorRects()
            NSCursor.resizeLeftRight.set()
            needsDisplay = true
        }

        override func mouseDragged(with event: NSEvent) {
            guard isResizable,
                  let startWidth = dragStartWidth,
                  let startWindowX = dragStartWindowX
            else { return }
            // Window X is independent of the handle moving as the column grows/shrinks.
            let delta = Double(event.locationInWindow.x - startWindowX)
            let next = (startWidth + delta).clamped(to: range).rounded()
            guard abs(next - currentWidth) >= 0.5 else { return }
            currentWidth = next
            schedulePublish(next)
            needsDisplay = true
        }

        override func mouseUp(with event: NSEvent) {
            let wasDragging = dragStartWidth != nil
            // Flush any coalesced width before commit so persistence matches the visible size.
            if let pending = pendingPublish {
                pendingPublish = nil
                publishScheduled = false
                onWidthChange?(pending)
            }
            dragStartWidth = nil
            dragStartWindowX = nil
            window?.enableCursorRects()
            needsDisplay = true
            if wasDragging {
                onDragEnded?()
            }
        }

        private func schedulePublish(_ value: Double) {
            pendingPublish = value
            guard !publishScheduled else { return }
            publishScheduled = true
            // Next run-loop turn ≈ one frame; collapses bursts of mouseDragged into one SwiftUI update.
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.publishScheduled = false
                guard let pending = self.pendingPublish else { return }
                self.pendingPublish = nil
                self.onWidthChange?(pending)
            }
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
