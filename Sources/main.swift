import SwiftUI
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuItemValidation {
    let model = BenchModel()
    var window: NSWindow!
    func applicationDidFinishLaunching(_ note: Notification) {
        setupMenus()
        let content = NSHostingView(rootView: Dashboard(model:model))
        let desired = content.intrinsicContentSize
        let height = (desired.height > 500 && desired.height < 680) ? ceil(desired.height) : 569
        content.sizingOptions = []
        let rect = NSRect(x:0, y:0, width:800, height:height)
        content.frame = rect
        window = NSWindow(contentRect:rect, styleMask:[.titled,.closable,.miniaturizable,.fullSizeContentView],backing:.buffered,defer:false)
        window.title = "CloudBench"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.contentView = content
        window.setContentSize(rect.size)
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps:true)
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication) -> Bool { true }
    func applicationWillTerminate(_ note: Notification) { model.stop() }
    private func setupMenus() {
        let bar = NSMenu()
        let app = NSMenu(title:"CloudBench")
        bar.addItem(withTitle:"CloudBench",action:nil,keyEquivalent:"").submenu = app
        app.addItem(withTitle:"关于 CloudBench", action:#selector(NSApplication.orderFrontStandardAboutPanel(_:)),keyEquivalent:"")
        app.addItem(.separator())
        app.addItem(withTitle:"隐藏 CloudBench",action:#selector(NSApplication.hide(_:)),keyEquivalent:"h")
        app.addItem(withTitle:"退出 CloudBench",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        let test = NSMenu(title:"测试")
        bar.addItem(withTitle:"测试",action:nil,keyEquivalent:"").submenu = test
        func command(_ text:String,_ act:Selector,_ key:String) {
            let i=test.addItem(withTitle:text,action:act,keyEquivalent:key)
            i.target=self
        }
        command("开始测试",#selector(run), "r")
        command("停止测试",#selector(cancelOperation(_:)), ".")
        test.addItem(.separator())
        command("复制结果",#selector(copyScore), "c")
        command("历史记录",#selector(history),"y")
        command("测试说明",#selector(info),"i")
        let windowMenu = NSMenu(title:"窗口")
        bar.addItem(withTitle:"窗口",action:nil,keyEquivalent:"").submenu = windowMenu
        windowMenu.addItem(withTitle:"最小化",action:#selector(NSWindow.performMiniaturize(_:)),keyEquivalent:"m")
        windowMenu.addItem(withTitle:"关闭",action:#selector(NSWindow.performClose(_:)),keyEquivalent:"w")
        NSApp.mainMenu = bar
        NSApp.windowsMenu = windowMenu
    }
    @objc func run() { model.run() }
    @objc func cancelOperation(_ sender:Any?) {
        if model.running { model.stop() }
        else if model.infoOpen { model.infoOpen = false }
        else if model.historyOpen { model.historyOpen = false }
    }
    @objc func copyScore() { model.copyResult() }
    @objc func history() { model.historyOpen = true }
    @objc func info() { model.infoOpen.toggle() }
    func validateMenuItem(_ item:NSMenuItem) -> Bool {
        if model.historyOpen || model.error != nil { return false }
        if item.action == #selector(cancelOperation(_:)) { return model.running }
        if item.action == #selector(copyScore) { return !model.running && model.previous != nil }
        if item.action == #selector(info) { return true }
        return !model.running
    }
}
let app = NSApplication.shared
let delegate = AppDelegate()
app.setActivationPolicy(.regular)
app.delegate = delegate
app.run()
