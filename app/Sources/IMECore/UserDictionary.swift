import Foundation

/// 「読み<TAB>単語」を1行ずつ書く自分用の辞書。# で始まる行は無視する。
public struct UserDictionary {
    public private(set) var entries: [(reading: String, word: String)] = []

    public init(url: URL) {
        if !FileManager.default.fileExists(atPath: url.path) {
            try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? Self.defaultContents.write(to: url, atomically: true, encoding: .utf8)
        }
        let text = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        for line in text.split(whereSeparator: \.isNewline) where !line.hasPrefix("#") {
            let fields = line.split(separator: "\t", maxSplits: 1)
            if fields.count == 2 {
                entries.append((String(fields[0]), String(fields[1])))
            }
        }
    }

    public func words(for reading: String) -> [String] {
        entries.filter { $0.reading == reading }.map(\.word)
    }

    static let defaultContents: String = {
        let groups: [(String, [String])] = [
            ("かお", ["(^_^)", "(^o^)", "(´・ω・`)", "(T_T)", "(^_^;)", "m(_ _)m", "(>_<)", "(*´ω`*)", "＼(^o^)／", "(・∀・)", "( ˙▿˙ )", "orz"]),
            ("やじるし", ["→", "←", "↑", "↓", "⇒", "⇔"]),
            ("こめ", ["※"]),
            ("ほし", ["★", "☆"]),
            ("まる", ["○", "●", "◎"]),
        ]
        let lines = groups.flatMap { reading, words in words.map { "\(reading)\t\($0)" } }
        return "# 読み<TAB>単語 の形で1行に1つ。入力ソースを切り替え直すと反映されます。\n" + lines.joined(separator: "\n") + "\n"
    }()
}
