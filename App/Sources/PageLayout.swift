import CoreGraphics
import Foundation

enum PageLayout {
    /// 根据可用区域粗略估算每页能放多少字（中文全角字符按 1 字宽计）
    static func charsPerPage(size: CGSize, fontSize: CGFloat, lineSpacing: CGFloat) -> Int {
        let usableWidth = max(size.width - 40, 120)
        let usableHeight = max(size.height - 130, 120)
        let charWidth = fontSize * 1.02
        let lineHeight = (fontSize + lineSpacing) * 1.28
        let perLine = max(6, Int(usableWidth / charWidth))
        let lines = max(3, Int(usableHeight / lineHeight))
        return perLine * lines
    }

    static func paginate(_ text: String, charsPerPage: Int) -> [String] {
        let chars = Array(text)
        if chars.isEmpty { return [""] }
        let cap = max(charsPerPage, 40)
        var pages: [String] = []
        var i = 0
        while i < chars.count {
            var end = min(i + cap, chars.count)
            if end < chars.count {
                let c = chars[end]
                if c.isLetter || c.isNumber {
                    var back = end
                    var steps = 0
                    while back > i && steps < 16 && (chars[back - 1].isLetter || chars[back - 1].isNumber) {
                        back -= 1
                        steps += 1
                    }
                    if back > i { end = back }
                }
            }
            var start = i
            while start + 1 < end && (chars[start] == "\n" || chars[start] == " ") { start += 1 }
            pages.append(String(chars[start..<end]))
            i = end
        }
        return pages
    }
}
