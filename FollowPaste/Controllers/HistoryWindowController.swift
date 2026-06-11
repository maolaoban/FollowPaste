import AppKit

class HistoryWindowController: NSWindowController {
    private var tableView: NSTableView!
    private var scrollView: NSScrollView!
    private var observation: NSObjectProtocol?

    init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 500),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "剪贴板历史记录"
        window.center()
        window.minSize = NSSize(width: 420, height: 200)
        window.maxSize = NSSize(width: 420, height: CGFloat.infinity)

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
        scrollView.automaticallyAdjustsContentInsets = false

        tableView = NSTableView()
        tableView.intercellSpacing = .zero
        tableView.style = .plain
        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("content"))
        column.width = scrollView.frame.width
        column.resizingMask = .autoresizingMask
        tableView.addTableColumn(column)
        tableView.headerView = nil
        tableView.dataSource = self
        tableView.delegate = self
        tableView.target = self
        tableView.action = #selector(tableViewRowClicked)
        tableView.doubleAction = #selector(tableViewDoubleClicked)
        tableView.rowSizeStyle = .custom
        tableView.columnAutoresizingStyle = .firstColumnOnlyAutoresizingStyle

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

    // MARK: - Actions

    @objc private func tableViewRowClicked() {
        let row = tableView.clickedRow
        guard row >= 0 else { return }
        let items = Array(HistoryManager.shared.items.reversed())
        guard row < items.count else { return }
        HistoryManager.shared.moveToLatest(id: items[row].id)
    }

    @objc private func tableViewDoubleClicked() {
        let row = tableView.clickedRow
        guard row >= 0 else { return }
        let items = Array(HistoryManager.shared.items.reversed())
        guard row < items.count else { return }
        PasteHelper.shared.paste(content: items[row].content)
    }

    func refreshTable() {
        tableView.reloadData()
    }
}

// MARK: - Custom Row View

final class HistoryRowView: NSTableRowView {
    override func drawSelection(in dirtyRect: NSRect) {
        let path = NSBezierPath(roundedRect: bounds.insetBy(dx: 4, dy: 1), xRadius: 6, yRadius: 6)
        NSColor.controlAccentColor.withAlphaComponent(0.15).setFill()
        path.fill()
    }

    override var isEmphasized: Bool {
        get { true }
        set {}
    }
}

// MARK: - Custom Cell View

final class HistoryCellView: NSTableCellView {
    let iconView: NSImageView = {
        let iv = NSImageView()
        iv.translatesAutoresizingMaskIntoConstraints = false
        iv.imageScaling = .scaleProportionallyDown
        return iv
    }()

    let titleField: NSTextField = {
        let tf = NSTextField()
        tf.isBordered = false
        tf.drawsBackground = false
        tf.isEditable = false
        tf.translatesAutoresizingMaskIntoConstraints = false
        tf.lineBreakMode = .byWordWrapping
        tf.maximumNumberOfLines = 0
        tf.font = .systemFont(ofSize: 13, weight: .medium)
        return tf
    }()

    let subtitleField: NSTextField = {
        let tf = NSTextField()
        tf.isBordered = false
        tf.drawsBackground = false
        tf.isEditable = false
        tf.translatesAutoresizingMaskIntoConstraints = false
        tf.lineBreakMode = .byTruncatingTail
        tf.maximumNumberOfLines = 1
        tf.font = .systemFont(ofSize: 11)
        tf.textColor = .secondaryLabelColor
        return tf
    }()

    override init(frame: NSRect) {
        super.init(frame: frame)
        addSubview(iconView)
        addSubview(titleField)
        addSubview(subtitleField)

        NSLayoutConstraint.activate([
            iconView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            iconView.topAnchor.constraint(equalTo: titleField.firstBaselineAnchor, constant: -18),
            iconView.widthAnchor.constraint(equalToConstant: 24),
            iconView.heightAnchor.constraint(equalToConstant: 24),

            titleField.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 10),
            titleField.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            titleField.topAnchor.constraint(equalTo: topAnchor, constant: 7),

            subtitleField.leadingAnchor.constraint(equalTo: titleField.leadingAnchor),
            subtitleField.trailingAnchor.constraint(equalTo: titleField.trailingAnchor),
            subtitleField.topAnchor.constraint(equalTo: titleField.bottomAnchor, constant: 2),
            subtitleField.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor, constant: -7),
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(with item: HistoryItem, width: CGFloat) {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "HH:mm:ss"
        let timeStr = formatter.string(from: item.createdAt)

        let textWidth = width - 66  // leading(16) + icon(24) + gap(10) + trailing(16)

        switch item.content {
        case .text(let string):
            iconView.image = NSImage(
                systemSymbolName: "text.alignleft",
                accessibilityDescription: "文字")
            iconView.contentTintColor = .systemBlue
            titleField.stringValue = string
            titleField.preferredMaxLayoutWidth = textWidth
            subtitleField.stringValue = "文字 · \(timeStr)"

        case .image(let nsImage):
            iconView.image = nsImage
            titleField.stringValue = "图片"
            subtitleField.stringValue = timeStr

        case .file(let urls):
            iconView.image = NSWorkspace.shared.icon(forFile: urls[0].path)
            iconView.contentTintColor = nil
            let names = urls.map { $0.lastPathComponent }.joined(separator: ", ")
            titleField.stringValue = names
            titleField.preferredMaxLayoutWidth = textWidth
            subtitleField.stringValue = urls.count == 1
                ? "文件 · \(timeStr)" : "\(urls.count) 个文件 · \(timeStr)"
        }
    }

    static func cellHeight(for item: HistoryItem, width: CGFloat) -> CGFloat {
        let textWidth = width - 66
        let titleFont = NSFont.systemFont(ofSize: 13, weight: .medium)
        let subFont = NSFont.systemFont(ofSize: 11)

        let titleStr: String
        switch item.content {
        case .text(let string):   titleStr = string
        case .image:              titleStr = "图片"
        case .file(let urls):     titleStr = urls.map { $0.lastPathComponent }.joined(separator: ", ")
        }

        let titleHeight = (titleStr as NSString).boundingRect(
            with: NSSize(width: textWidth, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: titleFont]
        ).height

        let subHeight = ("X" as NSString).boundingRect(
            with: NSSize(width: textWidth, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: subFont]
        ).height

        return max(titleHeight + subHeight + 16, 44)
    }
}

// MARK: - TableView DataSource & Delegate

extension HistoryWindowController: NSTableViewDataSource, NSTableViewDelegate {
    func numberOfRows(in tableView: NSTableView) -> Int {
        HistoryManager.shared.items.count
    }

    func tableView(
        _ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int
    ) -> NSView? {
        let identifier = NSUserInterfaceItemIdentifier("HistoryCell")
        let view: HistoryCellView

        if let reused = tableView.makeView(
            withIdentifier: identifier, owner: nil) as? HistoryCellView
        {
            view = reused
        } else {
            view = HistoryCellView()
            view.identifier = identifier
        }

        let items = Array(HistoryManager.shared.items.reversed())
        guard row < items.count else { return view }
        view.configure(with: items[row], width: tableView.bounds.width)
        return view
    }

    func tableView(_ tableView: NSTableView, heightOfRow row: Int) -> CGFloat {
        let items = Array(HistoryManager.shared.items.reversed())
        guard row < items.count else { return 44 }
        return HistoryCellView.cellHeight(for: items[row], width: tableView.bounds.width)
    }

    func tableView(_ tableView: NSTableView, rowViewForRow row: Int) -> NSTableRowView? {
        return HistoryRowView()
    }
}
