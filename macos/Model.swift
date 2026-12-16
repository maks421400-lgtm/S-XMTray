import SwiftUI
import CoreBluetooth
import ServiceManagement

enum Page { case home, settings, eq, shortcuts, diagnostics }

final class Model: ObservableObject {
    private let worker = DispatchQueue(label: "S-XMTray.Bluetooth", qos: .userInitiated, autoreleaseFrequency:.workItem)
    private let device = XMDevice()
    private var timer: Timer?
    private var pending = false
    private var hasInput = false
    private var queued: (() -> Void)?
    private var sleeping = false
    private var monitor: Any?
    private let hotkeys = Hotkeys()
    private let defaults = UserDefaults.standard
    @Published var draft = [Int](repeating:0,count:6)
    @Published var selected = -1
    @Published var dirty = false
    @Published var page = Page.home
    @Published private(set) var data = [String: Any]()
    @Published private(set) var busy = false
    @Published var error = ""
    @Published var notice = ""
    @Published var recording: Int?
    @Published var keys: [Shortcut?] = [nil,nil,nil]
    @Published var enabled = false
    @Published var theme = UserDefaults.standard.integer(forKey: "theme") {
        didSet { defaults.set(theme, forKey: "theme"); onTheme?() }
    }
    @Published var language = UserDefaults.standard.integer(forKey: "language") {
        didSet { defaults.set(language, forKey: "language"); onState?() }
    }
    @Published var login = SMAppService.mainApp.status == .enabled
    var onTheme: (() -> Void)?
    var onState: (() -> Void)?
    var connected: Bool { data["online"] as? Bool == true }
    var mode: Int { data["mode"] as? Int ?? -1 }
    var ru: Bool { language == 1 || (language == 0 && Locale.preferredLanguages.first?.hasPrefix("ru") == true) }
    func t(_ ruText: String, _ en: String) -> String { ru ? ruText : en }
    var modes: [String] { [t("Шумодав","ANC"),t("Окружение","Ambient"),t("Выкл.","Off")] }
    let ids = [1,2,0]
    var status: String {
        if connected { return t("Подключено по Bluetooth","Connected via Bluetooth") }
        if CBManager.authorization == .denied || CBManager.authorization == .restricted {
            return t("Нет доступа к Bluetooth","Bluetooth access denied")
        }
        return busy ? t("Подключение…","Connecting…") : t("Нет связи с наушниками","Headphones disconnected")
    }
    var bands: [Int] { data["bands"] as? [Int] ?? Array(repeating: 0, count: 6) }
    var preset: Int { data["preset"] as? Int ?? -1 }
    var presets: [Int] { data["presets"] as? [Int] ?? [] }
    var available: Bool { connected && !busy }
    func start() {
        if let saved = defaults.data(forKey: "keys"), let stored = try? JSONDecoder().decode([Shortcut?].self, from: saved),
           stored.count == 3 { keys = stored }
        enabled = defaults.bool(forKey: "enabled")
        hotkeys.onPress = { [weak self] i in self?.setMode(i) }
        if enabled && !hotkeys.apply(keys) { enabled = false; notice = t("Сочетание занято","Shortcut unavailable") }
        device.onInput = { [weak self] in
            guard let self, !self.sleeping else { return }
            if self.pending { self.hasInput = true }
            else if self.connected { self.run("poll") }
        }
        run("connect")
    }
    func sleep(_ value: Bool) {
        sleeping = value
        timer?.invalidate()
        queued = nil
        run(value ? "close" : "connect")
    }
    private func scheduleRefresh() {
        timer?.invalidate()
        guard !sleeping else { return }
        let next = Timer(timeInterval:connected ? 60 : 15, repeats:false) { [weak self] _ in
            guard let self else { return }
            if self.pending { self.scheduleRefresh() }
            else { self.run(self.connected ? "refresh" : "connect") }
        }
        next.tolerance = 1
        RunLoop.main.add(next, forMode:.common)
        timer = next
    }
    func run(_ command: String, _ values: [Int] = [], done: (() -> Void)? = nil) {
        guard !sleeping || command == "close" else { return }
        if pending {
            queued = { [weak self] in self?.run(command,values,done:done) }
            return
        }
        pending = true
        if command != "poll" && command != "refresh" { busy = true; error = "" }
        if command == "connect" || command == "close" { data = [:]; onState?() }
        worker.async { [self] in
            let result = device.execute(command, values: values.map { NSNumber(value: $0) })
            DispatchQueue.main.async { [self] in
                pending = false
                if busy { busy = false }
                if !NSDictionary(dictionary: data).isEqual(to: result) { data = result; onState?() }
                if let failure = result["error"] as? String { error = failure }
                else if command != "poll" { error = ""; done?() }
                if !connected || command == "connect" || command == "refresh" { scheduleRefresh() }
                if let action = queued {
                    queued = nil
                    action()
                } else if hasInput {
                    hasInput = false
                    if connected && !sleeping { run("poll") }
                }
            }
        }
    }
    func setMode(_ i: Int) {
        guard available, mode != ids[i] else { return }
        run("mode", [ids[i]])
    }
    func setLogin(_ value: Bool) {
        do {
            if value { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
            notice = SMAppService.mainApp.status == .requiresApproval
                ? t("Разрешите автозапуск в настройках macOS","Approve in macOS Login Items") : ""
        } catch { notice = error.localizedDescription }
        login = SMAppService.mainApp.status == .enabled
    }
    func saveKeys(_ proposed: [Shortcut?], active: Bool) {
        stopRecording()
        let assigned = proposed.compactMap { $0 }
        if assigned.contains(where: { key in assigned.filter { $0.code == key.code && $0.mods == key.mods }.count > 1 }) {
            notice = t("Выберите разные сочетания","Choose distinct shortcuts")
            return
        }
        let use = active && proposed.contains { $0 != nil }
        if !hotkeys.apply(use ? proposed : []) {
            _ = hotkeys.apply(enabled ? keys : [])
            notice = t("Сочетание уже занято","Shortcut already in use")
            return
        }
        notice = ""
        keys = proposed
        enabled = use
        defaults.set(try? JSONEncoder().encode(keys), forKey: "keys")
        defaults.set(enabled, forKey: "enabled")
    }
    func stopRecording() {
        if let monitor { NSEvent.removeMonitor(monitor); self.monitor = nil }
        if recording != nil && enabled { _ = hotkeys.apply(keys) }
        recording = nil
    }
    func record(_ i: Int) {
        stopRecording()
        hotkeys.clear()
        recording = i
        notice = ""
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.recording != nil else { return event }
            if event.keyCode == 53 { self.stopRecording(); return nil }
            guard let key = Shortcut(event) else {
                self.notice = self.t("Добавьте ⌘, ⌥ или ⌃","Include ⌘, ⌥ or ⌃")
                return nil
            }
            var updated = self.keys
            updated[i] = key
            self.saveKeys(updated, active: self.enabled)
            return nil
        }
    }
}
