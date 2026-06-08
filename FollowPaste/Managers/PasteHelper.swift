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
            pb.writeObjects([image])
        case .file(let urls):
            pb.writeObjects(urls as [NSURL])
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { @MainActor in
            ClipboardMonitor.shared.clearPasteboardWriteFlag()
        }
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

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { @MainActor in
            self.simulateCommandV()
        }
    }
}
