import SwiftUI
import ServiceManagement

struct Panel: View {
    @ObservedObject var model: Model
    @Environment(\.colorScheme) var scheme
    var close: () -> Void
    private var t: (String,String) -> String { model.t }
    private var tint: Color { Color(red: 0.16, green: 0.43, blue: 0.97) }
    private var surface: Color { Color.primary.opacity(scheme == .dark ? 0.09 : 0.055) }
    private var title: String {
        switch model.page {
        case .home: return "Sony WF-1000XM5"
        case .settings: return t("Настройки","Settings")
        case .shortcuts: return t("Горячие клавиши","Hotkeys")
        case .eq: return t("Эквалайзер","Equalizer")
        case .diagnostics: return t("Диагностика","Diagnostics")
        }
    }
    private func go(_ page: Page) {
        model.stopRecording()
        model.notice = ""
        model.page = page
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack(spacing: 10) {
                if model.page == .home {
                    Image(systemName: "headphones").font(.system(size: 21,weight:.medium))
                } else {
                    Button { go(model.page == .settings ? .home : .settings) } label: {
                        Image(systemName:"chevron.left").frame(width:22,height:26).contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityLabel(t("Назад","Back"))
                }
                Text(title).font(.system(size:16,weight:.semibold))
                Spacer()
                if model.busy { ProgressView().controlSize(.small) }
                Button(action: close) { Image(systemName:"xmark.circle.fill").font(.system(size:16)).foregroundStyle(.secondary) }
                    .buttonStyle(.plain).accessibilityLabel(t("Закрыть","Close"))
            }
            switch model.page {
            case .home: home
            case .settings: settings
            case .shortcuts: shortcuts
            case .diagnostics: diagnostics
            case .eq: Equalizer(model:model)
            }
            if !model.notice.isEmpty { Text(model.notice).foregroundStyle(.orange).font(.caption) }
            if !model.error.isEmpty && model.page != .diagnostics {
                Button { go(.diagnostics) } label: {
                    Label(model.connected ? t("Не удалось применить. Подробнее","Could not apply. Details") :
                            t("Проверить подключение","Check connection"), systemImage:"exclamationmark.circle")
                }.buttonStyle(.link)
            }
        }
        .padding(18).frame(width:346,alignment:.leading).fixedSize(horizontal:false,vertical:true)
        .tint(tint)
        .background(Color(nsColor:.windowBackgroundColor))
    }
    private func section(_ text: String) -> some View {
        Text(text.uppercased()).font(.system(size:10,weight:.semibold)).tracking(0.65).foregroundStyle(.secondary)
    }
    private var connection: some View {
        HStack(spacing:6) {
            Circle().fill(model.connected ? Color.green : .secondary).frame(width:7,height:7)
            Text(model.status).font(.callout).foregroundStyle(.secondary)
        }
    }
    private var home: some View {
        Group {
            connection.padding(.top,-6)
            HStack(spacing:5) {
                battery("left", t("Левый","Left"),"earbud.left")
                battery("right", t("Правый","Right"),"earbud.right")
                battery("case", t("Кейс","Case"),"airpods.chargingcase.fill")
            }.padding(.vertical,4)
            Divider()
            VStack(alignment:.leading,spacing:9) {
                section(t("Управление шумом","Noise control"))
                HStack(spacing:2) {
                    ForEach(0..<3) { i in
                        let selected = model.mode == model.ids[i]
                        Button { model.setMode(i) } label: {
                            Text(model.modes[i]).font(.system(size:13,weight:.medium))
                                .frame(maxWidth:.infinity,minHeight:32)
                                .foregroundStyle(selected ? .white : Color.primary)
                                .background(selected ? tint : Color.clear,in:RoundedRectangle(cornerRadius:7))
                                .contentShape(Rectangle())
                        }.buttonStyle(.plain).disabled(!model.available)
                          .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }.padding(3).background(surface,in:RoundedRectangle(cornerRadius:10))
            }
            Divider()
            HStack {
                Button { go(.settings) } label: { Label(t("Настройки","Settings"),systemImage:"gearshape") }
                Spacer()
                Button { NSApp.terminate(nil) } label: { Image(systemName:"power").frame(width:24) }
                    .help(t("Выйти из S-XMTray","Quit S-XMTray")).accessibilityLabel(t("Выход","Quit"))
            }.buttonStyle(.plain).foregroundStyle(.secondary)
        }
    }
    private func battery(_ key:String,_ name:String,_ symbol:String) -> some View {
        let value = model.data[key] as? Int
        return VStack(spacing:5) {
            HStack(spacing:5) {
                Image(systemName:symbol).foregroundStyle(.secondary)
                Text(value.map { "\($0)%" } ?? "—").font(.system(size:15,weight:.semibold)).monospacedDigit()
            }
            Text(name).font(.caption).foregroundStyle(.secondary)
        }.frame(maxWidth:.infinity).help(key == "case" ? t("Последние данные от наушников","Last reported by the earbuds") : name)
    }
    private func row(_ label:String,_ symbol:String,_ page:Page) -> some View {
        Button { go(page) } label: {
            HStack {
                Image(systemName:symbol).frame(width:18).foregroundStyle(.secondary)
                Text(label)
                Spacer()
                Image(systemName:"chevron.right").font(.caption).foregroundStyle(.secondary)
            }.padding(.horizontal,10).frame(height:34).background(surface,in:RoundedRectangle(cornerRadius:8))
        }.buttonStyle(.plain)
    }
    private func toggleRow(_ label:String,_ binding:Binding<Bool>) -> some View {
        HStack {
            Text(label)
            Spacer()
            Toggle(label,isOn:binding).labelsHidden().toggleStyle(.switch).controlSize(.small)
        }
    }
    private func feature(_ key:String,_ label:String) -> some View {
        toggleRow(label,Binding(get:{ model.data[key] as? Bool ?? false },set:{ model.run(key,[$0 ? 1 : 0]) }))
            .disabled(!model.available || model.data[key] == nil)
    }
    private var settings: some View {
        Group {
            feature("speak","Speak-to-Chat")
            feature("sidetone",t("Свой голос при звонках","Hear my voice during calls"))
            VStack(spacing:6) {
                row(t("Эквалайзер и Clear Bass","Equalizer and Clear Bass"),"slider.vertical.3",.eq)
                    .disabled(!model.available || model.presets.isEmpty)
                row(t("Горячие клавиши","Hotkeys"),"keyboard",.shortcuts)
            }
            Divider()
            HStack {
                Text(t("Тема","Theme")).frame(width:68,alignment:.leading)
                Picker(t("Тема","Theme"), selection:$model.theme) {
                Text(t("Авто","Auto")).tag(0)
                Text(t("Светлая","Light")).tag(1)
                Text(t("Тёмная","Dark")).tag(2)
                }.labelsHidden().pickerStyle(.segmented)
            }
            HStack {
                Text(t("Язык","Language")).frame(width:68,alignment:.leading)
                Picker(t("Язык","Language"), selection:$model.language) {
                Text(t("Авто","Auto")).tag(0)
                Text("Русский").tag(1)
                Text("English").tag(2)
                }.labelsHidden().pickerStyle(.segmented)
            }
            toggleRow(t("Запускать при входе","Open at login"),Binding(get:{model.login},set:model.setLogin))

            row(t("Диагностика","Diagnostics"),"info.circle",.diagnostics)
            HStack {
                reconnect
                Spacer()
                Button(t("Выход","Quit")) { NSApp.terminate(nil) }
            }
        }
    }
    private var reconnect: some View {
        Button(t("Переподключить","Reconnect")) { model.run("connect") }.disabled(model.busy)
    }
    private var diagnostics: some View {
        Group {
            Text("S-XMTray 0.6.0  ·  Apple Silicon").font(.headline)
            connection
            if let fw = model.data["firmware"] as? String, !fw.isEmpty {
                Text(t("Прошивка","Firmware") + "  " + fw)
            }
            if !model.connected {
                Text(t("Подключите WF-1000XM5 в настройках Bluetooth. Проверьте доступ приложения к Bluetooth в разделе «Конфиденциальность и безопасность». При необходимости закройте Sound Connect на телефоне.",
                       "Connect WF-1000XM5 in Bluetooth settings. Allow S-XMTray under Privacy & Security → Bluetooth. If needed, close Sound Connect on your phone."))
                    .font(.callout).foregroundStyle(.secondary)
            }
            ForEach([model.error,model.data["warning"] as? String ?? ""].filter { !$0.isEmpty }, id:\.self) {
                Text($0).font(.caption).textSelection(.enabled)
            }
            reconnect
            Divider()
            Link("GitHub · maks421400-lgtm/S-XMTray",destination:URL(string:"https://github.com/maks421400-lgtm/S-XMTray")!)
            Text(t("Независимый проект, не связанный с Sony.","Independent project, not affiliated with Sony.")).font(.caption).foregroundStyle(.secondary)
        }
    }
    private var shortcuts: some View {
        Group {
            toggleRow(t("Включить сочетания","Enable hotkeys"),Binding(get:{model.enabled},set:{model.saveKeys(model.keys, active:$0)}))
                .disabled(model.keys.allSatisfy{$0 == nil})
            ForEach(0..<3) { i in
                HStack {
                    Text(model.modes[i])
                    Spacer()
                    Button(model.recording == i ? t("Нажмите клавиши","Press shortcut") :
                            model.keys[i]?.label ?? t("Назначить","Record")) { model.record(i) }
                    Button { var keys = model.keys; keys[i] = nil; model.saveKeys(keys,active:model.enabled) } label: {
                        Image(systemName:"delete.left")
                    }.disabled(model.keys[i] == nil).accessibilityLabel(t("Очистить","Clear"))
                }
            }
            Text(t("Добавьте к клавише ⌘, ⌥ или ⌃. Esc отменяет запись. Сочетания сохраняются сразу.",
                   "Include ⌘, ⌥ or ⌃. Esc cancels recording. Changes are saved immediately."))
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}
