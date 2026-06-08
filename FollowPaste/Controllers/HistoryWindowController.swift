import AppKit

class HistoryWindowController: NSWindowController {
    private var tableView: NSTableView!
    private var scrollView: NSScrollView!
    private var observation: NSObjectProtocol?

    init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 500),
            styleMask: [.titled, .closable, .resizable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "剪贴板历史记录"
        window.center()

        super.init(window: window)
        setupTableView()
        observeHistoryChanges()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupTableView() {
        guard let contentView = window?.contentView else { return }

        scrollView = NSScrollView(frame: contentView.bounds)
        scrollView.hasVerticalScroller = true
        scrollView.autoresizingMask = [.width, .height]
        scrollView.borderType = .noBorder

        tableView = NSTableView()
        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("content"))
        column.width = scrollView.frame.width
        tableView.addTableColumn(column)
        tableView.headerView = nil
        tableView.dataSource = self
        tableView.delegate = self
        tableView.target = self
        tableView.doubleAction = #selector(tableViewDoubleClicked)
        tableView.rowSizeStyle = .custom

        scrollView.documentView = tableView
        contentView.addSubview(scrollView)
    }

    private func observeHistoryChanges() {
        observation = NotificationCenter.default.addObserver(
            forName: HistoryManager.itemAddedNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.tableView.reloadData()
        }

        _ = NotificationCenter.default.addObserver(
            forName: HistoryManager.itemRemovedNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.tableView.reloadData()
        }
    }

    deinit {
        if let obs = observation {
            NotificationCenter.default.removeObserver(obs)
        }
    }

    @objc private func tableViewDoubleClicked() {
        let row = tableView.clickedRow
        guard row >= 0 else { return }
        let items = HistoryManager.shared.items.reversed()
        guard row < items.count else { return }
        let item = items[row]
        PasteHelper.shared.paste(content: item.content)
    }

    func refreshTable() {
        tableView.reloadData()
    }
}

extension HistoryWindowController: NSTableViewDataSource, NSTableViewDelegate {
    func numberOfRows(in tableView: NSTableView) -> Int {
        HistoryManager.shared.items.count
    }

    func tableView(
        _ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int
    ) -> NSView? {
        let identifier = NSUserInterfaceItemIdentifier("HistoryCell")
        let view: NSTableCellView

        if let reused = tableView.makeView(
            withIdentifier: identifier, owner: nil) as? NSTableCellView
        {
            view = reused
        } else {
            view = NSTableCellView()
            view.identifier = identifier

            let textField = NSTextField()
            textField.isBordered = false
            textField.drawsBackground = false
            textField.isEditable = false
            textField.translatesAutoresizingMaskIntoConstraints = false
            textField.lineBreakMode = .byTruncatingTail
            textField.maximumNumberOfLines = 1
            view.addSubview(textField)
            NSLayoutConstraint.activate([
                textField.leadingAnchor.constraint(
                    equalTo: view.leadingAnchor, constant: 12),
                textField.trailingAnchor.constraint(
                    equalTo: view.trailingAnchor, constant: -12),
                textField.centerYAnchor.constraint(
                    equalTo: view.centerYAnchor),
            ])
            view.textField = textField
        }

        let items = HistoryManager.shared.items.reversed()
        guard row < items.count else { return view }
        let item = items[row]

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "HH:mm:ss"
        let timeStr = formatter.string(from: item.createdAt)

        let summary: String
        switch item.content {
        case .text(let string):
            let preview =
                string.count > 60
                ? String(string.prefix(60)) + "..." : string
            summary = "[文字] \(preview)  \(timeStr)"
        case .image:
            summary = "[图片] \(timeStr)"
        case .file(let urls):
            let names = urls.map { $0.lastPathComponent }.joined(separator: ", ")
            let preview =
                names.count > 50
                ? String(names.prefix(50)) + "..." : names
            summary = "[文件] \(preview)  \(timeStr)"
        }

        view.textField?.stringValue = summary
        return view
    }

    func tableView(_ tableView: NSTableView, heightOfRow row: Int) -> CGFloat {
        36
    }
}
