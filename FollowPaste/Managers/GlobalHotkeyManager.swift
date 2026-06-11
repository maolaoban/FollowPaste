import AppKit

@MainActor
class GlobalHotkeyManager {
    static let shared = GlobalHotkeyManager()

    private var globalKeyMonitor: Any?
    private var localKeyMonitor: Any?
    private var globalScrollMonitor: Any?
    private var globalFlagsMonitor: Any?
    private var localFlagsMonitor: Any?
    private var isPasting = false

    func start() {
        globalKeyMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) {
            [weak self] event in
            let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            let keyCode = event.keyCode
            DispatchQueue.main.async { self?.handleKeyEvent(modifiers: modifiers, keyCode: keyCode) }
        }
        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) {
            [weak self] event in
            let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            let keyCode = event.keyCode
            DispatchQueue.main.async { self?.handleKeyEvent(modifiers: modifiers, keyCode: keyCode) }
            return event
        }
        globalScrollMonitor = NSEvent.addGlobalMonitorForEvents(matching: .scrollWheel) {
            [weak self] event in
            let optionPressed = event.modifierFlags.contains(.option)
            let deltaY = event.scrollingDeltaY
            DispatchQueue.main.async { self?.handleScrollEvent(optionPressed: optionPressed, deltaY: deltaY) }
        }
        globalFlagsMonitor = NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged) {
            [weak self] event in
            let optionPressed = event.modifierFlags.contains(.option)
            DispatchQueue.main.async { self?.handleFlagsEvent(optionPressed: optionPressed) }
        }
        localFlagsMonitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) {
            [weak self] event in
            let optionPressed = event.modifierFlags.contains(.option)
            DispatchQueue.main.async { self?.handleFlagsEvent(optionPressed: optionPressed) }
            return event
        }
    }

    func stop() {
        if let m = globalKeyMonitor { NSEvent.removeMonitor(m) }
        if let m = localKeyMonitor { NSEvent.removeMonitor(m) }
        if let m = globalScrollMonitor { NSEvent.removeMonitor(m) }
        if let m = globalFlagsMonitor { NSEvent.removeMonitor(m) }
        if let m = localFlagsMonitor { NSEvent.removeMonitor(m) }
    }

    private func handleFlagsEvent(optionPressed: Bool) {
        IconManager.shared.showScrollHint(optionPressed)
    }

    private func handleScrollEvent(optionPressed: Bool, deltaY: CGFloat) {
        guard optionPressed else { return }
        guard HistoryManager.shared.items.count > 1 else { return }

        if deltaY > 0 {
            HistoryManager.shared.cycleBackward()
        } else if deltaY < 0 {
            HistoryManager.shared.cycleForward()
        }
    }

    private func handleKeyEvent(modifiers: NSEvent.ModifierFlags, keyCode: UInt16) {
        guard !isPasting else { return }

        // ⌘V: Remove top icon after system pastes our pre-synced content
        if modifiers == .command && keyCode == 9 {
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
