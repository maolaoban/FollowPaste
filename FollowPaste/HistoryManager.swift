import Foundation

@MainActor
class HistoryManager: ObservableObject {
    static let shared = HistoryManager()
    static let maxItems = 20

    @Published var items: [HistoryItem] = []

    nonisolated(unsafe) static let itemAddedNotification = Notification.Name("HistoryManagerItemAdded")
    nonisolated(unsafe) static let itemRemovedNotification = Notification.Name("HistoryManagerItemRemoved")

    func add(_ content: ClipboardContent) {
        if let last = items.last {
            switch (last.content, content) {
            case (.text(let a), .text(let b)) where a == b: return
            case (.image, .image): return
            case (.file(let a), .file(let b)) where a == b: return
            default: break
            }
        }

        let item = HistoryItem(content: content)
        items.append(item)

        if items.count > Self.maxItems {
            let removed = items.removeFirst()
            removed.floatingWindow?.close()
            NotificationCenter.default.post(name: Self.itemRemovedNotification, object: removed.id)
        }

        NotificationCenter.default.post(name: Self.itemAddedNotification, object: item)
    }

    func remove(_ id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        let item = items[index]
        item.floatingWindow?.close()
        items.remove(at: index)
        NotificationCenter.default.post(name: Self.itemRemovedNotification, object: id)
    }

    var latestItem: HistoryItem? {
        items.last
    }
}
