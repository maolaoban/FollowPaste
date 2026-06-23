import AppKit

class FloatingIconWindow: NSWindow {
    weak var historyItem: HistoryItem?

    private let iconSize = NSSize(width: 36, height: 36)
    private var iconView: IconVisualView!
    private var visualEffectView: NSVisualEffectView!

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

        setupShadow()
        setupVisualEffectView(content: content)
    }

    private func setupShadow() {
        hasShadow = true
    }

    private func setupVisualEffectView(content: ClipboardContent) {
        visualEffectView = NSVisualEffectView(frame: NSRect(origin: .zero, size: iconSize))
        visualEffectView.material = .hudWindow
        visualEffectView.state = .active
        visualEffectView.blendingMode = .withinWindow
        visualEffectView.wantsLayer = true
        visualEffectView.layer?.cornerRadius = iconSize.width / 2
        visualEffectView.layer?.masksToBounds = true
        visualEffectView.layer?.backgroundColor = NSColor.windowBackgroundColor.withAlphaComponent(0.7).cgColor

        iconView = IconVisualView(content: content)
        iconView.frame = visualEffectView.bounds
        iconView.autoresizingMask = [.width, .height]
        visualEffectView.addSubview(iconView)

        contentView = visualEffectView
    }

    func showWithAnimation() {
        visualEffectView.alphaValue = 0
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.25
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            self.visualEffectView.animator().alphaValue = 1.0
        }
    }

    func hideWithAnimation(completion: @escaping () -> Void) {
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.15
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            self.visualEffectView.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            self?.orderOut(nil)
            completion()
        })
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}
