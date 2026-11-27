import Foundation
import CoreGraphics

// 模拟键盘输入：每个 Character 通过 CGEvent 的 Unicode 字符串注入，
// 换行使用 Return 虚拟键码（0x24）。需要“辅助功能”权限。
// MARK: - Keyboard simulation

enum Keyboard {
    static let source = CGEventSource(stateID: .hidSystemState)

    static func postUnicode(_ text: String) {
        let utf16 = Array(text.utf16)
        guard let down = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: true),
              let up = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: false) else {
            return
        }
        utf16.withUnsafeBufferPointer { buffer in
            down.keyboardSetUnicodeString(stringLength: buffer.count, unicodeString: buffer.baseAddress)
        }
        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)
    }

    static func postReturn() {
        guard let down = CGEvent(keyboardEventSource: source, virtualKey: 0x24, keyDown: true),
              let up = CGEvent(keyboardEventSource: source, virtualKey: 0x24, keyDown: false) else {
            return
        }
        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)
    }
}

func typeText(_ text: String, stand: Int, floatValue: Int) throws {
    for character in text {
        if character == "\r" {
            // 与 Windows 版一致：丢弃 '\r'
            continue
        }
        if character == "\n" {
            // 回车单独处理
            Keyboard.postReturn()
        } else {
            Keyboard.postUnicode(String(character))
        }

        let jitter = floatValue > 0 ? Int.random(in: 0..<floatValue) : 0
        let milliseconds = stand + jitter
        if milliseconds > 0 {
            Thread.sleep(forTimeInterval: Double(milliseconds) / 1000.0)
        }
    }
}
