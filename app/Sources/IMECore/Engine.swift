import Foundation
import KanaKanjiConverterModuleWithDefaultDictionary

public struct Item {
    public let text: String
    /// エンジンが作った候補。自分の辞書などの場合は nil（読み全体を置き換える）
    let candidate: Candidate?
}

public final class Engine {
    private let converter = KanaKanjiConverter.withDefaultDictionary()
    private let weight: URL?
    private let dataDirectory: URL
    private let learns: Bool
    private var lastPredict: Bool?
    public private(set) var dictionary: UserDictionary
    private let emoji = TextReplacer.withDefaultEmojiDictionary()

    public init(weight: URL?, dataDirectory: URL, learns: Bool = true) {
        self.weight = weight
        self.dataDirectory = dataDirectory
        self.learns = learns
        try? FileManager.default.createDirectory(at: dataDirectory, withIntermediateDirectories: true)
        self.dictionary = UserDictionary(url: dataDirectory.appendingPathComponent("dictionary.tsv"))
    }

    public func reloadDictionary() {
        dictionary = UserDictionary(url: dataDirectory.appendingPathComponent("dictionary.tsv"))
    }

    private func options(predict: Bool, context: String) -> ConvertRequestOptions {
        var neural = ConvertRequestOptions.ZenzaiMode.off
        if !predict, let weight {
            neural = .on(weight: weight, inferenceLimit: 5, personalizationMode: nil,
                         versionDependentMode: .v3(.init(leftSideContext: String(context.suffix(40)))))
        }
        return ConvertRequestOptions(
            requireJapanesePrediction: predict ? .autoMix : .disabled,
            requireEnglishPrediction: .disabled,
            keyboardLanguage: .ja_JP,
            learningType: learns ? .inputAndOutput : .nothing,
            memoryDirectoryURL: dataDirectory,
            sharedContainerURL: dataDirectory,
            textReplacer: .withDefaultEmojiDictionary(),
            specialCandidateProviders: KanaKanjiConverter.defaultSpecialCandidateProviders,
            zenzaiMode: neural,
            typoCorrectionMode: predict ? .enabled : .automatic,
            metadata: .init(versionString: "kimochi-ii-kannji 0.2")
        )
    }

    /// モデルを先に読み込んで、最初の変換が待たされないようにする
    public func warmUp() {
        var text = ComposingText()
        text.insertAtCursorPosition("あ", inputStyle: .direct)
        _ = converter.requestCandidates(text, options: options(predict: false, context: ""))
        endComposition()
    }

    func candidates(for composing: ComposingText, predict: Bool, context: String) -> [Item] {
        // 予測と変換では途中結果の形が違うので、切り替えるときは使い回させない（落ちる原因になる）
        if lastPredict != predict {
            converter.stopComposition()
            lastPredict = predict
        }
        let result = converter.requestCandidates(composing, options: options(predict: predict, context: context))
        var items = result.mainResults.map { Item(text: $0.text, candidate: $0) }
        let own = dictionary.words(for: composing.convertTarget).map { Item(text: $0, candidate: nil) }
        items.insert(contentsOf: own, at: min(2, items.count))
        if !predict {
            // 読みに合う絵文字を、漢字の候補のすぐ後ろに並べる（肌の色などの派生は除く）
            let found = emoji.getSearchResult(query: composing.convertTarget, target: [.emoji], ignoreNonBaseEmoji: true)
            items.insert(contentsOf: found.map { Item(text: $0.text, candidate: nil) }, at: min(3, items.count))
        }
        var seen = Set<String>()
        return items.filter { seen.insert($0.text).inserted }
    }

    /// 英語の後ろに続くローマ字を日本語にする
    func japanese(_ roman: String, after context: String) -> String? {
        var text = ComposingText()
        text.insertAtCursorPosition(roman, inputStyle: .roman2kana)
        text.insertAtCursorPosition([.init(piece: .compositionSeparator, inputStyle: .roman2kana)])
        let kana = text.convertTarget
        if kana.contains(where: { $0.isASCII && $0.isLetter }) { return nil }
        if English.particles.contains(roman) { return kana }
        return candidates(for: text, predict: false, context: context).first?.text
    }

    func learn(_ candidate: Candidate) {
        converter.setCompletedData(candidate)
        converter.updateLearningData(candidate)
        if learns {
            converter.commitUpdateLearningData()
        }
    }

    func endComposition() {
        converter.stopComposition()
        lastPredict = nil
    }
}
