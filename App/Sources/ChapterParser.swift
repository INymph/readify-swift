import Foundation

/// 把 TXT 全文拆成章节。支持「第X章 / 第X节 / 第X回 / 第X卷 / 卷X / Chapter N」，
/// 都找不到时按固定字数切分，保证任何 TXT 都能读。
enum ChapterParser {

    private static let headingPatterns: [NSRegularExpression] = [
        #"^\s*第[0-9０-９零一二三四五六七八九十百千万两〇]{1,10}[章节回卷集部篇](?:[\s:：、.．\-—].{0,30})?$"#,
        #"^\s*(?:Chapter|CHAPTER)\s+\d+(?:[\s:：.\-].{0,30})?$"#,
        #"^\s*卷[0-9０-９零一二三四五六七八九十百千]{1,10}(?:[\s:：、.．\-].{0,30})?$"#,
        #"^\s*[0-9０-９]{1,4}[、.．]\s*\S.{0,24}$"#
    ].map { try! NSRegularExpression(pattern: $0) }

    static let fallbackChunkSize = 3000

    static func normalize(_ text: String) -> String {
        text.replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
    }

    static func isHeading(_ line: String) -> Bool {
        let t = line.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty, t.count <= 32 else { return false }
        let range = NSRange(t.startIndex..., in: t)
        for re in headingPatterns {
            if re.firstMatch(in: t, options: [], range: range) != nil {
                // 纯数字开头的段落（如 "1. 首先..."）容易误判，要求不含句号逗号等长句标点
                if re == headingPatterns.last {
                    if t.contains("。") || t.contains("，") || t.contains("；") { return false }
                }
                return true
            }
        }
        return false
    }

    static func parse(_ text: String) -> [Chapter] {
        let normalized = normalize(text)
        let lines = normalized.components(separatedBy: "\n")

        struct Raw {
            var title: String
            var lines: [String]
            var start: Int
        }
        var raws: [Raw] = []
        var cursor = 0
        var pendingPreamble: [(String, Int)] = []

        for line in lines {
            let lineLen = line.count + 1   // +1 换行符
            if isHeading(line) {
                let t = line.trimmingCharacters(in: .whitespaces)
                raws.append(Raw(title: t, lines: [], start: cursor + lineLen))
            } else {
                if raws.isEmpty {
                    pendingPreamble.append((line, lineLen))
                } else {
                    raws[raws.count - 1].lines.append(line)
                }
            }
            cursor += lineLen
        }

        if raws.count >= 2 {
            var chapters: [Chapter] = []
            for (i, r) in raws.enumerated() {
                var body = r.lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
                if i == 0 && !pendingPreamble.isEmpty {
                    let pre = pendingPreamble.map { $0.0 }.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
                    if !pre.isEmpty { body = pre + "\n\n" + body }
                }
                if body.isEmpty { body = r.title }
                chapters.append(Chapter(index: i, title: r.title, content: body, start: r.start))
            }
            return chapters
        }

        // 没有可靠章节标题 → 按固定字数切分
        let chars = Array(normalized)
        guard !chars.isEmpty else {
            return [Chapter(index: 0, title: "正文", content: "", start: 0)]
        }
        var result: [Chapter] = []
        var i = 0
        var n = 1
        while i < chars.count {
            let end = min(i + fallbackChunkSize, chars.count)
            let body = String(chars[i..<end]).trimmingCharacters(in: .whitespacesAndNewlines)
            result.append(Chapter(index: result.count, title: "第\(n)节", content: body, start: i))
            i = end
            n += 1
        }
        return result
    }
}
