//
//  HotkeyStore.swift
//  AskBar
//
//  Persisted, user-editable global shortcuts for the three meeting suggestion
//  modes. Defaults match Stealth: ⌥Space reply, ⌥R recap, ⌥F follow-up.
//

import Foundation
import Combine
import AppKit
import Carbon.HIToolbox

struct HotkeyCombo: Codable, Equatable, Hashable {
    let keyCode: UInt32
    let modifiers: UInt32

    /// Human-readable glyphs, e.g. "⌥Space", "⌃⇧R".
    var display: String {
        var result = ""
        if modifiers & UInt32(controlKey) != 0 { result += "⌃" }
        if modifiers & UInt32(optionKey) != 0 { result += "⌥" }
        if modifiers & UInt32(shiftKey) != 0 { result += "⇧" }
        if modifiers & UInt32(cmdKey) != 0 { result += "⌘" }
        result += Self.keyName(for: keyCode)
        return result
    }

    static func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
        var modifiers: UInt32 = 0
        if flags.contains(.control) { modifiers |= UInt32(controlKey) }
        if flags.contains(.option) { modifiers |= UInt32(optionKey) }
        if flags.contains(.shift) { modifiers |= UInt32(shiftKey) }
        if flags.contains(.command) { modifiers |= UInt32(cmdKey) }
        return modifiers
    }

    func matches(event: NSEvent) -> Bool {
        guard event.type == .keyDown else { return false }
        return UInt32(event.keyCode) == keyCode
            && Self.carbonModifiers(from: event.modifierFlags) == modifiers
    }

    static func keyName(for keyCode: UInt32) -> String {
        switch Int(keyCode) {
        case kVK_Space: return "Space"
        case kVK_Return: return "↩"
        case kVK_Tab: return "⇥"
        case kVK_Escape: return "⎋"
        case kVK_Delete: return "⌫"
        case kVK_ForwardDelete: return "⌦"
        case kVK_LeftArrow: return "←"
        case kVK_RightArrow: return "→"
        case kVK_UpArrow: return "↑"
        case kVK_DownArrow: return "↓"
        case kVK_F1: return "F1"
        case kVK_F2: return "F2"
        case kVK_F3: return "F3"
        case kVK_F4: return "F4"
        case kVK_F5: return "F5"
        case kVK_F6: return "F6"
        case kVK_F7: return "F7"
        case kVK_F8: return "F8"
        case kVK_F9: return "F9"
        case kVK_F10: return "F10"
        case kVK_F11: return "F11"
        case kVK_F12: return "F12"
        default:
            if let character = Self.character(for: keyCode) {
                return character.uppercased()
            }
            return "Key\(keyCode)"
        }
    }

    private static func character(for keyCode: UInt32) -> String? {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let layoutData = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData)
        else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(layoutData).takeUnretainedValue() as Data
        var deadKeyState: UInt32 = 0
        var characters = [UniChar](repeating: 0, count: 4)
        var length = 0
        let result = data.withUnsafeBytes { pointer -> OSStatus in
            guard let layout = pointer.bindMemory(to: UCKeyboardLayout.self).baseAddress else {
                return -1
            }
            return UCKeyTranslate(
                layout,
                UInt16(keyCode),
                UInt16(kUCKeyActionDisplay),
                0,
                UInt32(LMGetKbdType()),
                OptionBits(kUCKeyTranslateNoDeadKeysBit),
                &deadKeyState,
                characters.count,
                &length,
                &characters
            )
        }
        guard result == noErr, length > 0 else { return nil }
        return String(utf16CodeUnits: characters, count: length)
    }
}

@MainActor
final class HotkeyStore: ObservableObject {
    static let shared = HotkeyStore()
    static let storageKey = "suggestionHotkeys.v1"

    static let defaultCombos: [SuggestionMode: HotkeyCombo] = [
        .reply: HotkeyCombo(keyCode: UInt32(kVK_Space), modifiers: UInt32(optionKey)),
        .recap: HotkeyCombo(keyCode: UInt32(kVK_ANSI_R), modifiers: UInt32(optionKey)),
        .followUp: HotkeyCombo(keyCode: UInt32(kVK_ANSI_F), modifiers: UInt32(optionKey))
    ]

    @Published private(set) var combos: [SuggestionMode: HotkeyCombo]

    private let defaults: UserDefaults
    private let storageKey: String

    init(defaults: UserDefaults = .standard, storageKey: String = HotkeyStore.storageKey) {
        self.defaults = defaults
        self.storageKey = storageKey

        var initial = Self.defaultCombos
        if let data = defaults.data(forKey: storageKey),
           let stored = try? JSONDecoder().decode([String: HotkeyCombo].self, from: data) {
            for (rawMode, combo) in stored {
                if let mode = SuggestionMode(rawValue: rawMode) {
                    initial[mode] = combo
                }
            }
        }
        self.combos = initial
    }

    func combo(for mode: SuggestionMode) -> HotkeyCombo {
        combos[mode] ?? Self.defaultCombos[mode]!
    }

    func display(for mode: SuggestionMode) -> String {
        combo(for: mode).display
    }

    func isSuggestionHotkey(_ event: NSEvent) -> Bool {
        SuggestionMode.allCases.contains { combo(for: $0).matches(event: event) }
    }

    func conflictingMode(for combo: HotkeyCombo, excluding mode: SuggestionMode) -> SuggestionMode? {
        for other in SuggestionMode.allCases where other != mode {
            if self.combo(for: other) == combo { return other }
        }
        return nil
    }

    func validationError(for combo: HotkeyCombo, excluding mode: SuggestionMode) -> String? {
        if Self.reservedCombos.contains(combo) {
            return "Reserved for the AskBar toggle or voice shortcut."
        }
        if let other = conflictingMode(for: combo, excluding: mode) {
            return "Already used by \(other.label)."
        }
        return nil
    }

    @discardableResult
    func set(_ combo: HotkeyCombo, for mode: SuggestionMode) -> Bool {
        guard validationError(for: combo, excluding: mode) == nil else { return false }
        combos[mode] = combo
        persist()
        return true
    }

    func reset(_ mode: SuggestionMode) {
        combos[mode] = Self.defaultCombos[mode]!
        persist()
    }

    func resetAll() {
        combos = Self.defaultCombos
        persist()
    }

    private func persist() {
        let raw = Dictionary(uniqueKeysWithValues: combos.map { ($0.key.rawValue, $0.value) })
        if let data = try? JSONEncoder().encode(raw) {
            defaults.set(data, forKey: storageKey)
        }
    }

    private static let reservedCombos: Set<HotkeyCombo> = [
        HotkeyCombo(keyCode: UInt32(kVK_Space), modifiers: UInt32(cmdKey | shiftKey)),
        HotkeyCombo(keyCode: UInt32(kVK_ANSI_V), modifiers: UInt32(cmdKey | shiftKey))
    ]
}
