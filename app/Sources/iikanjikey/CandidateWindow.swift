import AppKit

/// 入力位置の下に出す、フォーカスを奪わない候補一覧
final class CandidateWindow {
    private let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
    private let label = NSTextField(labelWithString: "")

    init() {
        panel.level = .popUpMenu
        panel.hasShadow = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        let box = NSBox()
        box.boxType = .custom
        box.fillColor = .windowBackgroundColor
        box.borderColor = .separatorColor
        box.cornerRadius = 6
        box.contentViewMargins = .zero
        label.maximumNumberOfLines = 10
        box.contentView?.addSubview(label)
        panel.contentView = box
        panel.backgroundColor = .clear
        panel.isOpaque = false
    }

    /// - Parameter selection: nil なら予測表示（どれも選んでいない）
    func show(_ words: [String], selection: Int?, footer: String, below cursor: NSRect) {
        let text = NSMutableAttributedString()
        for (i, word) in words.enumerated() {
            var attributes: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 15), .foregroundColor: NSColor.labelColor,
            ]
            if i == selection {
                attributes[.backgroundColor] = NSColor.selectedContentBackgroundColor
                attributes[.foregroundColor] = NSColor.white
            }
            let number = selection == nil ? "" : "\(i + 1) "
            text.append(NSAttributedString(string: (i == 0 ? "" : "\n") + " \(number)\(word) ", attributes: attributes))
        }
        text.append(NSAttributedString(string: "\n \(footer) ", attributes: [
            .font: NSFont.systemFont(ofSize: 10), .foregroundColor: NSColor.secondaryLabelColor,
        ]))
        label.attributedStringValue = text
        label.sizeToFit()

        let size = NSSize(width: max(label.frame.width, 120) + 8, height: label.frame.height + 8)
        label.setFrameOrigin(NSPoint(x: 4, y: 4))
        var origin = NSPoint(x: cursor.minX, y: cursor.minY - size.height - 4)
        if let screen = NSScreen.screens.first(where: { $0.frame.contains(cursor.origin) }) ?? NSScreen.main {
            let visible = screen.visibleFrame
            if origin.y < visible.minY { origin.y = cursor.maxY + 4 }
            origin.x = min(max(origin.x, visible.minX), visible.maxX - size.width)
        }
        panel.setFrame(NSRect(origin: origin, size: size), display: true)
        panel.orderFrontRegardless()
    }

    func hide() {
        panel.orderOut(nil)
    }
}
