import AppKit
import Carbon.HIToolbox

struct Shortcut: Codable, Equatable {
    let code: UInt32
    let mods: UInt32
    let label: String

    init?(_ event: NSEvent) {
        let flags = event.modifierFlags
        guard !flags.intersection([.command, .option, .control]).isEmpty,
              let name = event.charactersIgnoringModifiers?.uppercased(), !name.isEmpty else { return nil }
        code = UInt32(event.keyCode)
        var mask: UInt32 = 0
        var title = ""
        for (flag, bit, symbol) in [(NSEvent.ModifierFlags.control, controlKey, "⌃"),
                                     (.option, optionKey, "⌥"), (.shift, shiftKey, "⇧"), (.command, cmdKey, "⌘")] {
            if flags.contains(flag) { mask |= UInt32(bit); title += symbol }
        }
        let special: [UInt16: String] = [36:"↩",48:"⇥",49:"Space",51:"⌫",123:"←",124:"→",125:"↓",126:"↑"]
        if let key = special[event.keyCode] { title += key }
        else if let scalar = name.unicodeScalars.first, (0xf704...0xf717).contains(scalar.value) {
            title += "F" + String(scalar.value - 0xf703)
        } else if name.rangeOfCharacter(from: .alphanumerics.union(.punctuationCharacters).union(.symbols)) != nil {
            title += name
        } else { return nil }
        mods = mask
        label = title
    }
}

final class Hotkeys {
    static let signature: OSType = 0x53584d54
    private var refs = [EventHotKeyRef]()
    private var handler: EventHandlerRef?
    var onPress: ((Int) -> Void)?
    init() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            var id = EventHotKeyID()
            guard let event, let context,
                  GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                    nil, MemoryLayout<EventHotKeyID>.size, nil, &id) == noErr,
                  id.signature == Hotkeys.signature, id.id < 3 else { return OSStatus(eventNotHandledErr) }
            Unmanaged<Hotkeys>.fromOpaque(context).takeUnretainedValue().onPress?(Int(id.id))
            return noErr
        }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), &handler)
    }
    func clear() {
        for ref in refs { UnregisterEventHotKey(ref) }
        refs.removeAll()
    }
    func apply(_ keys: [Shortcut?]) -> Bool {
        clear()
        guard handler != nil else { return false }
        for (index, key) in keys.enumerated() {
            guard let key else { continue }
            var ref: EventHotKeyRef?
            let id = EventHotKeyID(signature: Self.signature, id: UInt32(index))
            guard RegisterEventHotKey(key.code, key.mods, id, GetApplicationEventTarget(), 0, &ref) == noErr,
                  let ref else { clear(); return false }
            refs.append(ref)
        }
        return true
    }
    deinit {
        clear()
        if let handler { RemoveEventHandler(handler) }
    }
}
