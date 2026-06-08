import Foundation

class HistoryItem: Identifiable {
    let id = UUID()
    let content: ClipboardContent
    let createdAt: Date
    weak var floatingWindow: FloatingIconWindow?

    init(content: ClipboardContent) {
        self.content = content
        self.createdAt = Date()
    }
}
