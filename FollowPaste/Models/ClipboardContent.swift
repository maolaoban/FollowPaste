import AppKit

enum ClipboardContent {
    case text(String)
    case image(NSImage)
    case file([URL])
}
