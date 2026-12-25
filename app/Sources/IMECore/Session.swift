import Foundation
import KanaKanjiConverterModuleWithDefaultDictionary

public enum Key: Equatable {
    case character(Character)
    case space(shift: Bool)
    case enter, escape, backspace, tab, up, down, left, right
    case hiragana, katakana, halfKatakana
}

/// 1つの入力欄の状態。macOS に依存しないので単体で試せる。
public final class Session {
    private enum Mode { case composing, selecting }

    private let engine: Engine
    private var composing = ComposingText()
    private var mode = Mode.composing
    private var context = ""

    public private(set) var items: [Item] = []
    public private(set) var selection = 0

    public init(engine: Engine) {
        self.engine = engine
    }

    public var isEmpty: Bool { composing.convertTarget.isEmpty }
    public var isSelecting: Bool { mode == .selecting }

    /// 入力欄に下線付きで表示する文字列
    public var markedText: String {
        guard mode == .selecting, items.indices.contains(selection) else {
            return composing.convertTarget
        }
        let item = items[selection]
        guard let candidate = item.candidate else { return item.text }
        var rest = composing
        rest.prefixComplete(composingCount: candidate.composingCount)
        return item.text + rest.convertTarget
    }

    private static let japanesePunctuation: [Character: String] = [
        ",": "、", ".": "。", "[": "「", "]": "」", "-": "ー", "/": "・",
        "!": "！", "?": "？", "~": "〜", "(": "（", ")": "）",
    ]
    private static let zSymbols: [Character: String] = [
        ".": "…", ",": "‥", "/": "・", "-": "〜", "[": "『", "]": "』",
    ]

    /// - Returns: 確定する文字列と、キーを処理したかどうか
    public func handle(_ key: Key, context surrounding: String = "") -> (commit: String, handled: Bool) {
        if isEmpty {
            guard case .character(let c) = key, !c.isNumber else { return ("", false) }
            context = surrounding
        }
        switch key {
        case .character(let c):
            var commit = ""
            if mode == .selecting {
                if let n = c.wholeNumberValue, n >= 1, pageStart + n - 1 < items.count {
                    selection = pageStart + n - 1
                    return (commitSelection(), true)
                }
                commit = commitSelection()
            }
            insert(c)
            predict()
            return (commit, true)
        case .space(let shift):
            if mode == .composing {
                convert()
            } else {
                move(shift ? -1 : 1)
            }
        case .tab, .down:
            if mode == .composing {
                if !items.isEmpty { mode = .selecting; selection = 0 }
            } else {
                move(1)
            }
        case .up:
            if mode == .selecting { move(-1) }
        case .enter:
            return (mode == .selecting ? commitSelection() : commitAll(), true)
        case .escape:
            if mode == .selecting { predict() } else { reset() }
        case .backspace:
            if mode == .composing {
                composing.deleteBackwardFromCursorPosition(count: 1)
            }
            if isEmpty { reset() } else { predict() }
        case .hiragana:
            return (commitText(composing.convertTarget), true)
        case .katakana:
            return (commitText(katakana), true)
        case .halfKatakana:
            return (commitText(katakana.applyingTransform(.fullwidthToHalfwidth, reverse: false) ?? katakana), true)
        case .left, .right:
            break
        }
        return ("", true)
    }

    /// 打っている途中のものをそのまま確定する
    public func commitAll() -> String {
        if isEmpty { return "" }
        if mode == .selecting { return commitText(markedText) }
        composing.insertAtCursorPosition([.init(piece: .compositionSeparator, inputStyle: .roman2kana)])
        return commitText(composing.convertTarget)
    }

    private var katakana: String {
        composing.convertTarget.applyingTransform(.hiraganaToKatakana, reverse: false) ?? composing.convertTarget
    }

    public var pageStart: Int { selection / 9 * 9 }

    private func insert(_ c: Character) {
        if composing.convertTarget.last == "z", let symbol = Self.zSymbols[c] {
            composing.deleteBackwardFromCursorPosition(count: 1)
            composing.insertAtCursorPosition(symbol, inputStyle: .direct)
        } else if let punctuation = Self.japanesePunctuation[c] {
            // 直前の「n」を「ん」にしてから句読点を足す
            composing.insertAtCursorPosition([.init(piece: .compositionSeparator, inputStyle: .roman2kana)])
            composing.insertAtCursorPosition(punctuation, inputStyle: .direct)
        } else if c.isLetter && c.isLowercase {
            composing.insertAtCursorPosition(String(c), inputStyle: .roman2kana)
        } else {
            composing.insertAtCursorPosition(String(c), inputStyle: .direct)
        }
    }

    private func predict() {
        mode = .composing
        selection = 0
        items = composing.convertTarget.count < 2 ? [] : engine.candidates(for: composing, predict: true, context: context)
    }

    private func convert() {
        composing.insertAtCursorPosition([.init(piece: .compositionSeparator, inputStyle: .roman2kana)])
        items = engine.candidates(for: composing, predict: false, context: context)
        selection = 0
        mode = .selecting
    }

    private func move(_ delta: Int) {
        if items.isEmpty { return }
        selection = (selection + delta + items.count) % items.count
    }

    private func commitSelection() -> String {
        guard items.indices.contains(selection) else { return commitAll() }
        let item = items[selection]
        guard let candidate = item.candidate else { return commitText(item.text) }
        engine.learn(candidate)
        composing.prefixComplete(composingCount: candidate.composingCount)
        context += item.text
        if isEmpty {
            reset()
        } else {
            convert()  // 残りの部分を続けて変換する
        }
        return item.text
    }

    private func commitText(_ text: String) -> String {
        context += text
        reset()
        return text
    }

    public func reset() {
        composing.stopComposition()
        engine.endComposition()
        items = []
        selection = 0
        mode = .composing
    }
}
