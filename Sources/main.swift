import Cocoa

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate

// 隐藏 Dock 图标
app.setActivationPolicy(.accessory)

app.run()
