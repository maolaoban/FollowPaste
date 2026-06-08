import AppKit

class FloatingIconWindow: NSWindow {
    weak var historyItem: HistoryItem?

    private let iconSize = NSSize(width: 34, height: 34)
    private var iconView: IconVisualView!
    private var backgroundView: NSView!

    init(content: ClipboardContent) {
        super.init(
            contentRect: NSRect(origin: .zero, size: iconSize),
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )

        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        level = .popUpMenu
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
        ignoresMouseEvents = true
        isMovableByWindowBackground = false
        hidesOnDeactivate = false

        // Simple glass-like background view
        backgroundView = NSView(frame: NSRect(origin: .zero, size: iconSize))
        backgroundView.wantsLayer = true
        backgroundView.layer?.cornerRadius = 17
        backgroundView.layer?.masksToBounds = true
        backgroundView.layer?.backgroundColor = NSColor.windowBackgroundColor.withAlphaComponent(0.75).cgColor
        backgroundView.layer?.borderWidth = 1.0
        backgroundView.layer?.borderColor = NSColor.white.withAlphaComponent(0.8).cgColor

        iconView = IconVisualView(content: content)
        iconView.frame = backgroundView.bounds
        iconView.autoresizingMask = [.width, .height]
        backgroundView.addSubview(iconView)

        contentView = backgroundView
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}
