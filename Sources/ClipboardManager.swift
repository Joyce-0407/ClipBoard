import Cocoa

enum ClipboardContent {
    case text(String)
    case image(Data)

    var preview: String {
        switch self {
        case .text(let string):
            return string
        case .image:
            return "[图片]"
        }
    }
}

struct ClipboardItem: Identifiable {
    let id = UUID()
    let content: ClipboardContent
    let timestamp: Date
    let appName: String?

    var isText: Bool {
        if case .text = content { return true }
        return false
    }
}

class ClipboardManager: ObservableObject {
    @Published var history: [ClipboardItem] = []
    private var lastChangeCount: Int = 0
    private var timer: Timer?
    private let maxItems = 50
    var skipNextChange = false

    func startMonitoring() {
        lastChangeCount = NSPasteboard.general.changeCount
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.checkClipboard()
        }
    }

    private func checkClipboard() {
        let pasteboard = NSPasteboard.general
        let currentCount = pasteboard.changeCount

        guard currentCount != lastChangeCount else { return }
        lastChangeCount = currentCount

        // 粘贴操作触发的剪贴板变化，跳过
        if skipNextChange {
            skipNextChange = false
            return
        }

        let frontApp = NSWorkspace.shared.frontmostApplication?.localizedName

        // 尝试读取文本
        if let string = pasteboard.string(forType: .string), !string.isEmpty {
            // 避免重复
            if case .text(let last) = history.first?.content, last == string {
                return
            }
            let item = ClipboardItem(content: .text(string), timestamp: Date(), appName: frontApp)
            addItem(item)
            return
        }

        // 尝试读取图片
        if let data = pasteboard.data(forType: .png) ?? pasteboard.data(forType: .tiff) {
            let item = ClipboardItem(content: .image(data), timestamp: Date(), appName: frontApp)
            addItem(item)
        }
    }

    private func addItem(_ item: ClipboardItem) {
        DispatchQueue.main.async {
            self.history.insert(item, at: 0)
            if self.history.count > self.maxItems {
                self.history.removeLast()
            }
        }
    }

    func deleteItem(_ item: ClipboardItem) {
        history.removeAll { $0.id == item.id }
    }

    func clearAll() {
        history.removeAll()
    }
}
