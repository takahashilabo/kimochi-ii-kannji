import AppKit

/// 大文字で打ち始めた英語を扱う。「Androidya」のように助詞が続いたら、そこから日本語に戻す。
enum English {
    static let particles = ["kara", "made", "yori", "nado", "desu", "demo", "toka",
                            "ya", "no", "ha", "ga", "wo", "ni", "de", "to", "mo", "he", "da"]

    static func isWord(_ word: String) -> Bool {
        word.count >= 2 && word.allSatisfy { $0.isASCII && $0.isLetter }
            && NSSpellChecker.shared.checkSpelling(of: word, startingAt: 0, language: "en", wrap: false,
                                                   inSpellDocumentWithTag: 0, wordCount: nil).location == NSNotFound
    }

    /// - Parameter japanese: ローマ字を日本語にする。かなにできないときは nil
    static func resolve(_ raw: String, japanese: (_ roman: String, _ before: String) -> String?) -> String {
        if raw.count < 3 || isWord(raw) { return raw }
        let characters = Array(raw)
        // 英単語として一番長く取れる区切りから試す
        for i in stride(from: characters.count - 1, to: 1, by: -1) {
            let head = String(characters[..<i])
            let tail = characters[i...]
            let boundary = tail.firstIndex(where: \.isUppercase) ?? characters.endIndex
            let roman = String(characters[i..<boundary])
            guard particles.contains(where: roman.hasPrefix), isWord(head),
                  let converted = japanese(roman, head) else { continue }
            let rest = String(characters[boundary...])
            return head + converted + (rest.isEmpty ? "" : resolve(rest, japanese: japanese))
        }
        return raw
    }
}
