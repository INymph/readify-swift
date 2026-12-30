import SwiftUI

struct ReaderView: View {
    @EnvironmentObject var store: BookStore
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var speaker: SpeakerCoordinator

    @State private var book: Book
    @State private var chapters: [Chapter] = []
    @State private var chapterIndex = 0
    @State private var pages: [String] = [""]
    @State private var pageIndex = 0
    @State private var perPage = 300
    @State private var lastSize: CGSize = .zero
    @State private var loaded = false

    @State private var showSettings = false
    @State private var showChapters = false

    init(book: Book) {
        _book = State(initialValue: book)
    }

    var body: some View {
        GeometryReader { geo in
            pageView
                .background(settings.theme.background.ignoresSafeArea())
                .onAppear {
                    if !loaded {
                        loaded = true
                        openBook(size: geo.size)
                    }
                }
                .onChange(of: geo.size) { newSize in
                    guard loaded else { return }
                    if abs(newSize.width - lastSize.width) > 0.5 || abs(newSize.height - lastSize.height) > 0.5 {
                        relayout(size: newSize, keepCharOffset: currentCharOffset)
                    }
                }
                .onChange(of: settings.fontSize) { _ in
                    relayout(size: lastSize, keepCharOffset: currentCharOffset)
                }
                .onChange(of: settings.lineSpacing) { _ in
                    relayout(size: lastSize, keepCharOffset: currentCharOffset)
                }
        }
        .navigationBarTitleDisplayMode(.inline)
        .navigationTitle(chapters.isEmpty ? book.title : chapters[min(chapterIndex, chapters.count - 1)].title)
        .toolbar {
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                Button {
                    showChapters = true
                } label: {
                    Image(systemName: "list.bullet")
                }
                Button {
                    showSettings = true
                } label: {
                    Image(systemName: "gearshape")
                }
            }
        }
        .safeAreaInset(edge: .bottom) { bottomBar }
        .sheet(isPresented: $showSettings) {
            SettingsView()
        }
        .sheet(isPresented: $showChapters) {
            ChaptersSheet(chapters: chapters, current: chapterIndex) { idx in
                showChapters = false
                gotoChapter(idx)
            }
        }
        .onDisappear {
            speaker.onFinish = nil
            speaker.stop()
        }
    }

    // MARK: - Subviews

    private var pageView: some View {
        TabView(selection: $pageIndex) {
            ForEach(Array(pages.enumerated()), id: \.offset) { idx, text in
                ScrollView {
                    Text(text)
                        .font(.system(size: CGFloat(settings.fontSize)))
                        .foregroundColor(settings.theme.foreground)
                        .lineSpacing(CGFloat(settings.lineSpacing))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 20)
                        .padding(.top, 10)
                        .padding(.bottom, 24)
                }
                .tag(idx)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .onChange(of: pageIndex) { _ in
            saveProgress()
        }
    }

    private var bottomBar: some View {
        HStack(spacing: 16) {
            Button {
                if speaker.isSpeaking { stopSpeak() } else { startSpeak() }
            } label: {
                Image(systemName: speaker.isSpeaking ? "stop.circle.fill" : "play.circle.fill")
                    .font(.system(size: 30))
            }
            Spacer()
            VStack(spacing: 2) {
                Text("第 \(pageIndex + 1) / \(max(pages.count, 1)) 页")
                    .font(.caption2)
                Text("\(chapterIndex + 1) / \(max(chapters.count, 1)) 章")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                gotoChapter(chapterIndex - 1)
            } label: {
                Image(systemName: "arrow.left.to.line")
            }
            .disabled(chapterIndex <= 0)
            Button {
                gotoChapter(chapterIndex + 1)
            } label: {
                Image(systemName: "arrow.right.to.line")
            }
            .disabled(chapterIndex >= chapters.count - 1)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
        .background(settings.theme.background.opacity(0.95))
    }

    // MARK: - 逻辑

    private var currentCharOffset: Int {
        let count = chapters.isEmpty ? 0 : chapters[chapterIndex].content.count
        return min(pageIndex * perPage, max(count - 1, 0))
    }

    private func openBook(size: CGSize) {
        let text = store.fullText(for: book)
        chapters = ChapterParser.parse(text)
        chapterIndex = min(max(book.lastChapter, 0), max(chapters.count - 1, 0))
        if size.width > 10 && size.height > 10 { lastSize = size }
        perPage = PageLayout.charsPerPage(size: size, fontSize: CGFloat(settings.fontSize), lineSpacing: CGFloat(settings.lineSpacing))
        if !chapters.isEmpty {
            pages = PageLayout.paginate(chapters[chapterIndex].content, charsPerPage: perPage)
            pageIndex = min(max(book.lastChar / max(perPage, 1), 0), pages.count - 1)
        }
    }

    private func relayout(size: CGSize, keepCharOffset: Int) {
        guard !chapters.isEmpty, size.width > 10, size.height > 10 else { return }
        lastSize = size
        perPage = PageLayout.charsPerPage(size: size, fontSize: CGFloat(settings.fontSize), lineSpacing: CGFloat(settings.lineSpacing))
        pages = PageLayout.paginate(chapters[chapterIndex].content, charsPerPage: perPage)
        pageIndex = min(max(keepCharOffset / max(perPage, 1), 0), pages.count - 1)
    }

    private func gotoChapter(_ idx: Int) {
        guard idx >= 0, idx < chapters.count else { return }
        stopSpeak()
        chapterIndex = idx
        let size = lastSize.width > 10 ? lastSize : CGSize(width: 390, height: 700)
        perPage = PageLayout.charsPerPage(size: size, fontSize: CGFloat(settings.fontSize), lineSpacing: CGFloat(settings.lineSpacing))
        pages = PageLayout.paginate(chapters[idx].content, charsPerPage: perPage)
        pageIndex = 0
        saveProgress()
    }

    private func saveProgress() {
        var b = book
        b.lastChapter = chapterIndex
        b.lastChar = pageIndex * perPage
        book = b
        store.update(b)
    }

    private func startSpeak() {
        guard !pages.isEmpty else { return }
        speaker.lastError = nil
        speaker.onFinish = { advanceAfterSpeak() }
        speakCurrentPage()
    }

    private func speakCurrentPage() {
        guard pages.indices.contains(pageIndex) else { return }
        let text = pages[pageIndex].trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty {
            advanceAfterSpeak()
            return
        }
        if settings.engineIndex == 1 {
            speaker.speakKokoro(text, speed: settings.kokoroSpeed, sid: settings.kokoroSid)
        } else {
            speaker.speakSystem(text, rate: settings.rate, pitch: settings.pitch)
        }
    }

    private func advanceAfterSpeak() {
        if pageIndex + 1 < pages.count {
            pageIndex += 1
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { speakCurrentPage() }
        } else if chapterIndex + 1 < chapters.count {
            chapterIndex += 1
            let size = lastSize.width > 10 ? lastSize : CGSize(width: 390, height: 700)
            perPage = PageLayout.charsPerPage(size: size, fontSize: CGFloat(settings.fontSize), lineSpacing: CGFloat(settings.lineSpacing))
            pages = PageLayout.paginate(chapters[chapterIndex].content, charsPerPage: perPage)
            pageIndex = 0
            saveProgress()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { speakCurrentPage() }
        } else {
            speaker.onFinish = nil
        }
    }

    private func stopSpeak() {
        speaker.onFinish = nil
        speaker.stop()
    }
}

struct ChaptersSheet: View {
    let chapters: [Chapter]
    let current: Int
    let onPick: (Int) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(chapters) { c in
                Button {
                    onPick(c.index)
                } label: {
                    HStack {
                        Text(c.title)
                            .lineLimit(1)
                            .foregroundColor(.primary)
                        Spacer()
                        if c.index == current {
                            Image(systemName: "checkmark")
                                .foregroundColor(.accentColor)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
            .navigationTitle("目录（\(chapters.count) 章）")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("关闭") { dismiss() }
                }
            }
        }
    }
}
