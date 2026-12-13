import Carbon.HIToolbox
import KeyboardShortcuts

extension KeyboardShortcuts.Name {
    static let turnLeft = Self("turnLeft", default: .init(.leftArrow, modifiers: [.control, .option]))
    static let turnRight = Self("turnRight", default: .init(.rightArrow, modifiers: [.control, .option]))
    static let goStraight = Self("goStraight", default: .init(.upArrow, modifiers: [.control, .option]))
    static let toggleBelt = Self("toggleBelt", default: .init(.space, modifiers: [.control, .option]))
    static let speedUp = Self("speedUp", default: .init(Hotkeys.key(for: "+") ?? .equal, modifiers: [.control, .option]))
    static let speedDown = Self("speedDown", default: .init(Hotkeys.key(for: "-") ?? .minus, modifiers: [.control, .option]))
}

@MainActor enum Hotkeys {
    static func register(_ app: AppModel) {
        KeyboardShortcuts.onKeyDown(for: .turnLeft) { app.turn(.left) }
        KeyboardShortcuts.onKeyDown(for: .turnRight) { app.turn(.right) }
        KeyboardShortcuts.onKeyDown(for: .goStraight) { app.turn(.straight) }
        KeyboardShortcuts.onKeyDown(for: .toggleBelt) { Task { await app.toggleBelt() } }
        KeyboardShortcuts.onKeyDown(for: .speedUp) { Task { await app.changeSpeed(by: 0.5) } }
        KeyboardShortcuts.onKeyDown(for: .speedDown) { Task { await app.changeSpeed(by: -0.5) } }
    }

    /// Kürzel hängen an der Tastenposition, und „+“ liegt je nach Tastaturbelegung woanders.
    nonisolated static func key(for character: String) -> KeyboardShortcuts.Key? {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let raw = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(raw).takeUnretainedValue() as Data
        return data.withUnsafeBytes { buffer in
            guard let layout = buffer.bindMemory(to: UCKeyboardLayout.self).baseAddress else { return nil }
            for code in UInt16(0)..<51 {
                var dead: UInt32 = 0, length = 0
                var chars = [UniChar](repeating: 0, count: 4)
                UCKeyTranslate(layout, code, UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()),
                               OptionBits(kUCKeyTranslateNoDeadKeysBit), &dead, 4, &length, &chars)
                if String(utf16CodeUnits: chars, count: length) == character { return .init(rawValue: Int(code)) }
            }
            return nil
        }
    }
}
