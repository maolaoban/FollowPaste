import AppKit

@MainActor
class ClipboardMonitor {
    static let shared = ClipboardMonitor()

    private var timer: Timer?
    private var lastChangeCount: Int = NSPasteboard.general.changeCount
    private var isPasteboardWriteInProgress = false

    func start() {
        lastChangeCount = NSPasteboard.general.changeCount
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkPasteboard() }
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

        guard let content = readPasteboard() else { return }
        HistoryManager.shared.add(content)
    }

    func markPasteboardWriteInProgress() {
        isPasteboardWriteInProgress = true
    }

    func clearPasteboardWriteFlag() {
        isPasteboardWriteInProgress = false
        lastChangeCount = NSPasteboard.general.changeCount
    }

    private func readFilesFromPasteboard(_ pb: NSPasteboard) -> [URL]? {
        let fileURLType = NSPasteboard.PasteboardType("public.file-url")
        var urls: [URL] = []
        for item in pb.pasteboardItems ?? [] {
            if let fileURLString = item.string(forType: fileURLType),
               let url = URL(string: fileURLString)
            {
                urls.append(url)
            }
        }
        if !urls.isEmpty { return urls }

        let filenamesType = NSPasteboard.PasteboardType("NSFilenamesPboardType")
        if let paths = pb.propertyList(forType: filenamesType) as? [String],
           !paths.isEmpty
        {
            return paths.map { URL(fileURLWithPath: $0) }
        }

        return nil
    }

    private func readPasteboard() -> ClipboardContent? {
        let pb = NSPasteboard.general

        // Check files first — Finder includes file icon as image data
        if let files = readFilesFromPasteboard(pb), !files.isEmpty {
            return .file(files)
        }

        // Image: use NSImage(pasteboard:) first (handles edge cases),
        // fallback to raw data for types not covered
        if let image = NSImage(pasteboard: pb) ?? readImageRaw(pb) {
            return .image(image)
        }

        if let text = pb.string(forType: .string), !text.isEmpty {
            return .text(text)
        }

        return nil
    }

    private func readImageRaw(_ pb: NSPasteboard) -> NSImage? {
        let available = pb.types ?? []
        let imageTypes: [NSPasteboard.PasteboardType] = [.tiff, .png, .pdf]
        for type in imageTypes where available.contains(type) {
            if let data = pb.data(forType: type), let image = NSImage(data: data) {
                return image
            }
        }
        return nil
    }
}
