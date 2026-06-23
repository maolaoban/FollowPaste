import AppKit

class HistoryWindowController: NSWindowController {
    private var tableView: NSTableView!
    private var scrollView: NSScrollView!
    private var searchField: NSSearchField!
    private var emptyStateView: NSView!
    private var observation: NSObjectProtocol?
    private var filteredItems: [HistoryItem] = []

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
        setupUI()
        observeHistoryChanges()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI() {
        guard let contentView = window?.contentView else { return }

        setupSearchField(in: contentView)
        setupScrollView(in: contentView)
        setupEmptyState(in: contentView)
        updateEmptyState()
    }

    private func setupSearchField(in contentView: NSView) {
        searchField = NSSearchField(frame: NSRect(x: 0, y: 0, width: contentView.bounds.width, height: 32))
        searchField.translatesAutoresizingMaskIntoConstraints = false
        searchField.placeholderString = "搜索剪贴板内容..."
        searchField.target = self
        searchField.action = #selector(searchFieldChanged)
        contentView.addSubview(searchField)

        NSLayoutConstraint.activate([
            searchField.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 8),
            searchField.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 12),
            searchField.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -12),
            searchField.heightAnchor.constraint(equalToConstant: 32),
        ])
    }

    private func setupScrollView(in contentView: NSView) {
        scrollView = NSScrollView(frame: contentView.bounds)
        scrollView.hasVerticalScroller = true
        scrollView.autoresizingMask = [.width, .height]
        scrollView.borderType = .noBorder
        scrollView.automaticallyAdjustsContentInsets = false

        tableView = NSTableView()
        tableView.intercellSpacing = NSSize(width: 0, height: 1)
        tableView.style = .plain
        tableView.usesAlternatingRowBackgroundColors = false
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
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(scrollView)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: searchField.bottomAnchor, constant: 8),
            scrollView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
        ])
    }

    private func setupEmptyState(in contentView: NSView) {
        emptyStateView = NSView(frame: contentView.bounds)
        emptyStateView.translatesAutoresizingMaskIntoConstraints = false
        emptyStateView.isHidden = true

        let imageView = NSImageView()
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.image = NSImage(systemSymbolName: "doc.on.clipboard", accessibilityDescription: nil)
        imageView.contentTintColor = .tertiaryLabelColor
        imageView.imageScaling = .scaleProportionallyDown

        let titleLabel = NSTextField()
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.isBordered = false
        titleLabel.drawsBackground = false
        titleLabel.isEditable = false
        titleLabel.isSelectable = false
        titleLabel.alignment = .center
        titleLabel.font = .systemFont(ofSize: 14, weight: .medium)
        titleLabel.textColor = .secondaryLabelColor
        titleLabel.stringValue = "暂无剪贴板记录"

        let subtitleLabel = NSTextField()
        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false
        subtitleLabel.isBordered = false
        subtitleLabel.drawsBackground = false
        subtitleLabel.isEditable = false
        subtitleLabel.isSelectable = false
        subtitleLabel.alignment = .center
        subtitleLabel.font = .systemFont(ofSize: 12)
        subtitleLabel.textColor = .tertiaryLabelColor
        subtitleLabel.stringValue = "复制内容后将显示在此处"

        emptyStateView.addSubview(imageView)
        emptyStateView.addSubview(titleLabel)
        emptyStateView.addSubview(subtitleLabel)
        contentView.addSubview(emptyStateView)

        NSLayoutConstraint.activate([
            emptyStateView.topAnchor.constraint(equalTo: searchField.bottomAnchor, constant: 8),
            emptyStateView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            emptyStateView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            emptyStateView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),

            imageView.centerXAnchor.constraint(equalTo: emptyStateView.centerXAnchor),
            imageView.centerYAnchor.constraint(equalTo: emptyStateView.centerYAnchor, constant: -30),
            imageView.widthAnchor.constraint(equalToConstant: 48),
            imageView.heightAnchor.constraint(equalToConstant: 48),

            titleLabel.topAnchor.constraint(equalTo: imageView.bottomAnchor, constant: 12),
            titleLabel.centerXAnchor.constraint(equalTo: emptyStateView.centerXAnchor),

            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 4),
            subtitleLabel.centerXAnchor.constraint(equalTo: emptyStateView.centerXAnchor),
        ])
    }

    private func updateEmptyState() {
        let isEmpty = currentItems.isEmpty
        emptyStateView?.isHidden = !isEmpty
        scrollView?.isHidden = isEmpty
    }

    private var currentItems: [HistoryItem] {
        let items = Array(HistoryManager.shared.items.reversed())
        guard let searchText = searchField?.stringValue, !searchText.isEmpty else {
            return items
        }
        return items.filter { item in
            switch item.content {
            case .text(let string):
                return string.localizedCaseInsensitiveContains(searchText)
            case .image:
                return "图片".localizedCaseInsensitiveContains(searchText)
            case .file(let urls):
                let names = urls.map { $0.lastPathComponent }.joined(separator: ", ")
                return names.localizedCaseInsensitiveContains(searchText)
            }
        }
    }

    private func observeHistoryChanges() {
        observation = NotificationCenter.default.addObserver(
            forName: HistoryManager.itemAddedNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.refreshTable()
        }

        _ = NotificationCenter.default.addObserver(
            forName: HistoryManager.itemRemovedNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.refreshTable()
        }
    }

    deinit {
        if let obs = observation {
            NotificationCenter.default.removeObserver(obs)
        }
    }

    // MARK: - Actions

    @objc private func searchFieldChanged() {
        refreshTable()
    }

    @objc private func tableViewRowClicked() {
        let row = tableView.clickedRow
        guard row >= 0 else { return }
        let items = currentItems
        guard row < items.count else { return }
        HistoryManager.shared.moveToLatest(id: items[row].id)
    }

    @objc private func tableViewDoubleClicked() {
        let row = tableView.clickedRow
        guard row >= 0 else { return }
        let items = currentItems
        guard row < items.count else { return }
        PasteHelper.shared.paste(content: items[row].content)
    }

    func refreshTable() {
        tableView.reloadData()
        updateEmptyState()
    }

    // MARK: - Keyboard Navigation

    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 125: // Down arrow
            selectRow(relativeTo: 1)
        case 126: // Up arrow
            selectRow(relativeTo: -1)
        case 36: // Return
            pasteSelectedRow()
        case 51: // Delete
            deleteSelectedRow()
        default:
            super.keyDown(with: event)
        }
    }

    private func selectRow(relativeTo offset: Int) {
        let currentRow = tableView.selectedRow
        let newRow = max(0, min(currentRow + offset, currentItems.count - 1))
        tableView.selectRowIndexes(IndexSet(integer: newRow), byExtendingSelection: false)
        tableView.scrollRowToVisible(newRow)
    }

    private func pasteSelectedRow() {
        let row = tableView.selectedRow
        guard row >= 0 else { return }
        let items = currentItems
        guard row < items.count else { return }
        PasteHelper.shared.paste(content: items[row].content)
    }

    private func deleteSelectedRow() {
        let row = tableView.selectedRow
        guard row >= 0 else { return }
        let items = currentItems
        guard row < items.count else { return }
        HistoryManager.shared.remove(items[row].id)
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

    override func drawSeparator(in dirtyRect: NSRect) {
        let separatorColor = NSColor.separatorColor.withAlphaComponent(0.3)
        separatorColor.setStroke()
        let path = NSBezierPath()
        path.move(to: NSPoint(x: 56, y: 0))
        path.line(to: NSPoint(x: bounds.width, y: 0))
        path.lineWidth = 0.5
        path.stroke()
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

    private var separatorLayer: CALayer?

    override init(frame: NSRect) {
        super.init(frame: frame)
        addSubview(iconView)
        addSubview(titleField)
        addSubview(subtitleField)

        NSLayoutConstraint.activate([
            iconView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            iconView.topAnchor.constraint(equalTo: titleField.topAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 28),
            iconView.heightAnchor.constraint(equalToConstant: 28),

            titleField.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 12),
            titleField.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            titleField.topAnchor.constraint(equalTo: topAnchor, constant: 8),

            subtitleField.leadingAnchor.constraint(equalTo: titleField.leadingAnchor),
            subtitleField.trailingAnchor.constraint(equalTo: titleField.trailingAnchor),
            subtitleField.topAnchor.constraint(equalTo: titleField.bottomAnchor, constant: 2),
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layout() {
        super.layout()
        separatorLayer?.frame = NSRect(
            x: 56, y: 0,
            width: bounds.width - 56, height: 0.5
        )
    }

    func configure(with item: HistoryItem, width: CGFloat) {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "HH:mm:ss"
        let timeStr = formatter.string(from: item.createdAt)

        let textWidth = width - 72  // leading(16) + icon(28) + gap(12) + trailing(16)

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
            iconView.contentTintColor = nil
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

        if separatorLayer == nil {
            let sep = CALayer()
            sep.backgroundColor = NSColor.separatorColor.withAlphaComponent(0.5).cgColor
            layer?.addSublayer(sep)
            separatorLayer = sep
        }
    }

    static func cellHeight(for item: HistoryItem, width: CGFloat) -> CGFloat {
        let textWidth = width - 72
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

        return ceil(titleHeight + subHeight + 12)
    }
}

// MARK: - TableView DataSource & Delegate

extension HistoryWindowController: NSTableViewDataSource, NSTableViewDelegate {
    func numberOfRows(in tableView: NSTableView) -> Int {
        currentItems.count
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

        let items = currentItems
        guard row < items.count else { return view }
        view.configure(with: items[row], width: tableView.bounds.width)
        return view
    }

    func tableView(_ tableView: NSTableView, heightOfRow row: Int) -> CGFloat {
        let items = currentItems
        guard row < items.count else { return 48 }
        return HistoryCellView.cellHeight(for: items[row], width: tableView.bounds.width)
    }

    func tableView(_ tableView: NSTableView, rowViewForRow row: Int) -> NSTableRowView? {
        return HistoryRowView()
    }
}
