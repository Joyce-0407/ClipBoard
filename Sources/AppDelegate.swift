import Cocoa
import Carbon

func logDebug(_ msg: String) {
    let path = "/tmp/clipboard_debug.log"
    let line = "[\(Date())] \(msg)\n"
    if let handle = FileHandle(forWritingAtPath: path) {
        handle.seekToEndOfFile()
        handle.write(line.data(using: .utf8)!)
        handle.closeFile()
    } else {
        try? line.write(toFile: path, atomically: true, encoding: .utf8)
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    var statusItem: NSStatusItem!
    var clipboardManager = ClipboardManager()
    var hotKeyRef: EventHotKeyRef?

    func applicationDidFinishLaunching(_ notification: Notification) {
        logDebug("=== App 启动 ===")
        let trusted = AXIsProcessTrusted()
        logDebug("辅助功能权限: \(trusted)")
        if !trusted {
            AXIsProcessTrustedWithOptions(
                [kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true] as CFDictionary
            )
        }
        setupStatusBar()
        registerHotKey()
        clipboardManager.startMonitoring()
    }

    private func setupStatusBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "doc.on.clipboard", accessibilityDescription: "剪贴板")
            button.action = #selector(showMenu)
            button.target = self
        }
    }

    private func registerHotKey() {
        var hotKeyID = EventHotKeyID()
        hotKeyID.signature = OSType(0x434C4950)
        hotKeyID.id = 1

        let status = RegisterEventHotKey(
            UInt32(kVK_ANSI_V),
            UInt32(optionKey),
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )

        if status != noErr {
            logDebug("注册快捷键失败: \(status)")
            return
        }

        var eventSpec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { (_, event, _) -> OSStatus in
            let appDelegate = NSApplication.shared.delegate as! AppDelegate
            DispatchQueue.main.async {
                appDelegate.showMenu()
            }
            return noErr
        }, 1, &eventSpec, nil, nil)
    }

    // MARK: - 显示菜单
    @objc func showMenu() {
        let menu = NSMenu()
        menu.minimumWidth = 350

        // 标题
        let titleItem = NSMenuItem()
        titleItem.view = makeTitleView()
        menu.addItem(titleItem)
        menu.addItem(NSMenuItem.separator())

        let items = clipboardManager.history

        if items.isEmpty {
            let emptyItem = NSMenuItem()
            emptyItem.view = makeEmptyView()
            menu.addItem(emptyItem)
        } else {
            for (index, item) in items.enumerated() {
                let menuItem = NSMenuItem()
                menuItem.view = makeItemView(item: item, index: index)
                menuItem.representedObject = item
                menuItem.target = self
                menuItem.action = #selector(menuItemClicked(_:))
                menu.addItem(menuItem)

                if index < items.count - 1 {
                    menu.addItem(NSMenuItem.separator())
                }
            }
        }

        // 底部
        menu.addItem(NSMenuItem.separator())
        let footerItem = NSMenuItem()
        footerItem.view = makeFooterView(count: items.count)
        menu.addItem(footerItem)

        // 在鼠标位置显示菜单
        let mouseLocation = NSEvent.mouseLocation
        // 找到鼠标所在的屏幕
        let screen = NSScreen.screens.first { NSMouseInRect(mouseLocation, $0.frame, false) } ?? NSScreen.main
        if let screen = screen {
            let point = NSPoint(x: mouseLocation.x - 175, y: mouseLocation.y + 5)
            menu.popUp(positioning: nil, at: point, in: nil)
        }
    }

    // MARK: - 菜单项点击
    @objc func menuItemClicked(_ sender: NSMenuItem) {
        guard let item = sender.representedObject as? ClipboardItem else { return }
        logDebug("菜单项被点击")

        clipboardManager.skipNextChange = true

        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()

        switch item.content {
        case .text(let string):
            pasteboard.setString(string, forType: .string)
            logDebug("已写入文本: \(string.prefix(30))")
        case .image(let data):
            pasteboard.setData(data, forType: .png)
            logDebug("已写入图片")
        }

        // 菜单关闭后焦点自动回到之前的应用，直接粘贴
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            self.simulatePaste()
        }
    }

    private func simulatePaste() {
        let source = CGEventSource(stateID: .hidSystemState)
        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: 0x09, keyDown: true)
        keyDown?.flags = .maskCommand
        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: 0x09, keyDown: false)
        keyUp?.flags = .maskCommand
        keyDown?.post(tap: .cgSessionEventTap)
        keyUp?.post(tap: .cgSessionEventTap)
        logDebug("CGEvent 粘贴已发送")
    }

    // MARK: - 菜单视图构建
    private func makeTitleView() -> NSView {
        let view = NSView(frame: NSRect(x: 0, y: 0, width: 350, height: 30))

        let icon = NSImageView(frame: NSRect(x: 16, y: 6, width: 18, height: 18))
        icon.image = NSImage(systemSymbolName: "doc.on.clipboard.fill", accessibilityDescription: nil)
        icon.contentTintColor = .controlAccentColor
        view.addSubview(icon)

        let label = NSTextField(labelWithString: "剪贴板历史")
        label.font = .systemFont(ofSize: 13, weight: .semibold)
        label.frame = NSRect(x: 40, y: 6, width: 150, height: 18)
        view.addSubview(label)

        let shortcut = NSTextField(labelWithString: "⌥V")
        shortcut.font = .systemFont(ofSize: 11, weight: .medium)
        shortcut.textColor = .secondaryLabelColor
        shortcut.frame = NSRect(x: 300, y: 7, width: 35, height: 16)
        shortcut.alignment = .center
        shortcut.wantsLayer = true
        shortcut.layer?.backgroundColor = NSColor.secondaryLabelColor.withAlphaComponent(0.12).cgColor
        shortcut.layer?.cornerRadius = 3
        view.addSubview(shortcut)

        return view
    }

    private func makeEmptyView() -> NSView {
        let view = NSView(frame: NSRect(x: 0, y: 0, width: 350, height: 60))
        let label = NSTextField(labelWithString: "剪贴板是空的，复制一些内容试试")
        label.font = .systemFont(ofSize: 12)
        label.textColor = .secondaryLabelColor
        label.alignment = .center
        label.frame = NSRect(x: 0, y: 20, width: 350, height: 20)
        view.addSubview(label)
        return view
    }

    private func makeItemView(item: ClipboardItem, index: Int) -> ClipboardMenuItemView {
        return ClipboardMenuItemView(item: item, index: index)
    }

    private func makeFooterView(count: Int) -> NSView {
        let view = NSView(frame: NSRect(x: 0, y: 0, width: 350, height: 24))

        let countLabel = NSTextField(labelWithString: "\(count) 条记录")
        countLabel.font = .systemFont(ofSize: 10)
        countLabel.textColor = .tertiaryLabelColor
        countLabel.frame = NSRect(x: 16, y: 4, width: 100, height: 16)
        view.addSubview(countLabel)

        let hintLabel = NSTextField(labelWithString: "点击粘贴")
        hintLabel.font = .systemFont(ofSize: 10)
        hintLabel.textColor = .tertiaryLabelColor
        hintLabel.alignment = .right
        hintLabel.frame = NSRect(x: 200, y: 4, width: 134, height: 16)
        view.addSubview(hintLabel)

        return view
    }
}

// MARK: - 自定义菜单项视图
class ClipboardMenuItemView: NSView {
    private var trackingArea: NSTrackingArea?
    private var isHighlighted = false

    init(item: ClipboardItem, index: Int) {
        let height: CGFloat
        switch item.content {
        case .text: height = 50
        case .image: height = 90
        }
        super.init(frame: NSRect(x: 0, y: 0, width: 350, height: height))
        setupUI(item: item, index: index)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let area = trackingArea { removeTrackingArea(area) }
        trackingArea = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeAlways],
            owner: self, userInfo: nil
        )
        addTrackingArea(trackingArea!)
    }

    override func mouseEntered(with event: NSEvent) {
        isHighlighted = true
        needsDisplay = true
    }

    override func mouseExited(with event: NSEvent) {
        isHighlighted = false
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        // 触发菜单项的 action
        if let menuItem = enclosingMenuItem {
            guard let menu = menuItem.menu else { return }
            menu.cancelTracking()
            menuItem.target?.performSelector(onMainThread: menuItem.action!, with: menuItem, waitUntilDone: false)
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        if isHighlighted {
            NSColor.controlAccentColor.withAlphaComponent(0.15).setFill()
            let path = NSBezierPath(roundedRect: bounds.insetBy(dx: 4, dy: 1), xRadius: 6, yRadius: 6)
            path.fill()
        }
    }

    private func setupUI(item: ClipboardItem, index: Int) {
        // 序号
        let indexLabel = NSTextField(labelWithString: "\(index + 1)")
        indexLabel.font = .monospacedSystemFont(ofSize: 10, weight: .medium)
        indexLabel.textColor = .tertiaryLabelColor
        indexLabel.frame = NSRect(x: 12, y: (frame.height - 14) / 2, width: 18, height: 14)
        indexLabel.alignment = .center
        addSubview(indexLabel)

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
        let icon = NSImageView(frame: NSRect(x: 34, y: (frame.height - 14) / 2, width: 14, height: 14))
        icon.image = NSImage(systemSymbolName: iconName, accessibilityDescription: nil)
        icon.contentTintColor = iconColor
        addSubview(icon)

        // 时间
        let timeAgo = formatTimeAgo(item.timestamp)
        var meta = timeAgo
        if let app = item.appName { meta += " · \(app)" }

        let metaLabel = NSTextField(labelWithString: meta)
        metaLabel.font = .systemFont(ofSize: 10)
        metaLabel.textColor = .secondaryLabelColor

        switch item.content {
        case .text(let string):
            let textLabel = NSTextField(labelWithString: string.replacingOccurrences(of: "\n", with: " "))
            textLabel.font = .systemFont(ofSize: 12)
            textLabel.textColor = .labelColor
            textLabel.lineBreakMode = .byTruncatingTail
            textLabel.maximumNumberOfLines = 2
            textLabel.frame = NSRect(x: 56, y: 20, width: 278, height: 18)
            addSubview(textLabel)

            metaLabel.frame = NSRect(x: 56, y: 4, width: 278, height: 14)
            addSubview(metaLabel)

        case .image(let data):
            let imageView = NSImageView(frame: NSRect(x: 56, y: 18, width: 200, height: 56))
            imageView.image = NSImage(data: data)
            imageView.imageScaling = .scaleProportionallyUpOrDown
            imageView.wantsLayer = true
            imageView.layer?.cornerRadius = 4
            imageView.layer?.masksToBounds = true
            addSubview(imageView)

            metaLabel.frame = NSRect(x: 56, y: 2, width: 278, height: 14)
            addSubview(metaLabel)
        }
    }

    private func formatTimeAgo(_ date: Date) -> String {
        let interval = Date().timeIntervalSince(date)
        if interval < 60 { return "刚刚" }
        if interval < 3600 { return "\(Int(interval / 60))分钟前" }
        if interval < 86400 { return "\(Int(interval / 3600))小时前" }
        return "\(Int(interval / 86400))天前"
    }
}
