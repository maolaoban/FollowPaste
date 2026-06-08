import AppKit

@MainActor
class GlobalHotkeyManager {
    static let shared = GlobalHotkeyManager()

    private var globalKeyMonitor: Any?
    private var localKeyMonitor: Any?
    private var globalScrollMonitor: Any?
    private var isPasting = false

    func start() {
        globalKeyMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) {
            [weak self] event in
            self?.handleKeyEvent(event)
        }
        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) {
            [weak self] event in
            self?.handleKeyEvent(event)
            return event
        }
        globalScrollMonitor = NSEvent.addGlobalMonitorForEvents(matching: .scrollWheel) {
            [weak self] event in
            self?.handleScrollEvent(event)
        }
    }

    func stop() {
        if let m = globalKeyMonitor { NSEvent.removeMonitor(m) }
        if let m = localKeyMonitor { NSEvent.removeMonitor(m) }
        if let m = globalScrollMonitor { NSEvent.removeMonitor(m) }
    }

    private func handleScrollEvent(_ event: NSEvent) {
        guard event.modifierFlags.contains(.option) else { return }
        guard HistoryManager.shared.items.count > 1 else { return }

        if event.scrollingDeltaY > 0 {
            HistoryManager.shared.cycleBackward()
        } else if event.scrollingDeltaY < 0 {
            HistoryManager.shared.cycleForward()
        }
    }

    private func handleKeyEvent(_ event: NSEvent) {
        guard !isPasting else { return }

        let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)

        // ⌘V: Remove top icon after system pastes our pre-synced content
        if modifiers == .command && event.keyCode == 9 {
            guard let item = HistoryManager.shared.latestItem else { return }

            isPasting = true

            if item.floatingWindow != nil {
                IconManager.shared.removeIcon(itemId: item.id)
            }
            HistoryManager.shared.remove(item.id)

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { @MainActor in
                self.isPasting = false
            }
        }
    }
}
