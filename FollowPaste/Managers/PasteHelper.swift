import AppKit

@MainActor
class PasteHelper {
    static let shared = PasteHelper()

    func writeToPasteboard(_ content: ClipboardContent) {
        ClipboardMonitor.shared.markPasteboardWriteInProgress()

        let pb = NSPasteboard.general
        pb.clearContents()

        switch content {
        case .text(let string):
            pb.setString(string, forType: .string)
        case .image(let image):
            if let tiff = image.tiffRepresentation {
                pb.setData(tiff, forType: .tiff)
            }
        case .file(let urls):
            let paths = urls.map { $0.path }
            let legacyType = NSPasteboard.PasteboardType("NSFilenamesPboardType")
            pb.setPropertyList(paths, forType: legacyType)
        }

        let timer = Timer(timeInterval: 0.1, repeats: false) { _ in
            ClipboardMonitor.shared.clearPasteboardWriteFlag()
        }
        RunLoop.main.add(timer, forMode: .common)
    }

    func simulateCommandV() {
        let source = CGEventSource(stateID: .hidSystemState)
        let vKey: CGKeyCode = 9

        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: vKey, keyDown: true)
        keyDown?.flags = CGEventFlags.maskCommand
        keyDown?.post(tap: .cghidEventTap)

        // Small delay for reliable delivery
        usleep(10_000)

        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: vKey, keyDown: false)
        keyUp?.post(tap: .cghidEventTap)
    }

    func paste(content: ClipboardContent) {
        writeToPasteboard(content)

        let timer = Timer(timeInterval: 0.15, repeats: false) { [weak self] _ in
            self?.simulateCommandV()
        }
        RunLoop.main.add(timer, forMode: .common)
    }
}
