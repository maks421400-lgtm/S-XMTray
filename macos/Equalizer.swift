import SwiftUI

struct Equalizer: View {
    @ObservedObject var model: Model
    private let names = ["Clear Bass","400 Hz","1 kHz","2.5 kHz","6.3 kHz","16 kHz"]
    private var custom: Bool { (160...162).contains(model.selected) && model.selected == model.preset }
    private func name(_ id:Int) -> String {
        if id == 0 { return model.t("Выключен","Off") }
        if (16...23).contains(id) {
            let titles = model.ru ? ["Яркий","Энергичный","Мягкий","Расслабленный","Вокал","Высокие частоты","Низкие частоты","Речь"] :
                ["Bright","Excited","Mellow","Relaxed","Vocal","Treble boost","Bass boost","Speech"]
            return titles[id-16]
        }
        if (160...162).contains(id) { return id == 160 ? "Custom" : "Custom \(id-160)" }
        return model.t("Пресет ","Preset ") + String(id)
    }
    private func reset() { model.selected = model.preset; model.draft = model.bands; model.dirty = false }
    var body: some View {
        VStack(spacing:14) {
            if model.presets.isEmpty {
                Text(model.t("Эквалайзер недоступен","Equalizer unavailable"))
            } else {
                Picker(model.t("Пресет","Preset"),selection:Binding(get:{model.selected == -1 ? model.preset : model.selected}, set:{
                    model.selected = $0; model.dirty = false; model.draft = model.bands
                })) {
                    ForEach(model.presets,id:\.self) { Text(name($0)).tag($0) }
                }
                ForEach(0..<6) { i in
                    HStack {
                        Text(names[i]).frame(width:68,alignment:.leading)
                        Slider(value:Binding(get:{Double(model.draft[i])},set:{model.draft[i] = Int($0.rounded()); model.dirty = true}),
                               in:-10...10,step:1).accessibilityLabel(names[i])
                        Text(model.draft[i] > 0 ? "+\(model.draft[i])" : String(model.draft[i])).monospacedDigit().frame(width:29,alignment:.trailing)
                    }.disabled(!custom)
                }
                if !custom {
                    Text(model.t("Для настройки полос примените один из пресетов Custom.",
                                 "Apply a Custom preset to edit the bands.")).font(.caption).foregroundStyle(.secondary)
                }
                HStack {
                    Button(model.t("Сбросить","Reset")) { model.draft = Array(repeating:0,count:6); model.dirty = true }.disabled(!custom)
                    Spacer()
                    Button(model.t("Применить","Apply")) {
                        if model.selected != model.preset { model.run("preset",[model.selected],done:reset) }
                        else if custom { model.run("bands",[model.selected]+model.draft,done:reset) }
                    }.buttonStyle(.borderedProminent).disabled(model.selected == model.preset && !model.dirty)
                }
            }
        }.disabled(!model.available).onAppear(perform:reset)
            .onChange(of:model.preset) { _ in reset() }
            .onChange(of:model.bands) { _ in if !model.dirty { model.draft = model.bands } }
    }
}
