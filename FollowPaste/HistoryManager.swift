import AppKit
import Combine

@MainActor
class HistoryManager: ObservableObject {
    static let shared = HistoryManager()
    static let maxItems = 10

    @Published var items: [HistoryItem] = []

    nonisolated(unsafe) static let itemAddedNotification = Notification.Name("HistoryManagerItemAdded")
    nonisolated(unsafe) static let itemRemovedNotification = Notification.Name("HistoryManagerItemRemoved")

    func add(_ content: ClipboardContent) {
        if let last = items.last {
            switch (last.content, content) {
            case (.text(let a), .text(let b)) where a == b:
                return
            case (.image, .image): break
            case (.file(let a), .file(let b)) where a == b:
                return
            default: break
            }
        }

        let item = HistoryItem(content: content)
        items.append(item)

        if items.count > Self.maxItems {
            let removed = items.removeFirst()
            IconManager.shared.removeIcon(itemId: removed.id)
            NotificationCenter.default.post(name: Self.itemRemovedNotification, object: removed.id)
        }

        NotificationCenter.default.post(name: Self.itemAddedNotification, object: item)
        IconManager.shared.createIcon(for: item)
        syncPasteboardToLatest()
    }

    func remove(_ id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        let item = items[index]
        IconManager.shared.removeIcon(itemId: item.id)
        items.remove(at: index)
        NotificationCenter.default.post(name: Self.itemRemovedNotification, object: id)
    }

    var latestItem: HistoryItem? {
        items.last
    }

    func moveToLatest(id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }

        if index == items.count - 1 {
            syncPasteboardToLatest()
            return
        }

        let item = items.remove(at: index)
        items.append(item)
        IconManager.shared.createIcon(for: item, atFront: true)
        IconManager.shared.refreshWindowOrder()
        syncPasteboardToLatest()
    }

    /// Move latest item to oldest position, making second-latest the new top.
    func cycleForward() {
        guard items.count > 1 else { return }
        let latest = items.removeLast()
        items.insert(latest, at: 0)
        IconManager.shared.refreshWindowOrder()
        syncPasteboardToLatest()
    }

    /// Move oldest item to latest position, making it the new top.
    func cycleBackward() {
        guard items.count > 1 else { return }
        let oldest = items.removeFirst()
        items.append(oldest)
        IconManager.shared.refreshWindowOrder()
        syncPasteboardToLatest()
    }

    private func syncPasteboardToLatest() {
        guard let latest = items.last else { return }
        PasteHelper.shared.writeToPasteboard(latest.content)
    }
}
