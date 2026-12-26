import Foundation
import IMECore

let directory = FileManager.default.temporaryDirectory.appendingPathComponent("iikanjikey-selftest-\(UUID().uuidString)")
let engine = Engine(weight: URL(fileURLWithPath: CommandLine.arguments[1]), dataDirectory: directory, learns: false)
engine.warmUp()

var failures = 0
func check(_ name: String, _ ok: Bool, _ detail: String) {
    if !ok { failures += 1 }
    print("\(ok ? "○" : "×") \(name): \(detail)")
}

func type(_ roman: String, context: String = "") -> (Session, String) {
    let session = Session(engine: engine)
    var committed = ""
    for c in roman { committed += session.handle(.character(c), context: context).commit }
    return (session, committed)
}

var (s, _) = type("ki-")
check("予測", s.items.prefix(9).contains { $0.text == "キーボード" }, s.items.prefix(9).map(\.text).joined(separator: " "))

(s, _) = type("kaitousuru", context: "冷凍庫の肉を")
_ = s.handle(.space(shift: false))
check("文脈変換", s.markedText == "解凍する", s.markedText)
let committed = s.handle(.enter).commit
check("確定", committed == "解凍する" && s.isEmpty, committed)

(s, _) = type("kao")
_ = s.handle(.space(shift: false))
check("絵文字（かお）", s.items.prefix(9).contains { $0.text.unicodeScalars.first?.properties.isEmojiPresentation == true }, s.items.prefix(12).map(\.text).joined(separator: " "))
check("顔文字は出ない", !s.items.contains { $0.text == "(^_^)" }, "")
for word in ["inu", "hana", "ha-to", "warai"] {
    let (t, _) = type(word)
    _ = t.handle(.space(shift: false))
    print("\(word): \(t.items.prefix(9).map(\.text).joined(separator: " "))")
}

(s, _) = type("honnz.zl,")
check("記号", s.markedText == "ほん…→、", s.markedText)

(s, _) = type("hon")
check("末尾のn", s.commitAll() == "ほん", "ほん")

(s, _) = type("toukyou")
_ = s.handle(.katakana)
check("カタカナ確定", s.isEmpty, "")

(s, _) = type("a")
_ = s.handle(.backspace)
check("全部消す", s.isEmpty && s.items.isEmpty, "")

let idle = Session(engine: engine)
check("未入力のSpaceは素通し", !idle.handle(.space(shift: false)).handled, "")
for roman in ["3nin", "1kaime", "2026nen12gatu", "5ji30pun", "100en"] {
    if roman.hasPrefix("2026") {
        let (u, _) = type(roman)
        _ = u.handle(.space(shift: false))
        check("年月", u.markedText == "2026年12月", u.markedText)
    }
    let (t, _) = type(roman)
    _ = t.handle(.space(shift: false))
    check("数字から変換 \(roman)", t.isSelecting && t.markedText.first?.isNumber == true, t.items.prefix(5).map(\.text).joined(separator: " "))
}

(s, _) = type("kyouhaiitenkidesune.asitamoharerudesyouka")
let start = Date()
_ = s.handle(.space(shift: false))
var sentence = ""
while !s.isEmpty { sentence += s.handle(.enter).commit }
check("長文を最後まで確定", !sentence.isEmpty, "\(sentence) (\(Int(Date().timeIntervalSince(start) * 1000)) ms)")

(s, _) = type("kyou")
var times: [Int] = []
for c in "haiitenkidesune" {
    let t = Date(); _ = s.handle(.character(c)); times.append(Int(Date().timeIntervalSince(t) * 1000))
}
print("1打鍵の予測時間 中央値 \(times.sorted()[times.count / 2]) ms 最大 \(times.max()!) ms")

(s, _) = type("arigatpu")
print("打ち間違い arigatpu: \(s.items.prefix(9).map(\.text))")

for (name, key) in [("Esc", Key.escape), ("Delete", Key.backspace)] {
    for word in ["kaitousuru", "kyouhaiitenkidesune", "kao", "toukyou"] {
        print("変換して\(name)で戻る: \(word)"); fflush(stdout)
        let (t, _) = type(word)
        _ = t.handle(.space(shift: false))
        _ = t.handle(key)
        check("\(name)後はひらがなに戻る", !t.isSelecting, t.markedText)
        let before = t.markedText.count
        _ = t.handle(.backspace)
        check("続けてDeleteで1文字消える", t.markedText.count == before - 1, t.markedText)
        _ = t.handle(.space(shift: false))
        _ = t.commitAll()
    }
}

for (roman, expected) in [("Android", "Android"), ("Google", "Google"), ("Androidya", "Androidや"),
                          ("AndroidyaGooglenado", "AndroidやGoogleなど"), ("Googledesu", "Googleです"),
                          ("Androidnoapuri", "Androidのアプリ"), ("Toyota", "Toyota"), ("GitHub", "GitHub")] {
    let (t, _) = type(roman)
    check("英語 \(roman)", t.markedText == expected, t.markedText)
}
(s, _) = type("Google")
_ = s.handle(.space(shift: false))
check("英語の確定", s.handle(.enter).commit == "Google" && s.isEmpty, "")
let (mixed, before) = type("kyouhaGoogle")
check("日本語の後に英語", before + mixed.commitAll() == "今日はGoogle", before)
let (dotted, head) = type("Google.")
check("英語の後の句点", head + dotted.commitAll() == "Google。", head)

for word in ["kaitousuru", "Google"] {
    let (t, _) = type(word)
    _ = t.handle(.space(shift: false))
    let picked = t.items[1].text
    let number = t.handle(.character("2"))
    check("番号は選ぶだけ \(word)", number.commit.isEmpty && number.handled && !t.isEmpty && t.selection == 1, t.markedText)
    let enter = t.handle(.enter)
    check("次のEnterはIMEで確定", enter.handled && enter.commit == picked, enter.commit)
}

try? FileManager.default.removeItem(at: directory)
print(failures == 0 ? "すべて成功" : "失敗 \(failures) 件")
