import AppKit
import IMECore
import InputMethodKit

// ビルド直後の確認用: アプリの中の辞書とモデルだけで変換できるか
if CommandLine.arguments.contains("--check") {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent("iikanjikey-check-\(UUID().uuidString)")
    guard let weight = Bundle.main.url(forResource: "zenz", withExtension: "gguf") else {
        print("モデルが見つかりません")
        exit(1)
    }
    let session = Session(engine: Engine(weight: weight, dataDirectory: directory, learns: false))
    for c in "kaitousuru" { _ = session.handle(.character(c), context: "冷凍庫の肉を") }
    _ = session.handle(.space(shift: false))
    print("check: \(session.markedText)")
    try? FileManager.default.removeItem(at: directory)
    exit(session.markedText == "解凍する" ? 0 : 1)
}

let name = Bundle.main.infoDictionary?["InputMethodConnectionName"] as? String
let server = IMKServer(name: name, bundleIdentifier: Bundle.main.bundleIdentifier)
_ = NSApplication.shared
DispatchQueue.main.async { Shared.engine.warmUp() }
NSApplication.shared.run()
