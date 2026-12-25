import Foundation
import KanaKanjiConverterModuleWithDefaultDictionary

let weight = URL(fileURLWithPath: CommandLine.arguments[1])
let dir = FileManager.default.temporaryDirectory.appendingPathComponent("iikanjikey-engine-test")
try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

// (左の文脈, 読み, 期待する語)
let cases: [(String, String, String)] = [
    ("風邪をひいて熱が出たので、", "かいねつざいをのんだ", "解熱"),
    ("この問題の", "かいとうをおしえてください", "解答"),
    ("アンケートへのご", "かいとうありがとうございます", "回答"),
    ("冷凍庫の肉を", "かいとうする", "解凍"),
    ("彼は大学で物理学を", "せんこうしている", "専攻"),
    ("書類選考を通過し、次は面接による", "せんこうです", "選考"),
    ("夏は本当に", "あつい", "暑"),
    ("このコーヒーはまだ", "あつい", "熱"),
    ("この辞書はとても", "あつい", "厚"),
    ("橋の上から川を", "はかる", "測"),
    ("会議の場で皆に", "はかる", "諮"),
    ("システムの安定稼働を", "ほしょうする", "保証"),
    ("事故の被害者に損害を", "ほしょうする", "補償"),
    ("", "きしゃのきしゃがきしゃできしゃした", "貴社の記者が汽車で帰社した"),
]

let converter = KanaKanjiConverter.withDefaultDictionary()

@MainActor func convert(_ reading: String, left: String, neural: Bool, limit: Int = 1, predict: Bool = false) -> [String] {
    var c = ComposingText()
    c.insertAtCursorPosition(reading, inputStyle: .direct)
    let options = ConvertRequestOptions(
        requireJapanesePrediction: predict ? .autoMix : .disabled,
        requireEnglishPrediction: .disabled,
        keyboardLanguage: .ja_JP,
        learningType: .nothing,
        memoryDirectoryURL: dir,
        sharedContainerURL: dir,
        textReplacer: .withDefaultEmojiDictionary(),
        specialCandidateProviders: KanaKanjiConverter.defaultSpecialCandidateProviders,
        zenzaiMode: neural ? .on(weight: weight, inferenceLimit: limit, personalizationMode: nil, versionDependentMode: .v3(.init(leftSideContext: left))) : .off,
        metadata: .init(versionString: "engine-test")
    )
    let result = converter.requestCandidates(c, options: options)
    converter.stopComposition()
    return result.mainResults.prefix(8).map(\.text)
}

_ = convert("あ", left: "", neural: true)  // モデル読み込みを計測から外す
for useContext in [false, true] {
    var ok = 0
    for (left, reading, expected) in cases {
        let text = convert(reading, left: useContext ? left : "", neural: true, limit: 5).first ?? ""
        if text.contains(expected) { ok += 1 }
        print("\(useContext ? "文脈あり" : "文脈なし") \(text.contains(expected) ? "○" : "×") \(text)")
    }
    print("\(useContext ? "文脈あり" : "文脈なし"): \(ok)/\(cases.count)")
}
