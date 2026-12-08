import AppKit
import Carbon.HIToolbox

/// Alt+Shift (and Win+Space) switch to the next keyboard language, like Windows.
@MainActor
enum InputLanguage {
    static func next() {
        let filter = [kTISPropertyInputSourceCategory as String: kTISCategoryKeyboardInputSource as String,
                      kTISPropertyInputSourceIsSelectCapable as String: true] as CFDictionary
        guard let list = TISCreateInputSourceList(filter, false)?.takeRetainedValue() as? [TISInputSource],
              list.count > 1 else { return }
        let current = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue()
        let currentId = current.flatMap { string($0, kTISPropertyInputSourceID) }
        let index = list.firstIndex { string($0, kTISPropertyInputSourceID) == currentId } ?? -1
        let target = list[(index + 1) % list.count]
        TISSelectInputSource(target)
        HUD.shared.show(string(target, kTISPropertyLocalizedName) ?? "Keyboard", symbol: "globe")
    }

    // MARK: Hebrew: Shift or Caps Lock types English capitals, like the Windows Hebrew keyboard

    private static let letters: [Int: String] = [
        kVK_ANSI_A: "A", kVK_ANSI_B: "B", kVK_ANSI_C: "C", kVK_ANSI_D: "D", kVK_ANSI_E: "E", kVK_ANSI_F: "F",
        kVK_ANSI_G: "G", kVK_ANSI_H: "H", kVK_ANSI_I: "I", kVK_ANSI_J: "J", kVK_ANSI_K: "K", kVK_ANSI_L: "L",
        kVK_ANSI_M: "M", kVK_ANSI_N: "N", kVK_ANSI_O: "O", kVK_ANSI_P: "P", kVK_ANSI_Q: "Q", kVK_ANSI_R: "R",
        kVK_ANSI_S: "S", kVK_ANSI_T: "T", kVK_ANSI_U: "U", kVK_ANSI_V: "V", kVK_ANSI_W: "W", kVK_ANSI_X: "X",
        kVK_ANSI_Y: "Y", kVK_ANSI_Z: "Z",
    ]

    /// Whether the current keyboard layout is Hebrew. Looked up once per layout change, not per key press.
    private static var hebrew: Bool?
    private static var observing = false

    private static func isHebrew() -> Bool {
        if !observing {
            observing = true
            DistributedNotificationCenter.default().addObserver(
                forName: NSNotification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String),
                object: nil, queue: .main) { _ in MainActor.assumeIsolated { hebrew = nil } }
        }
        if let hebrew { return hebrew }
        let id = TISCopyCurrentKeyboardInputSource().map { string($0.takeRetainedValue(), kTISPropertyInputSourceID) ?? "" } ?? ""
        let result = id.hasPrefix("com.apple.keylayout.Hebrew")
        hebrew = result
        return result
    }

    /// macOS's Hebrew layout types vowel marks with Shift and small English letters with Caps Lock. Windows types
    /// English capitals with either, so a letter key with Shift or Caps Lock gets its capital here.
    static func capitalizeInHebrew(_ event: CGEvent, keyCode: Int) {
        guard let letter = letters[keyCode], isHebrew() else { return }
        let units = Array(letter.utf16)
        event.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
    }

    private static func string(_ source: TISInputSource, _ key: CFString) -> String? {
        guard let pointer = TISGetInputSourceProperty(source, key) else { return nil }
        return Unmanaged<CFString>.fromOpaque(pointer).takeUnretainedValue() as String
    }
}
