import Cocoa
import ApplicationServices

class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var historyWindowController: HistoryWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupMenuBar()

        ClipboardMonitor.shared.start()
        IconManager.shared.startMouseTracking()
        GlobalHotkeyManager.shared.start()

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            self?.checkAccessibilityPermissions()
        }
    }

    // MARK: - Accessibility

    private func checkAccessibilityPermissions() {
        let trusted = AXIsProcessTrusted()
        if !trusted {
            let alert = NSAlert()
            if let iconURL = Bundle.main.url(forResource: "AppIcon", withExtension: "icns") {
                alert.icon = NSImage(contentsOf: iconURL)
            }
            alert.messageText = "需要辅助功能权限"
            alert.informativeText =
                "FollowPaste 需要辅助功能权限才能监听全局鼠标移动。"
            alert.alertStyle = .warning
            alert.addButton(withTitle: "打开系统设置")
            alert.addButton(withTitle: "稍后")
            if alert.runModal() == .alertFirstButtonReturn {
                NSWorkspace.shared.open(
                    URL(
                        string:
                            "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
                    )!)
            }
        }
    }

    // MARK: - Menu Bar

    private func setupMenuBar() {
        statusItem = NSStatusBar.system.statusItem(
            withLength: NSStatusItem.variableLength)

        if let button = statusItem.button {
            if let image = NSImage(
                systemSymbolName: "doc.on.clipboard",
                accessibilityDescription: "FollowPaste")
            {
                image.isTemplate = true
                button.image = image
            } else {
                button.title = "FP"
            }
        }

        let menu = NSMenu()

        let historyItem = NSMenuItem(
            title: "历史记录",
            action: #selector(showHistory),
            keyEquivalent: "")
        historyItem.image = NSImage(systemSymbolName: "clock.arrow.circlepath", accessibilityDescription: nil)
        menu.addItem(historyItem)

        menu.addItem(.separator())

        let clearItem = NSMenuItem(
            title: "清空",
            action: #selector(clearAll),
            keyEquivalent: "")
        clearItem.image = NSImage(systemSymbolName: "trash", accessibilityDescription: nil)
        menu.addItem(clearItem)

        menu.addItem(.separator())

        let switchHintItem = NSMenuItem(
            title: "Option + 滚轮切换图标",
            action: nil,
            keyEquivalent: "")
        switchHintItem.isEnabled = false
        menu.addItem(switchHintItem)

        menu.addItem(.separator())
        let quitItem = NSMenuItem(
            title: "退出 FollowPaste",
            action: #selector(quitApp),
            keyEquivalent: "")
        quitItem.image = NSImage(systemSymbolName: "power", accessibilityDescription: nil)
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    @objc private func showHistory() {
        if historyWindowController == nil {
            historyWindowController = HistoryWindowController()
        }
        historyWindowController?.showWindow(nil)
        historyWindowController?.refreshTable()
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func clearAll() {
        for item in HistoryManager.shared.items {
            IconManager.shared.removeIcon(itemId: item.id)
        }
    }

    @objc private func quitApp() {
        NSApplication.shared.terminate(nil)
    }
}
