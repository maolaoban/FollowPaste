import AppKit

@MainActor
class IconManager {
    static let shared = IconManager()

    private var windows: [UUID: FloatingIconWindow] = [:]
    private var hintWindow: NSWindow?
    private var hintHideWorkItem: DispatchWorkItem?
    private var mouseMonitor: Any?
    private var animationTimer: Timer?
    private var currentPositions: [UUID: CGPoint] = [:]
    private var isOptionPressed = false

    private let iconSize: CGFloat = 34
    private let overlapFactor: CGFloat = 0.75
    private let xOffset: CGFloat = 20
    private var yOffset: CGFloat { -iconSize / 2 - 18 }

    private var horizontalSpacing: CGFloat {
        iconSize * (1.0 - overlapFactor)
    }

    // MARK: - Create / Remove

    func createIcon(for item: HistoryItem, atFront: Bool = false) {
        guard windows[item.id] == nil else { return }

        let mousePos = NSEvent.mouseLocation

        let window = FloatingIconWindow(content: item.content)
        window.historyItem = item
        item.floatingWindow = window

        let initialPos: CGPoint
        if atFront {
            initialPos = CGPoint(x: mousePos.x + xOffset, y: mousePos.y + yOffset)
        } else if let latestId = orderedIds().first, let latestPos = currentPositions[latestId] {
            initialPos = CGPoint(x: latestPos.x + horizontalSpacing, y: latestPos.y)
        } else {
            initialPos = CGPoint(x: mousePos.x + xOffset, y: mousePos.y + yOffset)
        }

        window.setFrameOrigin(initialPos)
        currentPositions[item.id] = initialPos

        window.orderFront(nil)
        window.showWithAnimation()
        windows[item.id] = window

        startAnimationLoopIfNeeded()
    }

    func removeIcon(itemId: UUID) {
        guard let window = windows[itemId] else { return }
        window.hideWithAnimation { [weak self] in
            self?.windows.removeValue(forKey: itemId)
            self?.currentPositions.removeValue(forKey: itemId)
        }
    }

    func refreshWindowOrder() {
        for item in HistoryManager.shared.items {
            windows[item.id]?.orderFront(nil)
        }
        hintWindow?.orderFront(nil)
    }

    // MARK: - Scroll Hint

    func showScrollHint(_ show: Bool) {
        guard show != isOptionPressed else { return }
        isOptionPressed = show

        hintHideWorkItem?.cancel()
        hintHideWorkItem = nil

        if show {
            showHintWindow()
        } else {
            hideHintWindow()
        }
    }

    private func ensureHintWindow() -> NSWindow {
        if let existing = hintWindow { return existing }

        let scrollImage = NSImage(named: "scroll")
        let hintSize = NSSize(width: 22, height: 44)
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: hintSize),
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        window.isOpaque = false
        window.backgroundColor = .clear
        window.level = .popUpMenu
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
        window.ignoresMouseEvents = true

        let imageView = NSImageView(frame: NSRect(origin: .zero, size: hintSize))
        imageView.image = scrollImage
        imageView.imageScaling = .scaleProportionallyDown
        window.contentView = imageView

        hintWindow = window
        return window
    }

    private func showHintWindow() {
        let window = ensureHintWindow()
        window.alphaValue = 1.0
        updateHintPosition()
        window.orderFront(nil)
    }

    private func hideHintWindow() {
        guard let hintWindow = hintWindow else { return }
        hintWindow.alphaValue = 0
        let work = DispatchWorkItem { [weak self] in
            self?.hintWindow?.orderOut(nil)
        }
        hintHideWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: work)
    }

    private func updateHintPosition() {
        guard let hintWindow = hintWindow, hintWindow.isVisible,
              let lastId = orderedIds().last,
              let lastPos = currentPositions[lastId] else { return }
        let hintX = lastPos.x + iconSize + 4
        let hintY = lastPos.y + (iconSize - hintWindow.frame.height) / 2
        hintWindow.setFrameOrigin(CGPoint(x: hintX, y: hintY))
    }

    // MARK: - Mouse Tracking

    func startMouseTracking() {
        guard mouseMonitor == nil else { return }
        mouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: .mouseMoved) {
            [weak self] _ in
            DispatchQueue.main.async { self?.startAnimationLoopIfNeeded() }
        }
    }

    func stopMouseTracking() {
        if let monitor = mouseMonitor {
            NSEvent.removeMonitor(monitor)
            mouseMonitor = nil
        }
        animationTimer?.invalidate()
        animationTimer = nil
    }

    // MARK: - Animation Loop (snake following)

    private func startAnimationLoopIfNeeded() {
        guard animationTimer == nil, !windows.isEmpty else { return }
        let timer = Timer(timeInterval: 1.0/60.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        RunLoop.main.add(timer, forMode: .common)
        animationTimer = timer
    }

    private func tick() {
        let mousePos = NSEvent.mouseLocation
        let ids = orderedIds()

        guard !ids.isEmpty else {
            animationTimer?.invalidate()
            animationTimer = nil
            return
        }

        var targets: [UUID: CGPoint] = [:]

        for (index, id) in ids.enumerated() {
            if index == 0 {
                targets[id] = CGPoint(x: mousePos.x + xOffset, y: mousePos.y + yOffset)
            } else {
                let prevId = ids[index - 1]
                let prevPos = currentPositions[prevId] ?? mousePos
                targets[id] = CGPoint(x: prevPos.x + horizontalSpacing, y: prevPos.y)
            }
        }

        let smoothFactor: CGFloat = 0.22

        for (id, target) in targets {
            let current = currentPositions[id] ?? target
            let newPos = CGPoint(
                x: current.x + (target.x - current.x) * smoothFactor,
                y: current.y + (target.y - current.y) * smoothFactor
            )
            currentPositions[id] = newPos
            windows[id]?.setFrameOrigin(newPos)
        }

        if isOptionPressed {
            updateHintPosition()
        }
    }

    // MARK: - Helpers

    private func orderedIds() -> [UUID] {
        HistoryManager.shared.items.reversed().compactMap { item in
            windows[item.id] != nil ? item.id : nil
        }
    }
}
