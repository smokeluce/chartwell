import Cocoa

// MARK: - Drawn glyphs

enum GlyphKind { case eye, calendar, building, pin, person, note, wand }

enum Glyph {
    static func image(_ kind: GlyphKind, size: CGFloat, color: NSColor) -> NSImage {
        return NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
            let s = rect.width / 24.0
            var tf = AffineTransform()
            tf.scale(s)
            color.set()
            for (path, fill) in Glyph.paths(kind) {
                path.transform(using: tf)
                if fill {
                    path.fill()
                } else {
                    path.lineWidth = 1.7 * s
                    path.lineCapStyle = .round
                    path.lineJoinStyle = .round
                    path.stroke()
                }
            }
            return true
        }
    }

    private static func line(_ x0: CGFloat, _ y0: CGFloat, _ x1: CGFloat, _ y1: CGFloat) -> NSBezierPath {
        let p = NSBezierPath()
        p.move(to: NSPoint(x: x0, y: y0))
        p.line(to: NSPoint(x: x1, y: y1))
        return p
    }

    private static func paths(_ kind: GlyphKind) -> [(NSBezierPath, Bool)] {
        switch kind {
        case .eye:
            let outline = NSBezierPath()
            outline.move(to: NSPoint(x: 2, y: 12))
            outline.curve(to: NSPoint(x: 22, y: 12), controlPoint1: NSPoint(x: 7, y: 19.5), controlPoint2: NSPoint(x: 17, y: 19.5))
            outline.curve(to: NSPoint(x: 2, y: 12), controlPoint1: NSPoint(x: 17, y: 4.5), controlPoint2: NSPoint(x: 7, y: 4.5))
            outline.close()
            let pupil = NSBezierPath(ovalIn: NSRect(x: 8.8, y: 8.8, width: 6.4, height: 6.4))
            return [(outline, false), (pupil, true)]

        case .calendar:
            let body = NSBezierPath(roundedRect: NSRect(x: 3.5, y: 3.5, width: 17, height: 16), xRadius: 2.5, yRadius: 2.5)
            var result: [(NSBezierPath, Bool)] = [(body, false)]
            result.append((line(3.5, 14.5, 20.5, 14.5), false))
            result.append((line(8, 17.5, 8, 21.5), false))
            result.append((line(16, 17.5, 16, 21.5), false))
            for x in [7.0, 11.0, 14.5] as [CGFloat] {
                result.append((NSBezierPath(rect: NSRect(x: x, y: 7.5, width: 2.4, height: 2.4)), true))
            }
            return result

        case .building:
            let body = NSBezierPath(rect: NSRect(x: 5, y: 3, width: 14, height: 18))
            var result: [(NSBezierPath, Bool)] = [(body, false)]
            result.append((NSBezierPath(rect: NSRect(x: 10.5, y: 3, width: 3, height: 5)), true))
            let spots: [(CGFloat, CGFloat)] = [(8, 15.5), (13, 15.5), (8, 11.5), (13, 11.5)]
            for (x, y) in spots {
                result.append((NSBezierPath(rect: NSRect(x: x, y: y, width: 3, height: 2.4)), true))
            }
            return result

        case .pin:
            let outline = NSBezierPath()
            outline.move(to: NSPoint(x: 5.5, y: 14.5))
            outline.appendArc(withCenter: NSPoint(x: 12, y: 14.5), radius: 6.5, startAngle: 180, endAngle: 0, clockwise: true)
            outline.curve(to: NSPoint(x: 12, y: 2), controlPoint1: NSPoint(x: 18.5, y: 9), controlPoint2: NSPoint(x: 13.5, y: 5))
            outline.curve(to: NSPoint(x: 5.5, y: 14.5), controlPoint1: NSPoint(x: 10.5, y: 5), controlPoint2: NSPoint(x: 5.5, y: 9))
            outline.close()
            let dot = NSBezierPath(ovalIn: NSRect(x: 9.7, y: 12.2, width: 4.6, height: 4.6))
            return [(outline, false), (dot, true)]

        case .person:
            let head = NSBezierPath(ovalIn: NSRect(x: 8, y: 12, width: 8, height: 8))
            let shoulders = NSBezierPath()
            shoulders.move(to: NSPoint(x: 4.5, y: 3.5))
            shoulders.curve(to: NSPoint(x: 19.5, y: 3.5), controlPoint1: NSPoint(x: 4.5, y: 12), controlPoint2: NSPoint(x: 19.5, y: 12))
            shoulders.close()
            return [(head, false), (shoulders, false)]

        case .wand:
            var result: [(NSBezierPath, Bool)] = []
            result.append((line(3.5, 3.5, 14, 14), false))
            result.append((line(18, 13.5, 18, 22), false))
            result.append((line(13.8, 17.75, 22.2, 17.75), false))
            result.append((NSBezierPath(ovalIn: NSRect(x: 5.5, y: 17.5, width: 2.2, height: 2.2)), true))
            result.append((NSBezierPath(ovalIn: NSRect(x: 19.3, y: 7.5, width: 2.2, height: 2.2)), true))
            return result

        case .note:
            let page = NSBezierPath(roundedRect: NSRect(x: 4.5, y: 3, width: 15, height: 18), xRadius: 2, yRadius: 2)
            return [(page, false), (line(8, 15, 16, 15), false), (line(8, 11.5, 16, 11.5), false), (line(8, 8, 13, 8), false)]
        }
    }
}

// MARK: - Table helpers

final class EyeButton: NSButton {
    var normalImage: NSImage?
    var hoverImage: NSImage?
    var onEnter: (() -> Void)?
    var onExit: (() -> Void)?
    private var area: NSTrackingArea?

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let a = area { removeTrackingArea(a) }
        let a = NSTrackingArea(rect: bounds,
                               options: [.mouseEnteredAndExited, .activeInActiveApp, .inVisibleRect],
                               owner: self, userInfo: nil)
        addTrackingArea(a)
        area = a
    }

    override func mouseEntered(with event: NSEvent) { onEnter?() }
    override func mouseExited(with event: NSEvent) { onExit?() }
}

final class SpaceTableView: NSTableView {
    var onSpace: (() -> Void)?

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 49 && selectedRow >= 0 {
            onSpace?()
        } else {
            super.keyDown(with: event)
        }
    }
}

// MARK: - The card

final class BubblePanel: NSPanel {
    override var canBecomeKey: Bool { return true }
    override var canBecomeMain: Bool { return false }
}

final class BubbleView: NSView {
    static let width: CGFloat = 340
    private static let textWidth: CGFloat = 280

    var onEnter: (() -> Void)?
    var onExit: (() -> Void)?

    private let stack = NSStackView()
    private let summary: String
    private var copyButton: NSButton?

    private static let longFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.dateFormat = "EEEE, MMMM d, yyyy"
        return f
    }()

    static func longDate(_ e: Encounter) -> String {
        if let d = e.dateValue { return longFormatter.string(from: d) }
        return e.date
    }

    init(encounter e: Encounter, context: String, pinned: Bool) {
        let address = AddressBook.shared.resolved(for: e)
        var parts = [BubbleView.longDate(e), e.facility]
        if !address.isEmpty { parts.append(address) }
        if !e.doctor.isEmpty { parts.append(e.doctor) }
        if !e.reason.isEmpty { parts.append(e.reason) }
        summary = parts.joined(separator: "\n")

        super.init(frame: NSRect(x: 0, y: 0, width: BubbleView.width, height: 200))

        wantsLayer = true
        layer?.backgroundColor = NSColor(srgbRed: 0.894, green: 0.949, blue: 1.0, alpha: 1).cgColor
        layer?.cornerRadius = 14
        layer?.masksToBounds = true
        layer?.borderWidth = 1
        layer?.borderColor = Theme.accent.withAlphaComponent(0.35).cgColor

        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 16),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            stack.widthAnchor.constraint(equalToConstant: BubbleView.width - 32)
        ])

        let dim = Theme.secondaryText
        stack.addArrangedSubview(makeRow(.calendar, "Date visited", BubbleView.longDate(e),
                                         NSFont.systemFont(ofSize: 14, weight: .semibold), Theme.navy, pinned))
        var facility = e.facility
        if !e.location.isEmpty { facility += "\n" + e.location }
        stack.addArrangedSubview(makeRow(.building, "Facility", facility,
                                         NSFont.systemFont(ofSize: 13, weight: .medium), Theme.primaryText, pinned))
        stack.addArrangedSubview(makeRow(.pin, "Address", address.isEmpty ? "No address on file" : address,
                                         NSFont.systemFont(ofSize: 13), address.isEmpty ? dim : Theme.primaryText, pinned))
        stack.addArrangedSubview(makeRow(.person, "Provider", e.doctor.isEmpty ? "\u{2014}" : e.doctor,
                                         NSFont.systemFont(ofSize: 13), Theme.primaryText, pinned))
        stack.addArrangedSubview(makeRow(.note, "Reason for visit", e.reason.isEmpty ? "\u{2014}" : e.reason,
                                         NSFont.systemFont(ofSize: 13), Theme.primaryText, pinned))

        let sep = NSBox()
        sep.boxType = .separator
        sep.translatesAutoresizingMaskIntoConstraints = false
        sep.widthAnchor.constraint(equalToConstant: BubbleView.width - 32).isActive = true
        stack.addArrangedSubview(sep)

        var footerText = e.visitID
        if !context.isEmpty { footerText += (footerText.isEmpty ? "" : "  \u{2022}  ") + context }
        let footer = NSTextField(labelWithString: footerText)
        footer.font = NSFont.systemFont(ofSize: 10)
        footer.textColor = dim
        stack.addArrangedSubview(footer)

        if pinned {
            let copy = NSButton(title: "Copy", target: self, action: #selector(copyTapped))
            copy.bezelStyle = .rounded
            copy.controlSize = .small
            copy.font = NSFont.systemFont(ofSize: 11)
            copyButton = copy
            let hint = NSTextField(labelWithString: "Press Esc to close")
            hint.font = NSFont.systemFont(ofSize: 10)
            hint.textColor = dim
            let bar = NSStackView(views: [copy, hint])
            bar.orientation = .horizontal
            bar.alignment = .centerY
            bar.spacing = 10
            stack.addArrangedSubview(bar)
        } else {
            let hint = NSTextField(labelWithString: "Click the eye to pin  \u{2022}  Space on a row")
            hint.font = NSFont.systemFont(ofSize: 10)
            hint.textColor = dim
            stack.addArrangedSubview(hint)
        }
    }

    required init?(coder decoder: NSCoder) {
        fatalError("init(coder:) not used")
    }

    private func makeRow(_ kind: GlyphKind, _ caption: String, _ value: String,
                         _ font: NSFont, _ color: NSColor, _ selectable: Bool) -> NSView {
        let icon = NSImageView()
        icon.image = Glyph.image(kind, size: 18, color: Theme.accent)
        icon.translatesAutoresizingMaskIntoConstraints = false
        icon.widthAnchor.constraint(equalToConstant: 18).isActive = true
        icon.heightAnchor.constraint(equalToConstant: 18).isActive = true

        let cap = NSTextField(labelWithString: caption.uppercased())
        cap.font = NSFont.systemFont(ofSize: 9, weight: .semibold)
        cap.textColor = Theme.secondaryText

        let val = NSTextField(wrappingLabelWithString: value)
        val.font = font
        val.textColor = color
        val.isSelectable = selectable
        val.maximumNumberOfLines = 0
        val.preferredMaxLayoutWidth = BubbleView.textWidth
        val.translatesAutoresizingMaskIntoConstraints = false
        val.widthAnchor.constraint(equalToConstant: BubbleView.textWidth).isActive = true

        let text = NSStackView(views: [cap, val])
        text.orientation = .vertical
        text.alignment = .leading
        text.spacing = 2

        let row = NSStackView(views: [icon, text])
        row.orientation = .horizontal
        row.alignment = .top
        row.spacing = 10
        return row
    }

    func fittedSize() -> NSSize {
        stack.layoutSubtreeIfNeeded()
        return NSSize(width: BubbleView.width, height: ceil(stack.fittingSize.height) + 30)
    }

    @objc private func copyTapped() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(summary, forType: .string)
        copyButton?.title = "Copied"
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for a in trackingAreas { removeTrackingArea(a) }
        addTrackingArea(NSTrackingArea(rect: bounds,
                                       options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                       owner: self, userInfo: nil))
    }

    override func mouseEntered(with event: NSEvent) { onEnter?() }
    override func mouseExited(with event: NSEvent) { onExit?() }
}

// MARK: - Controller

final class VisitBubble: NSObject {
    static let shared = VisitBubble()

    private var panel: BubblePanel?
    private var showTimer: Timer?
    private var hideTimer: Timer?
    private var monitor: Any?
    private var currentKey: String?
    private var pinnedKey: String?
    private weak var anchorWindow: NSWindow?

    private override init() {
        super.init()
        let nc = NotificationCenter.default
        nc.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            self?.hide()
        }
        for name in [NSWindow.didMoveNotification, NSWindow.didResizeNotification] {
            nc.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                guard let me = self else { return }
                if let w = note.object as? NSWindow, w === me.panel { return }
                me.hide()
            }
        }
    }

    private func key(_ e: Encounter) -> String {
        return e.visitID + "|" + e.date + "|" + e.facility
    }

    // MARK: Public

    func hoverEnter(_ e: Encounter, context: String, anchor: NSView) {
        cancelHide()
        if pinnedKey != nil { return }
        let k = key(e)
        if let p = panel, p.isVisible, currentKey == k { return }
        showTimer?.invalidate()
        let delay: TimeInterval = (panel?.isVisible ?? false) ? 0.05 : 0.3
        showTimer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self, weak anchor] _ in
            guard let me = self, let a = anchor else { return }
            me.present(e, context: context, anchor: a, pinned: false)
        }
    }

    func hoverExit() {
        showTimer?.invalidate()
        showTimer = nil
        if pinnedKey == nil { scheduleHide() }
    }

    func togglePin(_ e: Encounter, context: String, anchor: NSView) {
        if pinnedKey == key(e), panel?.isVisible == true {
            hide()
            return
        }
        present(e, context: context, anchor: anchor, pinned: true)
    }

    func hide() {
        showTimer?.invalidate()
        showTimer = nil
        hideTimer?.invalidate()
        hideTimer = nil
        let wasKey = panel?.isKeyWindow ?? false
        panel?.orderOut(nil)
        currentKey = nil
        pinnedKey = nil
        if let m = monitor {
            NSEvent.removeMonitor(m)
            monitor = nil
        }
        if wasKey { anchorWindow?.makeKey() }
    }

    // MARK: Private

    private func scheduleHide() {
        hideTimer?.invalidate()
        hideTimer = Timer.scheduledTimer(withTimeInterval: 0.35, repeats: false) { [weak self] _ in
            self?.hide()
        }
    }

    private func cancelHide() {
        hideTimer?.invalidate()
        hideTimer = nil
    }

    private func makePanel() -> BubblePanel {
        let p = BubblePanel(contentRect: NSRect(x: 0, y: 0, width: BubbleView.width, height: 200),
                            styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        p.isFloatingPanel = true
        p.level = .floating
        p.backgroundColor = .clear
        p.isOpaque = false
        p.hasShadow = true
        p.hidesOnDeactivate = false
        p.isReleasedWhenClosed = false
        return p
    }

    private func present(_ e: Encounter, context: String, anchor: NSView, pinned: Bool) {
        cancelHide()
        showTimer?.invalidate()
        showTimer = nil
        currentKey = key(e)
        pinnedKey = pinned ? currentKey : nil
        anchorWindow = anchor.window

        let view = BubbleView(encounter: e, context: context, pinned: pinned)
        view.onEnter = { [weak self] in self?.cancelHide() }
        view.onExit = { [weak self] in
            guard let me = self else { return }
            if me.pinnedKey == nil { me.scheduleHide() }
        }
        let size = view.fittedSize()
        view.frame = NSRect(origin: .zero, size: size)

        let p = panel ?? makePanel()
        panel = p
        p.contentView = view
        place(p, size: size, anchor: anchor)
        p.invalidateShadow()
        if pinned {
            p.makeKeyAndOrderFront(nil)
        } else {
            p.orderFront(nil)
        }
        installMonitor()
    }

    private func place(_ p: NSPanel, size: NSSize, anchor: NSView) {
        guard let w = anchor.window else { return }
        let r = w.convertToScreen(anchor.convert(anchor.bounds, to: nil))
        let screen = (w.screen ?? NSScreen.main)?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        var x = r.minX
        var y = r.minY - 4 - size.height
        if y < screen.minY + 8 { y = r.maxY + 4 }
        x = min(max(x, screen.minX + 8), screen.maxX - size.width - 8)
        y = min(max(y, screen.minY + 8), screen.maxY - size.height - 8)
        p.setFrame(NSRect(x: x, y: y, width: size.width, height: size.height), display: true)
    }

    private func installMonitor() {
        if monitor != nil { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .keyDown]) { [weak self] event in
            guard let me = self, let p = me.panel, p.isVisible else { return event }
            if event.type == .keyDown {
                if event.keyCode == 53 {
                    me.hide()
                    return nil
                }
                return event
            }
            if event.window === p { return event }
            if let w = event.window, let hit = w.contentView?.hitTest(event.locationInWindow), hit is EyeButton {
                return event
            }
            if me.pinnedKey != nil { me.hide() }
            return event
        }
    }
}

// MARK: - Table cell that adapts to row selection

final class RowCell: NSTableCellView {
    var normalColor: NSColor = Theme.primaryText
    var eyeButton: EyeButton?
    var eyeNormal: NSImage?
    var eyeHover: NSImage?
    var eyeSelected: NSImage?
    var wandButton: NSButton?
    var wandNormal: NSImage?
    var wandSelected: NSImage?

    override var backgroundStyle: NSView.BackgroundStyle {
        didSet { applyStyle() }
    }

    func applyStyle() {
        let selected = (backgroundStyle == .dark)
        textField?.textColor = selected ? NSColor.white : normalColor
        if let w = wandButton { w.image = selected ? wandSelected : wandNormal }
        if let b = eyeButton {
            b.normalImage = selected ? eyeSelected : eyeNormal
            b.hoverImage = selected ? eyeSelected : eyeHover
            b.image = b.normalImage
        }
    }
}
