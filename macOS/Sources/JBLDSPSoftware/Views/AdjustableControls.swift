import AppKit
import SwiftUI

enum ArrowDirection {
    case up
    case down
    case left
    case right
}

// MARK: - Window-scoped Arrow Key Monitor

struct WindowArrowKeyMonitor: NSViewRepresentable {
    let onArrowKey: (ArrowDirection, Bool) -> Bool

    func makeCoordinator() -> Coordinator {
        Coordinator(onArrowKey: onArrowKey)
    }

    func makeNSView(context: Context) -> NSView {
        let view = NSView(frame: .zero)
        context.coordinator.attach(to: view)
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.onArrowKey = onArrowKey
        context.coordinator.attach(to: nsView)
    }

    static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
        coordinator.detach()
    }

    final class Coordinator {
        var onArrowKey: (ArrowDirection, Bool) -> Bool
        private weak var hostView: NSView?
        private var monitor: Any?

        init(onArrowKey: @escaping (ArrowDirection, Bool) -> Bool) {
            self.onArrowKey = onArrowKey
        }

        func attach(to view: NSView) {
            hostView = view
            guard monitor == nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                guard let self else { return event }
                return self.handle(event: event)
            }
        }

        func detach() {
            if let monitor {
                NSEvent.removeMonitor(monitor)
                self.monitor = nil
            }
            hostView = nil
        }

        deinit {
            detach()
        }

        private func handle(event: NSEvent) -> NSEvent? {
            guard let window = hostView?.window,
                  event.window === window,
                  window.isKeyWindow,
                  window.attachedSheet == nil,
                  NSApp.modalWindow == nil else {
                return event
            }

            // Let active text editors (including DirectNumericField's own Up/Down stepping) handle keys natively.
            if let responder = window.firstResponder,
               responder is NSTextView || responder is NSTextField {
                return event
            }

            // Do not intercept system shortcuts with Cmd/Ctrl/Option modifiers.
            let disallowed = event.modifierFlags.intersection([.command, .control, .option])
            if !disallowed.isEmpty {
                return event
            }

            let direction: ArrowDirection
            switch event.keyCode {
            case 126: direction = .up
            case 125: direction = .down
            case 123: direction = .left
            case 124: direction = .right
            default:
                return event
            }

            let shiftHeld = event.modifierFlags.contains(.shift)
            if onArrowKey(direction, shiftHeld) {
                return nil
            }
            return event
        }
    }
}

extension View {
    func onWindowArrowKeys(_ handler: @escaping (ArrowDirection, Bool) -> Bool) -> some View {
        background(
            WindowArrowKeyMonitor(onArrowKey: handler)
                .frame(width: 0, height: 0)
        )
    }
}

// MARK: - Adjustable Horizontal Bar (Keyboard + Drag + Focus Highlight)

struct AdjustableHorizontalBar: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let tint: Color
    let isActive: Bool
    var trackHeight: CGFloat = 4
    var thumbDiameter: CGFloat = 11
    let onActivate: () -> Void

    @State private var isDragging = false
    @State private var hasStartedGesture = false
    @State private var grabbedThumb = false
    @State private var thumbGrabOffset: CGFloat = 0
    @State private var didDragThumb = false

    private func normalized(_ v: Double) -> Double {
        let span = range.upperBound - range.lowerBound
        guard span > 0 else { return 0 }
        return min(max(0.0, (v - range.lowerBound) / span), 1.0)
    }

    private func quantized(_ raw: Double) -> Double {
        let clamped = min(max(range.lowerBound, raw), range.upperBound)
        let stepped = step > 0 ? (clamped / step).rounded() * step : clamped
        let reClamped = min(max(range.lowerBound, stepped), range.upperBound)
        return abs(reClamped) < 1e-9 ? 0.0 : reClamped
    }

    var body: some View {
        GeometryReader { geo in
            let padX = thumbDiameter / 2 + 2
            let usableW = max(12, geo.size.width - padX * 2)
            let frac = normalized(value)
            let thumbX = padX + CGFloat(frac) * usableW
            let cy = geo.size.height / 2
            let activeThumbD = (isDragging ? thumbDiameter + 2 : thumbDiameter)

            ZStack {
                // Subtle focus capsule behind track when active
                if isActive {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(tint.opacity(0.12))
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(tint.opacity(0.55), lineWidth: 1)
                        )
                }

                // Background track
                Capsule()
                    .fill(Color.white.opacity(0.16))
                    .frame(width: usableW, height: trackHeight)
                    .position(x: padX + usableW / 2, y: cy)

                // Filled active portion from left to thumb
                let fillW = max(trackHeight, thumbX - padX)
                if frac > 0.0001 {
                    Capsule()
                        .fill(tint.opacity(isActive ? 0.98 : 0.85))
                        .frame(width: fillW, height: trackHeight)
                        .position(x: padX + fillW / 2, y: cy)
                }

                // Thumb
                Circle()
                    .fill(isDragging ? Color.white : Color(white: isActive ? 0.94 : 0.80))
                    .overlay(
                        Circle()
                            .stroke(isActive ? tint : Color.black.opacity(0.55), lineWidth: isActive ? 1.8 : 1)
                    )
                    .shadow(color: isActive ? tint.opacity(0.6) : .clear, radius: isActive ? 3 : 0)
                    .frame(width: activeThumbD, height: activeThumbD)
                    .position(x: thumbX, y: cy)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        if !hasStartedGesture {
                            hasStartedGesture = true
                            isDragging = true
                            didDragThumb = false
                            onActivate()
                            if abs(drag.startLocation.x - thumbX) <= max(9, thumbDiameter * 0.8) {
                                grabbedThumb = true
                                thumbGrabOffset = drag.startLocation.x - thumbX
                                return
                            } else {
                                grabbedThumb = false
                                thumbGrabOffset = 0
                            }
                        }

                        if grabbedThumb {
                            if !didDragThumb && abs(drag.translation.width) < 2 {
                                return
                            }
                            didDragThumb = true
                        }

                        let targetX = grabbedThumb ? (drag.location.x - thumbGrabOffset) : drag.location.x
                        let clampedX = min(max(targetX, padX), padX + usableW)
                        let newFrac = Double((clampedX - padX) / usableW)
                        let raw = range.lowerBound + newFrac * (range.upperBound - range.lowerBound)
                        let next = quantized(raw)
                        if abs(next - value) > 1e-9 {
                            value = next
                        }
                    }
                    .onEnded { _ in
                        isDragging = false
                        hasStartedGesture = false
                        grabbedThumb = false
                        didDragThumb = false
                    }
            )
        }
        .frame(height: max(18, thumbDiameter + 7))
    }
}

// MARK: - Adjustable Vertical EQ Bar (Keyboard + Drag + Double-Click Reset)

struct AdjustableVerticalBar: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let tint: Color
    let isActive: Bool
    let onActivate: () -> Void
    let onReset: () -> Void

    @State private var isDragging = false
    @State private var hasStartedGesture = false
    @State private var grabbedThumb = false
    @State private var thumbGrabOffset: CGFloat = 0
    @State private var didDragThumb = false

    private func normalized(_ v: Double) -> Double {
        let span = range.upperBound - range.lowerBound
        guard span > 0 else { return 0.5 }
        return min(max(0.0, (v - range.lowerBound) / span), 1.0)
    }

    private func quantized(_ raw: Double) -> Double {
        let clamped = min(max(range.lowerBound, raw), range.upperBound)
        let stepped = step > 0 ? (clamped / step).rounded() * step : clamped
        let reClamped = min(max(range.lowerBound, stepped), range.upperBound)
        return abs(reClamped) < 1e-9 ? 0.0 : reClamped
    }

    var body: some View {
        GeometryReader { geo in
            let trackW: CGFloat = 4
            let thumbD: CGFloat = isDragging ? 11 : (isActive ? 10 : 9)
            let padY: CGFloat = 6
            let usableH = max(10, geo.size.height - padY * 2)
            let zeroFrac = normalized(0.0)
            let valFrac = normalized(value)
            let zeroY = padY + (1.0 - zeroFrac) * usableH
            let thumbY = padY + (1.0 - valFrac) * usableH
            let cx = geo.size.width / 2
            let isNonZero = abs(value) >= 0.05

            ZStack {
                if isActive {
                    RoundedRectangle(cornerRadius: 5)
                        .fill(tint.opacity(0.10))
                        .overlay(
                            RoundedRectangle(cornerRadius: 5)
                                .stroke(tint.opacity(0.55), lineWidth: 1)
                        )
                }

                // Background track
                Capsule()
                    .fill(Color.white.opacity(0.14))
                    .frame(width: trackW, height: usableH)
                    .position(x: cx, y: padY + usableH / 2)

                // 0 dB center tick
                Rectangle()
                    .fill(Color.white.opacity(0.35))
                    .frame(width: 10, height: 1)
                    .position(x: cx, y: zeroY)

                // Active fill segment between 0 dB and current value
                if isNonZero {
                    let topY = min(zeroY, thumbY)
                    let segH = max(2, abs(thumbY - zeroY))
                    Capsule()
                        .fill(tint.opacity(0.88))
                        .frame(width: trackW, height: segH)
                        .position(x: cx, y: topY + segH / 2)
                }

                // Thumb
                Circle()
                    .fill(isDragging ? Color.white : (isNonZero || isActive ? tint : Color(white: 0.72)))
                    .overlay(
                        Circle().stroke(isActive ? Color.white : Color.black.opacity(0.6), lineWidth: isActive ? 1.4 : 1)
                    )
                    .shadow(color: isActive ? tint.opacity(0.65) : .clear, radius: isActive ? 3 : 0)
                    .frame(width: thumbD, height: thumbD)
                    .position(x: cx, y: thumbY)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        if !hasStartedGesture {
                            hasStartedGesture = true
                            isDragging = true
                            didDragThumb = false
                            onActivate()
                            if abs(drag.startLocation.y - thumbY) <= 8 {
                                grabbedThumb = true
                                thumbGrabOffset = drag.startLocation.y - thumbY
                                return
                            } else {
                                grabbedThumb = false
                                thumbGrabOffset = 0
                            }
                        }

                        if grabbedThumb {
                            if !didDragThumb && abs(drag.translation.height) < 2 {
                                return
                            }
                            didDragThumb = true
                        }

                        let targetY = grabbedThumb ? (drag.location.y - thumbGrabOffset) : drag.location.y
                        let clampedY = min(max(targetY, padY), padY + usableH)
                        let frac = 1.0 - Double((clampedY - padY) / usableH)
                        let raw = range.lowerBound + frac * (range.upperBound - range.lowerBound)
                        let next = quantized(raw)
                        if abs(next - value) > 1e-9 {
                            value = next
                        }
                    }
                    .onEnded { _ in
                        isDragging = false
                        hasStartedGesture = false
                        grabbedThumb = false
                        didDragThumb = false
                    }
            )
            .simultaneousGesture(
                TapGesture(count: 2)
                    .onEnded {
                        onActivate()
                        onReset()
                    }
            )
        }
    }
}

// MARK: - Direct Editable Numeric Field (Click to Type + Up/Down Keys)

struct DirectNumericField: NSViewRepresentable {
    let value: Double
    let range: ClosedRange<Double>
    let step: Double
    let coarseStep: Double
    let decimals: Int
    var prefix: String = ""
    var suffix: String = ""
    var fontSize: CGFloat = 10
    var fontWeight: NSFont.Weight = .regular
    var textColor: Color = .white
    var accentColor: Color = Color(red: 1.0, green: 0.349, blue: 0.004)
    var alignment: NSTextAlignment = .center
    var isHighlighted: Bool = false
    let commitKey: AnyHashable
    var onBeginEdit: (() -> Void)? = nil
    let onCommit: (Double) -> Void

    static func quantize(_ value: Double, range: ClosedRange<Double>, step: Double) -> Double {
        let clamped = min(max(range.lowerBound, value), range.upperBound)
        let stepped = step > 0 ? (clamped / step).rounded() * step : clamped
        let reClamped = min(max(range.lowerBound, stepped), range.upperBound)
        return abs(reClamped) < 1e-9 ? 0.0 : reClamped
    }

    static func parse(_ rawText: String, range: ClosedRange<Double>) -> Double? {
        var cleaned = rawText
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "−", with: "-")
            .replacingOccurrences(of: ",", with: ".")

        if cleaned.hasPrefix("Q") || cleaned.hasPrefix("q") {
            cleaned.removeFirst()
            cleaned = cleaned.trimmingCharacters(in: .whitespaces)
        }

        // Strip common trailing unit suffixes (case-insensitive)
        let suffixes = ["db", "ms", "cm", "inch", "in", "hz", "%"]
        let lower = cleaned.lowercased()
        for unit in suffixes where lower.hasSuffix(unit) {
            cleaned = String(cleaned.dropLast(unit.count)).trimmingCharacters(in: .whitespaces)
            break
        }

        // Support shorthand "k" suffix for kHz frequency fields (e.g. "1.2k" -> 1200)
        var multiplier = 1.0
        if range.upperBound >= 1000, cleaned.lowercased().hasSuffix("k") {
            multiplier = 1000.0
            cleaned = String(cleaned.dropLast()).trimmingCharacters(in: .whitespaces)
        }

        guard let parsed = Double(cleaned), parsed.isFinite else { return nil }
        return parsed * multiplier
    }

    func formatNumber(_ v: Double) -> String {
        let clean = abs(v) < 1e-6 ? 0.0 : v
        if decimals <= 0 {
            return String(format: "%.0f", clean.rounded())
        }
        return String(format: "%.\(decimals)f", clean)
    }

    func displayString(for v: Double) -> String {
        "\(prefix)\(formatNumber(v))\(suffix)"
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeNSView(context: Context) -> NumericInputTextField {
        let field = NumericInputTextField(frame: .zero)
        field.cell = VerticallyCenteredTextFieldCell(textCell: "")
        field.isBordered = false
        field.isBezeled = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.isEditable = true
        field.isSelectable = true
        field.usesSingleLineMode = true
        field.cell?.isScrollable = true
        field.cell?.wraps = false
        field.lineBreakMode = .byClipping
        field.delegate = context.coordinator
        field.coordinator = context.coordinator

        applyAppearance(to: field, coordinator: context.coordinator, updateText: true)
        return field
    }

    func updateNSView(_ nsView: NumericInputTextField, context: Context) {
        let coordinator = context.coordinator
        let keyChanged = (coordinator.activeCommitKey != commitKey)

        if coordinator.isEditing && keyChanged {
            // Target (e.g. selected channel or delay unit) changed while editing:
            // end editing without writing stale text to the new target.
            coordinator.skipNextEndCommit = true
            nsView.window?.makeFirstResponder(nil)
            coordinator.isEditing = false
            coordinator.skipNextEndCommit = false
        }

        coordinator.parent = self
        if !coordinator.isEditing {
            coordinator.activeCommitKey = commitKey
            coordinator.activeValue = value
        }

        applyAppearance(to: nsView, coordinator: coordinator, updateText: !coordinator.isEditing)
    }

    private func applyAppearance(to field: NumericInputTextField, coordinator: Coordinator, updateText: Bool) {
        field.font = NSFont.monospacedSystemFont(ofSize: fontSize, weight: fontWeight)
        field.alignment = alignment
        field.textColor = NSColor(textColor)
        field.accentNSColor = NSColor(accentColor)
        field.isExternallyHighlighted = isHighlighted
        field.rawEditableTextProvider = { [weak coordinator] in
            guard let coordinator else { return formatNumber(value) }
            return coordinator.parent.formatNumber(coordinator.activeValue)
        }
        if updateText {
            let expected = displayString(for: value)
            if field.stringValue != expected {
                field.stringValue = expected
            }
        }
        field.refreshChrome()
    }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: DirectNumericField
        var isEditing = false
        var skipNextEndCommit = false

        // Snapshot taken when editing begins so live re-renders or channel switches cannot mis-route commits
        var activeCommitKey: AnyHashable
        var activeValue: Double
        private var editingRange: ClosedRange<Double>
        private var editingStep: Double
        private var editingCoarseStep: Double
        private var editingCommit: (Double) -> Void

        init(parent: DirectNumericField) {
            self.parent = parent
            self.activeCommitKey = parent.commitKey
            self.activeValue = parent.value
            self.editingRange = parent.range
            self.editingStep = parent.step
            self.editingCoarseStep = parent.coarseStep
            self.editingCommit = parent.onCommit
        }

        func beginEditingSession(on field: NumericInputTextField) {
            isEditing = true
            skipNextEndCommit = false
            activeCommitKey = parent.commitKey
            activeValue = parent.value
            editingRange = parent.range
            editingStep = parent.step
            editingCoarseStep = parent.coarseStep
            editingCommit = parent.onCommit
            field.isFieldEditing = true
            field.refreshChrome()
            parent.onBeginEdit?()
        }

        func controlTextDidBeginEditing(_ obj: Notification) {
            guard let field = obj.object as? NumericInputTextField else { return }
            if !isEditing {
                beginEditingSession(on: field)
            }
        }

        func controlTextDidEndEditing(_ obj: Notification) {
            guard let field = obj.object as? NumericInputTextField else { return }
            let shouldCommit = !skipNextEndCommit
            skipNextEndCommit = false

            if shouldCommit {
                commitText(field.stringValue)
            }

            isEditing = false
            field.isFieldEditing = false
            field.stringValue = parent.displayString(for: activeValue)
            field.refreshChrome()
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
            guard let field = control as? NumericInputTextField else { return false }

            if commandSelector == #selector(NSResponder.moveUp(_:)) {
                let shift = NSApp.currentEvent?.modifierFlags.contains(.shift) ?? false
                stepValue(by: shift ? editingCoarseStep : editingStep, textView: textView)
                return true
            }

            if commandSelector == #selector(NSResponder.moveDown(_:)) {
                let shift = NSApp.currentEvent?.modifierFlags.contains(.shift) ?? false
                stepValue(by: -(shift ? editingCoarseStep : editingStep), textView: textView)
                return true
            }

            if commandSelector == #selector(NSResponder.insertNewline(_:)) {
                commitText(textView.string)
                skipNextEndCommit = true
                field.stringValue = parent.displayString(for: activeValue)
                field.window?.makeFirstResponder(nil)
                return true
            }

            if commandSelector == #selector(NSResponder.cancelOperation(_:)) {
                skipNextEndCommit = true
                textView.string = parent.formatNumber(activeValue)
                field.stringValue = parent.displayString(for: activeValue)
                field.window?.makeFirstResponder(nil)
                return true
            }

            if commandSelector == #selector(NSResponder.insertTab(_:)) ||
               commandSelector == #selector(NSResponder.insertBacktab(_:)) {
                commitText(textView.string)
                skipNextEndCommit = true
                return false
            }

            return false
        }

        private func stepValue(by delta: Double, textView: NSTextView) {
            let base = DirectNumericField.parse(textView.string, range: editingRange) ?? activeValue
            let next = DirectNumericField.quantize(base + delta, range: editingRange, step: editingStep)
            if abs(next - activeValue) > 1e-9 {
                activeValue = next
                editingCommit(next)
            }
            textView.string = parent.formatNumber(activeValue)
            textView.selectAll(nil)
        }

        private func commitText(_ rawText: String) {
            guard let parsed = DirectNumericField.parse(rawText, range: editingRange) else {
                return
            }
            let quantized = DirectNumericField.quantize(parsed, range: editingRange, step: editingStep)
            if abs(quantized - activeValue) > 1e-9 {
                activeValue = quantized
                editingCommit(quantized)
            }
        }
    }
}

final class NumericInputTextField: NSTextField {
    weak var coordinator: DirectNumericField.Coordinator?
    var accentNSColor: NSColor = .systemOrange
    var isExternallyHighlighted: Bool = false
    var isFieldEditing: Bool = false
    var isHovered: Bool = false
    var rawEditableTextProvider: (() -> String)?

    private var hoverTrackingArea: NSTrackingArea?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.cornerRadius = 4
        layer?.masksToBounds = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverTrackingArea {
            removeTrackingArea(hoverTrackingArea)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        hoverTrackingArea = area
    }

    override func resetCursorRects() {
        discardCursorRects()
        addCursorRect(bounds, cursor: .iBeam)
    }

    override func mouseEntered(with event: NSEvent) {
        super.mouseEntered(with: event)
        isHovered = true
        refreshChrome()
    }

    override func mouseExited(with event: NSEvent) {
        super.mouseExited(with: event)
        isHovered = false
        refreshChrome()
    }

    override func becomeFirstResponder() -> Bool {
        if let raw = rawEditableTextProvider?() {
            stringValue = raw
        }
        let ok = super.becomeFirstResponder()
        if ok {
            coordinator?.beginEditingSession(on: self)
            DispatchQueue.main.async { [weak self] in
                guard let self, let editor = self.currentEditor() else { return }
                if editor.selectedRange.length == 0 {
                    editor.selectAll(nil)
                }
            }
        }
        return ok
    }

    override func mouseDown(with event: NSEvent) {
        let wasEditing = (currentEditor() != nil)
        if !wasEditing, let raw = rawEditableTextProvider?() {
            stringValue = raw
        }
        super.mouseDown(with: event)
        if !wasEditing {
            if let editor = currentEditor() {
                if coordinator?.isEditing != true {
                    coordinator?.beginEditingSession(on: self)
                }
                if editor.selectedRange.length == 0 {
                    editor.selectAll(nil)
                }
            } else if let coordinator {
                stringValue = coordinator.parent.displayString(for: coordinator.activeValue)
                refreshChrome()
            }
        }
    }

    func refreshChrome() {
        guard let layer else { return }
        if isFieldEditing {
            layer.backgroundColor = NSColor.black.withAlphaComponent(0.65).cgColor
            layer.borderColor = accentNSColor.withAlphaComponent(0.95).cgColor
            layer.borderWidth = 1.2
        } else if isHovered {
            layer.backgroundColor = NSColor.white.withAlphaComponent(0.11).cgColor
            layer.borderColor = NSColor.white.withAlphaComponent(0.28).cgColor
            layer.borderWidth = 0.8
        } else if isExternallyHighlighted {
            layer.backgroundColor = accentNSColor.withAlphaComponent(0.12).cgColor
            layer.borderColor = accentNSColor.withAlphaComponent(0.35).cgColor
            layer.borderWidth = 0.7
        } else {
            layer.backgroundColor = NSColor.white.withAlphaComponent(0.055).cgColor
            layer.borderColor = NSColor.white.withAlphaComponent(0.11).cgColor
            layer.borderWidth = 0.6
        }
    }
}

final class VerticallyCenteredTextFieldCell: NSTextFieldCell {
    private func centeredRect(for bounds: NSRect) -> NSRect {
        let titleSize = cellSize(forBounds: bounds)
        let dy = max(0, floor((bounds.height - titleSize.height) / 2.0))
        return NSRect(x: bounds.origin.x + 1, y: bounds.origin.y + dy, width: max(1, bounds.width - 2), height: min(bounds.height, titleSize.height))
    }

    override func drawingRect(forBounds rect: NSRect) -> NSRect {
        centeredRect(for: super.drawingRect(forBounds: rect))
    }

    override func edit(withFrame rect: NSRect, in controlView: NSView, editor textObj: NSText, delegate: Any?, event: NSEvent?) {
        super.edit(withFrame: centeredRect(for: rect), in: controlView, editor: textObj, delegate: delegate, event: event)
    }

    override func select(withFrame rect: NSRect, in controlView: NSView, editor textObj: NSText, delegate: Any?, start selStart: Int, length selLength: Int) {
        super.select(withFrame: centeredRect(for: rect), in: controlView, editor: textObj, delegate: delegate, start: selStart, length: selLength)
    }
}
