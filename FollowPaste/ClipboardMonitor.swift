import AppKit

@MainActor
class ClipboardMonitor {
    static let shared = ClipboardMonitor()

    private var timer: Timer?
    private var lastChangeCount: Int = NSPasteboard.general.changeCount
    private var isPasteboardWriteInProgress = false

    func start() {
        lastChangeCount = NSPasteboard.general.changeCount
        print("[ClipboardMonitor] Started. Initial changeCount: \(lastChangeCount)")
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.checkPasteboard()
            }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func checkPasteboard() {
        guard !isPasteboardWriteInProgress else { return }
        let currentCount = NSPasteboard.general.changeCount
        guard currentCount != lastChangeCount else { return }
        lastChangeCount = currentCount
        print("[ClipboardMonitor] Change detected. count=\(currentCount)")

        guard let content = readPasteboard() else {
            print("[ClipboardMonitor] readPasteboard returned nil")
            return
        }
        print("[ClipboardMonitor] Content read: \(content)")
        HistoryManager.shared.add(content)
    }

    func markPasteboardWriteInProgress() {
        isPasteboardWriteInProgress = true
    }

    func clearPasteboardWriteFlag() {
        isPasteboardWriteInProgress = false
        lastChangeCount = NSPasteboard.general.changeCount
    }

    private func readPasteboard() -> ClipboardContent? {
        let pb = NSPasteboard.general

        if let fileURLs = pb.readObjects(forClasses: [NSURL.self], options: nil) as? [URL],
           !fileURLs.isEmpty
        {
            return .file(fileURLs)
        }

        if let image = NSImage(pasteboard: pb) {
            return .image(image)
        }

        if let text = pb.string(forType: .string), !text.isEmpty {
            return .text(text)
        }

        return nil
    }
}
