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
    /// 大文字で打ち始めたときの、打ったままの英字
    private var english = ""
    private var englishPreview = ""

    public private(set) var items: [Item] = []
    public private(set) var selection = 0

    public init(engine: Engine) {
        self.engine = engine
    }

    public var isEmpty: Bool { composing.convertTarget.isEmpty && english.isEmpty }
    public var isSelecting: Bool { mode == .selecting }

    /// 入力欄に下線付きで表示する文字列
    public var markedText: String {
        guard mode == .selecting, items.indices.contains(selection) else {
            return english.isEmpty ? composing.convertTarget : englishPreview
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
            guard case .character = key else { return ("", false) }
            context = surrounding
        }
        if !english.isEmpty, let result = handleEnglish(key) { return result }
        switch key {
        case .character(let c) where c.isUppercase && english.isEmpty:
            // ここまでの日本語は第1候補で確定して、英語を始める
            let commit = mode == .selecting ? commitSelection() : ""
            let rest = convertAndCommitAll()
            english = String(c)
            updateEnglish()
            return (commit + rest, true)
        case .character(let c):
            var commit = ""
            if mode == .selecting {
                if let n = c.wholeNumberValue, n >= 1, pageStart + n - 1 < items.count {
                    // 選ぶだけで確定しない。確定まで済ませると、続く Enter がアプリに届いて送信されてしまう
                    selection = pageStart + n - 1
                    return ("", true)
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

    /// - Returns: nil なら日本語と同じ扱いにする（候補の選択中の操作）
    private func handleEnglish(_ key: Key) -> (commit: String, handled: Bool)? {
        switch key {
        case .character(let c):
            if mode == .selecting {
                if c.isNumber { return nil }
                let commit = commitSelection()
                let next = handle(key, context: context)
                return (commit + next.commit, true)
            }
            if c == "," || c == "." {
                let commit = commitText(englishPreview)
                insert(c)
                predict()
                return (commit, true)
            }
            english.append(c)
            updateEnglish()
        case .space where mode == .composing:
            var words = [englishPreview, english, english.lowercased(), english.uppercased()]
            var seen = Set<String>()
            words = words.filter { seen.insert($0).inserted }
            items = words.map { Item(text: $0, candidate: nil) }
            selection = 0
            mode = .selecting
        case .enter where mode == .composing:
            return (commitText(englishPreview), true)
        case .escape:
            if mode == .selecting { updateEnglish() } else { reset() }
        case .backspace:
            if mode == .composing { english.removeLast() }
            if english.isEmpty { reset() } else { updateEnglish() }
        case .hiragana, .katakana, .halfKatakana:
            return (commitText(english), true)
        case .tab, .down:
            if mode == .composing { return handleEnglish(.space(shift: false)) }
            return nil
        default:
            return nil
        }
        return ("", true)
    }

    private func updateEnglish() {
        mode = .composing
        selection = 0
        items = []
        englishPreview = English.resolve(english) { engine.japanese($0, after: context + $1) }
    }

    private func convertAndCommitAll() -> String {
        var text = ""
        if !composing.convertTarget.isEmpty { convert() }
        while !composing.convertTarget.isEmpty { text += commitSelection() }
        return text
    }

    /// 打っている途中のものをそのまま確定する
    public func commitAll() -> String {
        if isEmpty { return "" }
        if mode == .selecting { return commitText(markedText) }
        if !english.isEmpty { return commitText(englishPreview) }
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
            // 数字などの直前の「n」も「ん」にする
            composing.insertAtCursorPosition([.init(piece: .compositionSeparator, inputStyle: .roman2kana)])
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
        english = ""
        englishPreview = ""
        engine.endComposition()
        items = []
        selection = 0
        mode = .composing
    }
}
