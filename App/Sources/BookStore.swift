import Foundation
import Combine
import CoreFoundation

@MainActor
final class BookStore: ObservableObject {
    @Published var books: [Book] = []

    static let rootDirectory: URL = {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent("Readify", isDirectory: true)
    }()
    static let booksDirectory: URL = rootDirectory.appendingPathComponent("books", isDirectory: true)
    private static let indexURL: URL = rootDirectory.appendingPathComponent("index.json")

    init() {
        try? FileManager.default.createDirectory(at: Self.booksDirectory, withIntermediateDirectories: true)
        load()
    }

    private func load() {
        guard let data = try? Data(contentsOf: Self.indexURL) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let list = try? decoder.decode([Book].self, from: data) {
            books = list
        }
    }

    private func persist() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(books) {
            try? data.write(to: Self.indexURL, options: .atomic)
        }
    }

    func update(_ book: Book) {
        guard let i = books.firstIndex(where: { $0.id == book.id }) else { return }
        if books[i] != book {
            books[i] = book
            persist()
        }
    }

    func delete(_ book: Book) {
        try? FileManager.default.removeItem(at: fileURL(for: book))
        books.removeAll { $0.id == book.id }
        persist()
    }

    func fileURL(for book: Book) -> URL {
        Self.booksDirectory.appendingPathComponent(book.fileName)
    }

    func fullText(for book: Book) -> String {
        guard let data = try? Data(contentsOf: fileURL(for: book)) else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }

    @discardableResult
    func importBook(from url: URL) -> Book? {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else { return nil }
        let text = Self.decode(data)
        guard !text.isEmpty else { return nil }
        let id = UUID()
        let name = id.uuidString + ".txt"
        let dest = Self.booksDirectory.appendingPathComponent(name)
        do {
            try Data(text.utf8).write(to: dest, options: .atomic)
        } catch {
            return nil
        }
        let title = url.deletingPathExtension().lastPathComponent
        let book = Book(id: id, title: title, fileName: name)
        books.insert(book, at: 0)
        persist()
        return book
    }

    /// 自动识别 UTF-8 / GB18030（国标 TXT 小说常见）/ UTF-16
    static func decode(_ data: Data) -> String {
        if let s = String(data: data, encoding: .utf8), !s.isEmpty { return s }
        let gbRaw = CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue))
        if let s = String(data: data, encoding: String.Encoding(rawValue: gbRaw)) { return s }
        if let s = String(data: data, encoding: .utf16) { return s }
        return String(decoding: data, as: UTF8.self)
    }
}
