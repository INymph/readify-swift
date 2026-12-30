import SwiftUI
import UniformTypeIdentifiers

struct LibraryView: View {
    @EnvironmentObject var store: BookStore
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var speaker: SpeakerCoordinator

    @State private var importing = false
    @State private var showSettings = false
    @State private var importError: String?

    var body: some View {
        NavigationStack {
            Group {
                if store.books.isEmpty {
                    EmptyShelf()
                } else {
                    List {
                        ForEach(store.books) { book in
                            NavigationLink {
                                ReaderView(book: book)
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(book.title)
                                        .font(.headline)
                                        .lineLimit(1)
                                    Text("上次读到 第 \(book.lastChapter + 1) 章")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .padding(.vertical, 2)
                            }
                        }
                        .onDelete { idx in
                            idx.map { store.books[$0] }.forEach { store.delete($0) }
                        }
                    }
                }
            }
            .navigationTitle("书架")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        importing = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
            }
            .fileImporter(
                isPresented: $importing,
                allowedContentTypes: [.plainText, .text],
                allowsMultipleSelection: true
            ) { result in
                handleImport(result)
            }
            .alert("导入提示", isPresented: Binding(
                get: { importError != nil },
                set: { if !$0 { importError = nil } }
            )) {
                Button("好", role: .cancel) {}
            } message: {
                Text(importError ?? "")
            }
        }
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let e):
            importError = e.localizedDescription
        case .success(let urls):
            var ok = 0
            var failed = 0
            for u in urls {
                if store.importBook(from: u) != nil { ok += 1 } else { failed += 1 }
            }
            if failed > 0 {
                importError = "已导入 \(ok) 个，另有 \(failed) 个失败（仅支持 TXT 纯文本）"
            }
        }
    }
}

struct EmptyShelf: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "books.vertical")
                .font(.system(size: 52))
                .foregroundStyle(.secondary)
            Text("书架是空的")
                .font(.title3)
            Text("点右上角 + 导入 TXT 小说；也可以在「文件」App 里把 TXT 放到 我的 iPhone → Readify")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 36)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
