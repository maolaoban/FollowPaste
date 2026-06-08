import AppKit

@MainActor
class IconManager {
    static let shared = IconManager()

    private var windows: [UUID: FloatingIconWindow] = [:]
    private var hintWindow: NSWindow?
    private var hintImageView: NSImageView?
    private var mouseMonitor: Any?
    private var animationTimer: Timer?
    private var currentPositions: [UUID: CGPoint] = [:]
    private var isOptionPressed = false

    private let iconSize: CGFloat = 34
    private let overlapFactor: CGFloat = 0.75
    private let xOffset: CGFloat = 20
    private var yOffset: CGFloat { -iconSize / 2 - 8 }

    private var horizontalSpacing: CGFloat {
        iconSize * (1.0 - overlapFactor)
    }

    // MARK: - Create / Remove

    func createIcon(for item: HistoryItem) {
        let mousePos = NSEvent.mouseLocation

        let window = FloatingIconWindow(content: item.content)
        window.historyItem = item
        item.floatingWindow = window

        let initialPos: CGPoint
        if let latestId = orderedIds().first, let latestPos = currentPositions[latestId] {
            initialPos = CGPoint(x: latestPos.x + horizontalSpacing, y: latestPos.y)
        } else {
            initialPos = CGPoint(x: mousePos.x + xOffset, y: mousePos.y + yOffset)
        }

        window.setFrameOrigin(initialPos)
        currentPositions[item.id] = initialPos

        window.orderFront(nil)
        windows[item.id] = window

        startAnimationLoopIfNeeded()
    }

    func removeIcon(itemId: UUID) {
        windows[itemId]?.close()
        windows.removeValue(forKey: itemId)
        currentPositions.removeValue(forKey: itemId)
    }

    func refreshWindowOrder() {
        for item in HistoryManager.shared.items {
            windows[item.id]?.orderFront(nil)
        }
    }

    // MARK: - Scroll Hint

    func showScrollHint(_ show: Bool) {
        guard show != isOptionPressed else { return }
        isOptionPressed = show

        if show {
            showHintWindow()
        } else {
            hideHintWindow()
        }
    }

    private func showHintWindow() {
        guard hintWindow == nil else { return }

        guard let scrollImage = NSImage(contentsOfFile: Bundle.main.path(forResource: "scroll", ofType: "png", inDirectory: "Icons") ?? "") else { return }

        let hintSize = NSSize(width: 16, height: 34)
        hintWindow = NSWindow(
            contentRect: NSRect(origin: .zero, size: hintSize),
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        hintWindow?.isOpaque = false
        hintWindow?.backgroundColor = .clear
        hintWindow?.level = .popUpMenu
        hintWindow?.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
        hintWindow?.ignoresMouseEvents = true

        hintImageView = NSImageView(frame: NSRect(origin: .zero, size: hintSize))
        hintImageView?.image = scrollImage
        hintImageView?.imageScaling = .scaleProportionallyDown
        hintWindow?.contentView = hintImageView

        updateHintPosition()
        hintWindow?.orderFront(nil)
        hintWindow?.alphaValue = 0
        hintWindow?.animator().alphaValue = 0.9
    }

    private func hideHintWindow() {
        hintWindow?.animator().alphaValue = 0
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            self.hintWindow?.close()
            self.hintWindow = nil
            self.hintImageView = nil
        }
    }

    private func updateHintPosition() {
        guard let hintWindow = hintWindow, let topId = orderedIds().first,
              let topPos = currentPositions[topId] else { return }
        let hintX = topPos.x + iconSize + 4
        let hintY = topPos.y
        hintWindow.setFrameOrigin(CGPoint(x: hintX, y: hintY))
    }

    // MARK: - Mouse Tracking

    func startMouseTracking() {
        guard mouseMonitor == nil else { return }
        mouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: .mouseMoved) {
            [weak self] _ in
            Task { @MainActor [weak self] in
                self?.startAnimationLoopIfNeeded()
            }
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
        animationTimer = Timer.scheduledTimer(withTimeInterval: 1.0/60.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.tick()
            }
        }
        RunLoop.main.add(animationTimer!, forMode: .common)
    }

    private func tick() {
        let mousePos = NSEvent.mouseLocation
        let ids = orderedIds()

        guard !ids.isEmpty else { return }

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

        let smoothFactor: CGFloat = 0.18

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
