import Cocoa

class ClipboardTableViewController: NSObject, NSTableViewDataSource, NSTableViewDelegate {
    var items: [ClipboardItem] = []
    var onSelect: ((ClipboardItem) -> Void)?

    // MARK: - DataSource
    func numberOfRows(in tableView: NSTableView) -> Int {
        return items.count
    }

    // MARK: - Delegate
    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let item = items[row]
        let cell = ClipboardCellView(item: item, index: row)
        return cell
    }

    func tableView(_ tableView: NSTableView, heightOfRow row: Int) -> CGFloat {
        let item = items[row]
        if case .image = item.content {
            return 100
        }
        return 56
    }

    func tableView(_ tableView: NSTableView, shouldSelectRow row: Int) -> Bool {
        let item = items[row]
        logDebug("NSTableView 选中第 \(row + 1) 行")
        onSelect?(item)
        return true
    }
}

// MARK: - 单元格视图
class ClipboardCellView: NSView {
    init(item: ClipboardItem, index: Int) {
        super.init(frame: .zero)
        setupUI(item: item, index: index)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    private func setupUI(item: ClipboardItem, index: Int) {
        // 序号
        let indexLabel = makeLabel("\(index + 1)", size: 10, color: .secondaryLabelColor)
        indexLabel.alignment = .center
        addSubview(indexLabel)
        indexLabel.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            indexLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            indexLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            indexLabel.widthAnchor.constraint(equalToConstant: 20),
        ])

        // 图标
        let iconName: String
        let iconColor: NSColor
        switch item.content {
        case .text:
            iconName = "doc.text"
            iconColor = .systemBlue
        case .image:
            iconName = "photo"
            iconColor = .systemOrange
        }
        let icon = NSImageView()
        icon.image = NSImage(systemSymbolName: iconName, accessibilityDescription: nil)
        icon.contentTintColor = iconColor
        icon.translatesAutoresizingMaskIntoConstraints = false
        addSubview(icon)
        NSLayoutConstraint.activate([
            icon.leadingAnchor.constraint(equalTo: indexLabel.trailingAnchor, constant: 8),
            icon.centerYAnchor.constraint(equalTo: centerYAnchor),
            icon.widthAnchor.constraint(equalToConstant: 16),
            icon.heightAnchor.constraint(equalToConstant: 16),
        ])

        // 时间
        let timeAgo = formatTimeAgo(item.timestamp)
        var metaText = timeAgo
        if let app = item.appName {
            metaText += " · \(app)"
        }
        let metaLabel = makeLabel(metaText, size: 10, color: .secondaryLabelColor)

        // 内容
        switch item.content {
        case .text(let string):
            let textLabel = makeLabel(string, size: 13, color: .labelColor)
            textLabel.lineBreakMode = .byTruncatingTail
            textLabel.maximumNumberOfLines = 2

            let stack = NSStackView(views: [textLabel, metaLabel])
            stack.orientation = .vertical
            stack.alignment = .leading
            stack.spacing = 2
            stack.translatesAutoresizingMaskIntoConstraints = false
            addSubview(stack)
            NSLayoutConstraint.activate([
                stack.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 10),
                stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
                stack.centerYAnchor.constraint(equalTo: centerYAnchor),
            ])

        case .image(let data):
            let imageView = NSImageView()
            imageView.image = NSImage(data: data)
            imageView.imageScaling = .scaleProportionallyUpOrDown
            imageView.translatesAutoresizingMaskIntoConstraints = false
            imageView.wantsLayer = true
            imageView.layer?.cornerRadius = 4

            let stack = NSStackView(views: [imageView, metaLabel])
            stack.orientation = .vertical
            stack.alignment = .leading
            stack.spacing = 4
            stack.translatesAutoresizingMaskIntoConstraints = false
            addSubview(stack)
            NSLayoutConstraint.activate([
                stack.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 10),
                stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
                stack.centerYAnchor.constraint(equalTo: centerYAnchor),
                imageView.heightAnchor.constraint(lessThanOrEqualToConstant: 70),
            ])
        }
    }

    private func makeLabel(_ text: String, size: CGFloat, color: NSColor) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.font = .systemFont(ofSize: size)
        label.textColor = color
        label.lineBreakMode = .byTruncatingTail
        return label
    }

    private func formatTimeAgo(_ date: Date) -> String {
        let interval = Date().timeIntervalSince(date)
        if interval < 60 { return "刚刚" }
        if interval < 3600 { return "\(Int(interval / 60))分钟前" }
        if interval < 86400 { return "\(Int(interval / 3600))小时前" }
        return "\(Int(interval / 86400))天前"
    }
}

// MARK: - 构建完整的剪贴板视图
func buildClipboardView(items: [ClipboardItem], onSelect: @escaping (ClipboardItem) -> Void) -> NSView {
    let container = NSView(frame: NSRect(x: 0, y: 0, width: 380, height: 460))

    let effectView = NSVisualEffectView(frame: container.bounds)
    effectView.material = .hudWindow
    effectView.blendingMode = .behindWindow
    effectView.state = .active
    effectView.autoresizingMask = [.width, .height]
    effectView.wantsLayer = true
    effectView.layer?.cornerRadius = 12
    container.addSubview(effectView)

    // 标题
    let titleIcon = NSImageView()
    titleIcon.image = NSImage(systemSymbolName: "doc.on.clipboard.fill", accessibilityDescription: nil)
    titleIcon.contentTintColor = .controlAccentColor
    let titleLabel = NSTextField(labelWithString: "剪贴板历史")
    titleLabel.font = .systemFont(ofSize: 14, weight: .semibold)
    let shortcutLabel = NSTextField(labelWithString: "⌥V")
    shortcutLabel.font = .systemFont(ofSize: 11, weight: .medium)
    shortcutLabel.textColor = .secondaryLabelColor
    shortcutLabel.wantsLayer = true
    shortcutLabel.layer?.backgroundColor = NSColor.secondaryLabelColor.withAlphaComponent(0.15).cgColor
    shortcutLabel.layer?.cornerRadius = 4

    let titleBar = NSStackView(views: [titleIcon, titleLabel])
    titleBar.spacing = 6
    titleBar.translatesAutoresizingMaskIntoConstraints = false
    effectView.addSubview(titleBar)
    shortcutLabel.translatesAutoresizingMaskIntoConstraints = false
    effectView.addSubview(shortcutLabel)

    // 分割线
    let divider = NSBox()
    divider.boxType = .separator
    divider.translatesAutoresizingMaskIntoConstraints = false
    effectView.addSubview(divider)

    // 表格
    let scrollView = NSScrollView()
    scrollView.translatesAutoresizingMaskIntoConstraints = false
    scrollView.hasVerticalScroller = true
    scrollView.drawsBackground = false
    scrollView.autohidesScrollers = true

    let tableView = NSTableView()
    tableView.backgroundColor = .clear
    tableView.headerView = nil
    tableView.gridStyleMask = []
    tableView.intercellSpacing = NSSize(width: 0, height: 2)
    tableView.selectionHighlightStyle = .regular
    tableView.style = .plain

    let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("content"))
    column.width = 360
    tableView.addTableColumn(column)

    let controller = ClipboardTableViewController()
    controller.items = items
    controller.onSelect = onSelect
    tableView.dataSource = controller
    tableView.delegate = controller

    scrollView.documentView = tableView
    effectView.addSubview(scrollView)

    // 底部信息
    let countLabel = NSTextField(labelWithString: "\(items.count) 条记录")
    countLabel.font = .systemFont(ofSize: 11)
    countLabel.textColor = .secondaryLabelColor
    let hintLabel = NSTextField(labelWithString: "点击粘贴 · Esc 关闭")
    hintLabel.font = .systemFont(ofSize: 11)
    hintLabel.textColor = .secondaryLabelColor

    let divider2 = NSBox()
    divider2.boxType = .separator
    divider2.translatesAutoresizingMaskIntoConstraints = false
    effectView.addSubview(divider2)

    countLabel.translatesAutoresizingMaskIntoConstraints = false
    hintLabel.translatesAutoresizingMaskIntoConstraints = false
    effectView.addSubview(countLabel)
    effectView.addSubview(hintLabel)

    // 布局
    NSLayoutConstraint.activate([
        titleBar.topAnchor.constraint(equalTo: effectView.topAnchor, constant: 14),
        titleBar.leadingAnchor.constraint(equalTo: effectView.leadingAnchor, constant: 16),
        shortcutLabel.centerYAnchor.constraint(equalTo: titleBar.centerYAnchor),
        shortcutLabel.trailingAnchor.constraint(equalTo: effectView.trailingAnchor, constant: -16),

        divider.topAnchor.constraint(equalTo: titleBar.bottomAnchor, constant: 10),
        divider.leadingAnchor.constraint(equalTo: effectView.leadingAnchor, constant: 12),
        divider.trailingAnchor.constraint(equalTo: effectView.trailingAnchor, constant: -12),

        scrollView.topAnchor.constraint(equalTo: divider.bottomAnchor, constant: 4),
        scrollView.leadingAnchor.constraint(equalTo: effectView.leadingAnchor, constant: 8),
        scrollView.trailingAnchor.constraint(equalTo: effectView.trailingAnchor, constant: -8),
        scrollView.bottomAnchor.constraint(equalTo: divider2.topAnchor, constant: -4),

        divider2.leadingAnchor.constraint(equalTo: effectView.leadingAnchor, constant: 12),
        divider2.trailingAnchor.constraint(equalTo: effectView.trailingAnchor, constant: -12),
        divider2.bottomAnchor.constraint(equalTo: countLabel.topAnchor, constant: -8),

        countLabel.leadingAnchor.constraint(equalTo: effectView.leadingAnchor, constant: 16),
        countLabel.bottomAnchor.constraint(equalTo: effectView.bottomAnchor, constant: -8),
        hintLabel.trailingAnchor.constraint(equalTo: effectView.trailingAnchor, constant: -16),
        hintLabel.bottomAnchor.constraint(equalTo: effectView.bottomAnchor, constant: -8),
    ])

    // 持有 controller 防止被释放
    objc_setAssociatedObject(container, "controller", controller, .OBJC_ASSOCIATION_RETAIN)

    return container
}
