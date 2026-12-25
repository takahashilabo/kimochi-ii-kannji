import AppKit
import IMECore
import InputMethodKit

enum Shared {
    static let engine = Engine(
        weight: Bundle.main.url(forResource: "zenz", withExtension: "gguf"),
        dataDirectory: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("iikanjikey")
    )
    static let window = CandidateWindow()
}

private let notFound = NSRange(location: NSNotFound, length: NSNotFound)

@objc(IikanjikeyInputController)
final class IikanjikeyInputController: IMKInputController {
    private let session = Session(engine: Shared.engine)
    private var isRoman = false

    override func setValue(_ value: Any!, forTag tag: Int, client sender: Any!) {
        if let mode = value as? String {
            let roman = mode.hasSuffix(".Roman")
            if roman && !isRoman { finish(sender) }
            isRoman = roman
        }
        super.setValue(value, forTag: tag, client: sender)
    }

    override func activateServer(_ sender: Any!) {
        super.activateServer(sender)
        Shared.engine.reloadDictionary()
        // US 配列などに引きずられないよう、JIS のキーボードとして受け取る
        (sender as? IMKTextInput)?.overrideKeyboard(withKeyboardNamed: "com.apple.keylayout.ABC")
    }

    override func deactivateServer(_ sender: Any!) {
        finish(sender)
        super.deactivateServer(sender)
    }

    override func commitComposition(_ sender: Any!) {
        finish(sender)
    }

    override func recognizedEvents(_ sender: Any!) -> Int {
        Int(NSEvent.EventTypeMask.keyDown.rawValue)
    }

    override func handle(_ event: NSEvent!, client sender: Any!) -> Bool {
        guard let event, event.type == .keyDown, let client = sender as? IMKTextInput else { return false }
        let base = Bundle.main.bundleIdentifier ?? ""
        switch event.keyCode {
        case 102:  // 英数
            finish(client)
            client.selectMode("\(base).Roman")
            isRoman = true
            return true
        case 104:  // かな
            client.selectMode("\(base).Japanese")
            isRoman = false
            return true
        default:
            break
        }
        if isRoman { return false }

        let flags = event.modifierFlags.intersection([.command, .control, .option])
        var key: Key?
        if flags == .control {
            key = ["j": .hiragana, "k": .katakana, ";": .halfKatakana][event.charactersIgnoringModifiers ?? ""]
        }
        if key == nil {
            if !flags.isEmpty {
                finish(client)
                return false
            }
            switch event.keyCode {
            case 49: key = .space(shift: event.modifierFlags.contains(.shift))
            case 36, 76: key = .enter
            case 53: key = .escape
            case 51: key = .backspace
            case 48: key = .tab
            case 123: key = .left
            case 124: key = .right
            case 125: key = .down
            case 126: key = .up
            case 97: key = .hiragana
            case 98: key = .katakana
            case 100: key = .halfKatakana
            default:
                if let c = event.characters?.first, c.isASCII, let ascii = c.asciiValue, ascii > 32, ascii < 127 {
                    key = .character(c)
                }
            }
        }
        guard let key else {
            // 矢印以外の特殊キーは、打ちかけを確定してからアプリに渡す
            finish(client)
            return false
        }

        let result = session.handle(key, context: session.isEmpty ? textBeforeCursor(client) : "")
        if !result.handled { return false }
        if !result.commit.isEmpty {
            client.insertText(result.commit, replacementRange: notFound)
        }
        updateScreen(client)
        return true
    }

    private func textBeforeCursor(_ client: IMKTextInput) -> String {
        let cursor = client.selectedRange().location
        guard cursor != NSNotFound, cursor > 0 else { return "" }
        let start = max(0, cursor - 40)
        return client.attributedSubstring(from: NSRange(location: start, length: cursor - start))?.string ?? ""
    }

    private func finish(_ sender: Any?) {
        let text = session.commitAll()
        if !text.isEmpty, let client = sender as? IMKTextInput {
            client.insertText(text, replacementRange: notFound)
        }
        Shared.window.hide()
    }

    private func updateScreen(_ client: IMKTextInput) {
        let text = session.markedText
        let underline: [NSAttributedString.Key: Any] = [.underlineStyle: NSUnderlineStyle.single.rawValue]
        client.setMarkedText(
            NSAttributedString(string: text, attributes: underline),
            selectionRange: NSRange(location: text.utf16.count, length: 0),
            replacementRange: notFound)

        if session.items.isEmpty {
            Shared.window.hide()
            return
        }
        var cursor = NSRect.zero
        client.attributes(forCharacterIndex: 0, lineHeightRectangle: &cursor)
        let start = session.isSelecting ? session.pageStart : 0
        let count = session.isSelecting ? 9 : 5
        let words = session.items.dropFirst(start).prefix(count).map(\.text)
        Shared.window.show(
            words,
            selection: session.isSelecting ? session.selection - start : nil,
            footer: session.isSelecting ? "\(session.selection + 1) / \(session.items.count)" : "Tab で予測を選ぶ",
            below: cursor)
    }
}
