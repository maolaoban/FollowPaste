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
            alert.messageText = "需要辅助功能权限"
            alert.informativeText =
                "FollowPaste 需要辅助功能权限才能监听全局鼠标移动和模拟按键粘贴。\n\n请在打开的系统设置中，点击左下角锁图标解锁，然后将 FollowPaste 添加到辅助功能列表中并勾选。"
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
            keyEquivalent: "h")
        historyItem.keyEquivalentModifierMask = [.command, .shift]
        menu.addItem(historyItem)

        menu.addItem(.separator())
        menu.addItem(
            NSMenuItem(
                title: "退出 FollowPaste",
                action: #selector(quitApp),
                keyEquivalent: "q"))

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

    @objc private func quitApp() {
        NSApplication.shared.terminate(nil)
    }
}
