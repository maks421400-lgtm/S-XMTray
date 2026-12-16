import SwiftUI
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private let model = Model()
    private let popup = NSPopover()
    private var item: NSStatusItem!
    func applicationDidFinishLaunching(_ notification: Notification) {
        item = NSStatusBar.system.statusItem(withLength:NSStatusItem.variableLength)
        guard let button = item.button else { NSApp.terminate(nil); return }
        button.image = NSImage(systemSymbolName:"headphones",accessibilityDescription:"S-XMTray")
        button.target = self
        button.action = #selector(toggle)
        button.sendAction(on:[.leftMouseUp,.rightMouseUp])
        popup.behavior = .transient
        popup.delegate = self
        let host = NSHostingController(rootView: Panel(model:model) { [weak self] in self?.popup.performClose(nil) })
        host.sizingOptions = [.preferredContentSize]
        popup.contentViewController = host
        model.onTheme = { [weak self] in self?.applyTheme() }
        applyTheme()
        model.onState = { [weak self] in self?.updateStatus() }
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(self,selector:#selector(sleep),name:NSWorkspace.willSleepNotification,object:nil)
        center.addObserver(self,selector:#selector(wake),name:NSWorkspace.didWakeNotification,object:nil)
        model.start()
        if CommandLine.arguments.contains("--panel") { show(.home) }
    }
    func updateStatus() {
        item.button?.toolTip = "S-XMTray · " + (model.ids.firstIndex(of:model.mode).map {model.modes[$0]} ?? model.status)
    }
    func applyTheme() {
        NSApp.appearance = model.theme == 1 ? NSAppearance(named:.aqua) : model.theme == 2 ? NSAppearance(named:.darkAqua) : nil
        popup.appearance = NSApp.appearance
    }
    @objc func sleep() { model.sleep(true) }
    @objc func wake() { model.sleep(false) }
    @objc func toggle() {
        if popup.isShown { popup.performClose(nil); return }
        show(NSApp.currentEvent?.type == .rightMouseUp ? .settings : .home)
    }
    func show(_ page: Page) {
        guard let button = item.button else { return }
        model.page = page
        NSApp.activate(ignoringOtherApps:true)
        popup.show(relativeTo:button.bounds,of:button,preferredEdge:.minY)
        popup.contentViewController?.view.window?.makeKey()
    }
    func popoverDidClose(_ notification: Notification) {
        model.stopRecording()
        model.page = .home
    }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool) -> Bool {
        if !popup.isShown { show(.home) }
        return true
    }
}
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
