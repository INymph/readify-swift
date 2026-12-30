import Foundation

struct Book: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var title: String
    var fileName: String
    var addedAt: Date = Date()
    var lastChapter: Int = 0
    /// 章节内字符偏移，用来在字号/行距变化后大致回到原来的位置
    var lastChar: Int = 0
}

struct Chapter: Identifiable, Hashable {
    var id: Int { index }
    let index: Int
    let title: String
    let content: String
    /// 章节正文在整本书（规范化后）中的起始字符偏移
    let start: Int
}
