import Foundation
import IMECore

// ランダムなキー操作で落ちないかを調べる。引数: モデル 乱数の種 操作回数
struct Random: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}
var random = Random(state: UInt64(CommandLine.arguments[2])!)
let directory = FileManager.default.temporaryDirectory.appendingPathComponent("iikanjikey-fuzz-\(UUID().uuidString)")
let engine = Engine(weight: URL(fileURLWithPath: CommandLine.arguments[1]), dataDirectory: directory)
let sessions = [Session(engine: engine), Session(engine: engine)]
let words = ["ka", "ki", "kyou", "ha", "tenki", "n", "desu", "a", "to", "kao", "sh", "tt", ",", ".", "z", "A", "Google", "3"]
let keys: [Key] = [.space(shift: false), .space(shift: false), .enter, .escape, .backspace, .backspace, .tab, .up, .katakana]
var log: [String] = []
for step in 0..<Int(CommandLine.arguments[3])! {
    let session = sessions[Int.random(in: 0..<10, using: &random) == 0 ? 1 : 0]
    let input: [Key] = Bool.random(using: &random)
        ? words.randomElement(using: &random)!.map { .character($0) }
        : [keys.randomElement(using: &random)!]
    for key in input {
        log.append("\(step):\(key == .space(shift: false) ? "space" : "\(key)") [\(session.markedText)]")
        if log.count > 25 { log.removeFirst() }
        try! log.joined(separator: "\n").write(toFile: "/private/tmp/claude-501/s/669917016720/scratchpad/fuzz-\(CommandLine.arguments[2]).log", atomically: false, encoding: .utf8)
        _ = session.handle(key)
    }
}
try? FileManager.default.removeItem(at: directory)
print("落ちなかった")
