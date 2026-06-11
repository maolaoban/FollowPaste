import AppKit

class IconVisualView: NSView {
    private let content: ClipboardContent

    init(content: ClipboardContent) {
        self.content = content
        super.init(frame: .zero)
        wantsLayer = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ dirtyRect: NSRect) {
        switch content {
        case .text(let string):
            drawText(string)
        case .image(let nsImage):
            drawImage(nsImage)
        case .file(let urls):
            drawFile(urls)
        }
    }

    // MARK: - Text

    private func drawText(_ text: String) {
        let count = min(text.count, 4)
        switch count {
        case 0: break
        case 1:
            drawSingleChar(text)
        case 2:
            drawTwoChars(text)
        default:
            drawGrid(String(text.prefix(4)))
        }
    }

    private func drawSingleChar(_ text: String) {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedSystemFont(ofSize: 18, weight: .medium),
            .foregroundColor: NSColor.labelColor,
        ]
        let size = text.size(withAttributes: attrs)
        let point = NSPoint(
            x: (bounds.width - size.width) / 2,
            y: (bounds.height - size.height) / 2)
        text.draw(at: point, withAttributes: attrs)
    }

    private func drawTwoChars(_ text: String) {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedSystemFont(ofSize: 14, weight: .medium),
            .foregroundColor: NSColor.labelColor,
        ]
        let size = text.size(withAttributes: attrs)
        let point = NSPoint(
            x: (bounds.width - size.width) / 2,
            y: (bounds.height - size.height) / 2)
        text.draw(at: point, withAttributes: attrs)
    }

    private func drawGrid(_ text: String) {
        let chars = Array(text)
        let fontSize: CGFloat = 10
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedSystemFont(ofSize: fontSize, weight: .medium),
            .foregroundColor: NSColor.labelColor,
        ]

        let topRow = chars.prefix(2).map(String.init).joined()
        let bottomRow = chars.dropFirst(2).map(String.init).joined()

        let topSize = topRow.size(withAttributes: attrs)
        let bottomSize = bottomRow.size(withAttributes: attrs)
        let totalHeight = topSize.height + bottomSize.height

        let topPoint = NSPoint(
            x: (bounds.width - topSize.width) / 2,
            y: bounds.height / 2 + (totalHeight / 2 - topSize.height))
        let bottomPoint = NSPoint(
            x: (bounds.width - bottomSize.width) / 2,
            y: bounds.height / 2 - bottomSize.height)

        topRow.draw(at: topPoint, withAttributes: attrs)
        bottomRow.draw(at: bottomPoint, withAttributes: attrs)
    }

    // MARK: - Image

    private func drawImage(_ image: NSImage) {
        guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 10, weight: .medium),
                .foregroundColor: NSColor.labelColor,
            ]
            let text = "IMG"
            let size = text.size(withAttributes: attrs)
            text.draw(
                at: NSPoint(x: (bounds.width - size.width) / 2, y: (bounds.height - size.height) / 2),
                withAttributes: attrs)
            return
        }

        NSGraphicsContext.current?.cgContext.draw(cgImage, in: bounds)
    }

    // MARK: - File

    private func drawFile(_ urls: [URL]) {
        // For image files, show thumbnail
        if urls.count == 1, let image = NSImage(contentsOf: urls[0]) {
            if let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) {
                NSGraphicsContext.current?.cgContext.draw(cgImage, in: bounds)
                return
            }
        }

        let icon = NSWorkspace.shared.icon(forFile: urls[0].path)
        let iconSize: CGFloat = bounds.width
        let iconRect = NSRect(
            x: (bounds.width - iconSize) / 2,
            y: (bounds.height - iconSize) / 2,
            width: iconSize, height: iconSize)
        icon.draw(in: iconRect, from: .zero, operation: .sourceOver, fraction: 1.0)

        if urls.count > 1 {
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.boldSystemFont(ofSize: 9),
                .foregroundColor: NSColor.white,
            ]
            let text = "\(urls.count)"
            let size = text.size(withAttributes: attrs)
            let badgeRect = NSRect(
                x: bounds.width - size.width - 10,
                y: 2,
                width: size.width + 6,
                height: size.height + 2)
            let badgePath = NSBezierPath(
                roundedRect: badgeRect, xRadius: badgeRect.height / 2, yRadius: badgeRect.height / 2)
            NSColor.systemRed.setFill()
            badgePath.fill()
            text.draw(
                at: NSPoint(x: badgeRect.origin.x + 3, y: badgeRect.origin.y + 1),
                withAttributes: attrs)
        }
    }
}
