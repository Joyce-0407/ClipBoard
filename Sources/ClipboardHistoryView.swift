import SwiftUI

struct ClipboardHistoryView: View {
    let items: [ClipboardItem]
    let onSelect: (ClipboardItem) -> Void
    @State private var searchText = ""
    @State private var hoveredId: UUID?

    private var filteredItems: [ClipboardItem] {
        if searchText.isEmpty { return items }
        return items.filter {
            $0.content.preview.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // 标题栏
            HStack {
                Image(systemName: "doc.on.clipboard.fill")
                    .foregroundColor(.accentColor)
                    .font(.system(size: 14, weight: .semibold))
                Text("剪贴板历史")
                    .font(.system(size: 14, weight: .semibold))
                Spacer()
                Text("⌥V")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.secondary.opacity(0.15))
                    .cornerRadius(4)
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 10)

            // 搜索框
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                    .font(.system(size: 12))
                TextField("搜索...", text: $searchText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                if !searchText.isEmpty {
                    Button(action: { searchText = "" }) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                            .font(.system(size: 12))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(Color(nsColor: .controlBackgroundColor))
            .cornerRadius(8)
            .padding(.horizontal, 12)
            .padding(.bottom, 8)

            Divider().padding(.horizontal, 12)

            // 列表
            if filteredItems.isEmpty {
                Spacer()
                VStack(spacing: 8) {
                    Image(systemName: items.isEmpty ? "clipboard" : "magnifyingglass")
                        .font(.system(size: 32))
                        .foregroundColor(.secondary.opacity(0.5))
                    Text(items.isEmpty ? "剪贴板是空的\n复制一些内容试试" : "没有匹配的结果")
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(Array(filteredItems.enumerated()), id: \.element.id) { index, item in
                            Button(action: {
                                logDebug("点击了第 \(index + 1) 条记录")
                                onSelect(item)
                            }) {
                                ClipboardRow(item: item, index: index, isHovered: hoveredId == item.id)
                            }
                            .buttonStyle(.plain)
                            .onHover { isHovered in
                                hoveredId = isHovered ? item.id : nil
                            }
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                }
            }

            // 底部提示
            if !items.isEmpty {
                Divider().padding(.horizontal, 12)
                HStack {
                    Text("\(items.count) 条记录")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                    Spacer()
                    Text("点击粘贴 · Esc 关闭")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
            }
        }
        .frame(width: 380, height: 460)
        .background(VisualEffectView())
        .cornerRadius(12)
    }
}

struct ClipboardRow: View {
    let item: ClipboardItem
    let index: Int
    let isHovered: Bool

    private var timeAgo: String {
        let interval = Date().timeIntervalSince(item.timestamp)
        if interval < 60 { return "刚刚" }
        if interval < 3600 { return "\(Int(interval / 60))分钟前" }
        if interval < 86400 { return "\(Int(interval / 3600))小时前" }
        return "\(Int(interval / 86400))天前"
    }

    var body: some View {
        HStack(spacing: 10) {
            // 序号
            Text("\(index + 1)")
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundColor(.secondary)
                .frame(width: 20)

            // 类型图标
            Image(systemName: item.isText ? "doc.text" : "photo")
                .font(.system(size: 12))
                .foregroundColor(item.isText ? .blue : .orange)
                .frame(width: 16)

            // 内容预览
            VStack(alignment: .leading, spacing: 4) {
                switch item.content {
                case .text(let string):
                    Text(string)
                        .font(.system(size: 13))
                        .lineLimit(2)
                        .truncationMode(.tail)
                case .image(let data):
                    if let nsImage = NSImage(data: data) {
                        Image(nsImage: nsImage)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(maxHeight: 80)
                            .cornerRadius(6)
                    } else {
                        Text("[图片无法预览]")
                            .font(.system(size: 13))
                            .foregroundColor(.secondary)
                    }
                }

                HStack(spacing: 6) {
                    Text(timeAgo)
                    if let app = item.appName {
                        Text("·")
                        Text(app)
                    }
                    if case .image(let data) = item.content {
                        Text("·")
                        Text(ByteCountFormatter.string(fromByteCount: Int64(data.count), countStyle: .file))
                    }
                }
                .font(.system(size: 10))
                .foregroundColor(.secondary)
            }

            Spacer()
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(isHovered ? Color.accentColor.opacity(0.12) : Color.clear)
        )
        .contentShape(Rectangle())
    }
}

// 毛玻璃背景
struct VisualEffectView: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}
