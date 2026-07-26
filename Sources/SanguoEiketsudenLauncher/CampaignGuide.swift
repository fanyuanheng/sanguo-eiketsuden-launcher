import AppKit
import Foundation
import SwiftUI

enum CampaignGuide {
    static let windowID = "campaign-guide"
    static let resourceName = "CampaignGuide"
    static let sourceURL = URL(
        string: "https://games.sina.com.cn/t/h/2005-03-01/1895.shtml"
    )!
    static let sourceName = "新浪遊戲"
    static let publishedYear = "2005"

    static func markdownURL(bundle: Bundle = .main) -> URL? {
        if let bundledURL = bundle.url(
            forResource: resourceName,
            withExtension: "md"
        ) {
            return bundledURL
        }

        let developmentURL = URL(
            fileURLWithPath: FileManager.default.currentDirectoryPath
        )
        .appendingPathComponent("Resources", isDirectory: true)
        .appendingPathComponent("\(resourceName).md")

        return FileManager.default.fileExists(atPath: developmentURL.path)
            ? developmentURL
            : nil
    }

    static func loadMarkdown(bundle: Bundle = .main) throws -> String {
        guard let url = markdownURL(bundle: bundle) else {
            throw CampaignGuideError.resourceMissing
        }
        return try String(contentsOf: url, encoding: .utf8)
    }
}

enum CampaignGuideError: Error, LocalizedError {
    case resourceMissing
    case emptyDocument

    var errorDescription: String? {
        switch self {
        case .resourceMissing:
            return "此應用程式缺少離線攻略手冊。"
        case .emptyDocument:
            return "離線攻略手冊沒有可讀取的條目。"
        }
    }
}

struct CampaignGuideEntry: Identifiable, Equatable {
    let id: String
    let chapter: String
    let title: String
    let markdown: String

    func matches(_ query: String) -> Bool {
        let foldedQuery = query.folding(
            options: [.caseInsensitive, .diacriticInsensitive],
            locale: .current
        )
        return [chapter, title, markdown].contains { value in
            value.folding(
                options: [.caseInsensitive, .diacriticInsensitive],
                locale: .current
            )
            .contains(foldedQuery)
        }
    }
}

struct CampaignGuideChapter: Identifiable, Equatable {
    let id: String
    let title: String
    let entries: [CampaignGuideEntry]
}

struct CampaignGuideDocument: Equatable {
    let title: String
    let chapters: [CampaignGuideChapter]

    var entries: [CampaignGuideEntry] {
        chapters.flatMap(\.entries)
    }

    static func parse(_ markdown: String) throws -> CampaignGuideDocument {
        var documentTitle = "戰役攻略手冊"
        var chapterTitle: String?
        var entryTitle: String?
        var entryLines: [String] = []
        var chapterEntries: [CampaignGuideEntry] = []
        var chapters: [CampaignGuideChapter] = []

        func cleanHeading(_ line: String, prefix: String) -> String {
            String(line.dropFirst(prefix.count))
                .trimmingCharacters(in: .whitespaces)
        }

        func entryID(chapter: String, title: String, index: Int) -> String {
            "\(chapters.count)-\(index)-\(chapter)-\(title)"
        }

        func makeEntry(
            chapter: String,
            title: String,
            lines: [String],
            index: Int
        ) -> CampaignGuideEntry {
            CampaignGuideEntry(
                id: entryID(chapter: chapter, title: title, index: index),
                chapter: chapter,
                title: title,
                markdown: lines
                    .drop(while: { $0.trimmingCharacters(in: .whitespaces).isEmpty })
                    .reversed()
                    .drop(while: { $0.trimmingCharacters(in: .whitespaces).isEmpty })
                    .reversed()
                    .joined(separator: "\n")
            )
        }

        func flushEntry() {
            guard let chapter = chapterTitle, let title = entryTitle else {
                entryLines = []
                return
            }
            chapterEntries.append(
                makeEntry(
                    chapter: chapter,
                    title: title,
                    lines: entryLines,
                    index: chapterEntries.count
                )
            )
            entryTitle = nil
            entryLines = []
        }

        func flushChapter() {
            flushEntry()
            guard let chapter = chapterTitle, !chapterEntries.isEmpty else {
                chapterEntries = []
                return
            }
            chapters.append(
                CampaignGuideChapter(
                    id: "\(chapters.count)-\(chapter)",
                    title: chapter,
                    entries: chapterEntries
                )
            )
            chapterEntries = []
        }

        for line in markdown.components(separatedBy: .newlines) {
            if line.hasPrefix("### ") {
                flushEntry()
                entryTitle = cleanHeading(line, prefix: "### ")
            } else if line.hasPrefix("## ") {
                flushChapter()
                chapterTitle = cleanHeading(line, prefix: "## ")
            } else if line.hasPrefix("# ") {
                documentTitle = cleanHeading(line, prefix: "# ")
            } else if entryTitle != nil {
                entryLines.append(line)
            }
        }
        flushChapter()

        guard !chapters.isEmpty else {
            throw CampaignGuideError.emptyDocument
        }
        return CampaignGuideDocument(title: documentTitle, chapters: chapters)
    }
}

@MainActor
final class CampaignGuideController: ObservableObject {
    @Published var searchText = ""
    @Published var selectedEntryID: CampaignGuideEntry.ID?
    @Published private(set) var document: CampaignGuideDocument?
    @Published private(set) var errorMessage: String?

    init(markdown: String? = nil) {
        do {
            let source = try markdown ?? CampaignGuide.loadMarkdown()
            let document = try CampaignGuideDocument.parse(source)
            self.document = document
            selectedEntryID = document.entries.first?.id
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    var filteredChapters: [CampaignGuideChapter] {
        guard let document else {
            return []
        }
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else {
            return document.chapters
        }

        return document.chapters.compactMap { chapter in
            let entries = chapter.entries.filter { $0.matches(query) }
            guard !entries.isEmpty else {
                return nil
            }
            return CampaignGuideChapter(
                id: chapter.id,
                title: chapter.title,
                entries: entries
            )
        }
    }

    var selectedEntry: CampaignGuideEntry? {
        let visibleEntries = filteredChapters.flatMap(\.entries)
        return visibleEntries.first { $0.id == selectedEntryID }
            ?? visibleEntries.first
    }

    var visibleEntryCount: Int {
        filteredChapters.reduce(0) { $0 + $1.entries.count }
    }

    func selectFirstVisibleEntry() {
        guard let first = filteredChapters.first?.entries.first else {
            return
        }
        selectedEntryID = first.id
    }

    func openSource() {
        NSWorkspace.shared.open(CampaignGuide.sourceURL)
    }
}

struct CampaignGuideView: View {
    @StateObject private var controller = CampaignGuideController()
    @State private var staysVisible = true

    var body: some View {
        VStack(spacing: 0) {
            guideHeader
            guideToolbar

            if let error = controller.errorMessage {
                guideError(error)
            } else {
                guideReader
            }

            guideFooter
        }
        .frame(minWidth: 640, minHeight: 620)
        .background(SanguoPalette.ink)
        .preferredColorScheme(.dark)
        .background(
            GuideWindowLevelAccessor(staysVisible: staysVisible)
                .frame(width: 0, height: 0)
        )
        .onChange(of: controller.searchText) { _ in
            controller.selectFirstVisibleEntry()
        }
    }

    private var guideHeader: some View {
        HStack(spacing: 15) {
            Text("攻略")
                .font(.custom("STSong", size: 13).weight(.bold))
                .foregroundStyle(SanguoPalette.lacquer)
                .frame(width: 38, height: 38)
                .overlay {
                    Rectangle()
                        .stroke(SanguoPalette.lacquer, lineWidth: 2)
                        .padding(2)
                }
                .rotationEffect(.degrees(-2))

            VStack(alignment: .leading, spacing: 4) {
                Text("戰役攻略手冊")
                    .font(.custom("STSong", size: 11).weight(.bold))
                    .tracking(1.4)
                    .foregroundStyle(SanguoPalette.bronze)
                Text(controller.document?.title ?? "三國志英傑傳")
                    .font(.custom("STSong", size: 19).weight(.semibold))
                    .foregroundStyle(SanguoPalette.paperLight)
                    .lineLimit(1)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 4) {
                Text("離線整理版")
                    .font(.custom("STSong", size: 10).weight(.bold))
                    .tracking(1)
                    .foregroundStyle(SanguoPalette.jade)
                Text("供遊戲時並排查閱")
                    .font(.custom("STSong", size: 10).weight(.semibold))
                    .foregroundStyle(SanguoPalette.parchment.opacity(0.62))
            }
        }
        .padding(.horizontal, 18)
        .frame(height: 66)
        .background(SanguoPalette.ink)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(SanguoPalette.bronze.opacity(0.58))
                .frame(height: 1)
        }
    }

    private var guideToolbar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(SanguoPalette.parchment.opacity(0.42))
                TextField(
                    "搜尋戰場、武將、道具、目標⋯",
                    text: $controller.searchText
                )
                .textFieldStyle(.plain)
                .font(.system(size: 11))
                .foregroundStyle(SanguoPalette.paperLight)

                if !controller.searchText.isEmpty {
                    Button {
                        controller.searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(SanguoPalette.ash)
                }
            }
            .padding(.horizontal, 10)
            .frame(width: 270, height: 27)
            .background(SanguoPalette.ink)
            .overlay {
                Rectangle()
                    .stroke(SanguoPalette.ash.opacity(0.35), lineWidth: 1)
            }

            Text("\(controller.visibleEntryCount) 條")
                .font(.system(size: 7, weight: .bold, design: .monospaced))
                .tracking(0.8)
                .foregroundStyle(SanguoPalette.parchment.opacity(0.38))

            Spacer()

            Toggle("保持置頂", isOn: $staysVisible)
                .toggleStyle(.checkbox)
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(SanguoPalette.parchment.opacity(0.62))

            Button("查看原文") {
                controller.openSource()
            }
            .buttonStyle(.plain)
            .font(.system(size: 8, weight: .bold, design: .monospaced))
            .tracking(0.8)
            .foregroundStyle(SanguoPalette.bronze)
            .help("在瀏覽器中開啟資料來源")
        }
        .padding(.horizontal, 13)
        .frame(height: 42)
        .background(SanguoPalette.soot)
    }

    private var guideReader: some View {
        HSplitView {
            guideIndex
                .frame(minWidth: 205, idealWidth: 225, maxWidth: 285)
            guidePage
                .frame(minWidth: 420)
        }
        .background(SanguoPalette.parchment)
    }

    private var guideIndex: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if controller.filteredChapters.isEmpty {
                    Text("找不到符合條目")
                        .font(.custom("STSong", size: 10).weight(.bold))
                        .tracking(1)
                        .foregroundStyle(SanguoPalette.parchment.opacity(0.38))
                        .padding(18)
                }

                ForEach(controller.filteredChapters) { chapter in
                    Text(chapter.title.uppercased())
                        .font(.system(size: 7, weight: .bold, design: .monospaced))
                        .tracking(1.1)
                        .foregroundStyle(SanguoPalette.bronze)
                        .padding(.horizontal, 14)
                        .padding(.top, 16)
                        .padding(.bottom, 7)

                    ForEach(chapter.entries) { entry in
                        Button {
                            controller.selectedEntryID = entry.id
                        } label: {
                            HStack(spacing: 8) {
                                Rectangle()
                                    .fill(
                                        controller.selectedEntry?.id == entry.id
                                            ? SanguoPalette.lacquer
                                            : Color.clear
                                    )
                                    .frame(width: 2)
                                Text(entry.title)
                                    .font(.system(size: 10, weight: .medium))
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                                Spacer(minLength: 0)
                            }
                            .foregroundStyle(
                                controller.selectedEntry?.id == entry.id
                                    ? SanguoPalette.paperLight
                                    : SanguoPalette.parchment.opacity(0.64)
                            )
                            .padding(.vertical, 7)
                            .padding(.leading, 10)
                            .padding(.trailing, 8)
                            .background(
                                controller.selectedEntry?.id == entry.id
                                    ? SanguoPalette.soot
                                    : Color.clear
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.bottom, 18)
        }
        .background(SanguoPalette.ink)
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(SanguoPalette.bronze.opacity(0.35))
                .frame(width: 1)
        }
    }

    @ViewBuilder
    private var guidePage: some View {
        if let entry = controller.selectedEntry {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text(entry.chapter.uppercased())
                        .font(.system(size: 8, weight: .bold, design: .monospaced))
                        .tracking(1.35)
                        .foregroundStyle(SanguoPalette.lacquer.opacity(0.78))

                    Text(entry.title)
                        .font(.custom("STSong", size: 27).weight(.semibold))
                        .foregroundStyle(SanguoPalette.ink)
                        .padding(.top, 8)
                        .textSelection(.enabled)

                    HStack(spacing: 8) {
                        Rectangle()
                            .fill(SanguoPalette.lacquer)
                            .frame(width: 42, height: 2)
                        Rectangle()
                            .fill(SanguoPalette.bronze.opacity(0.42))
                            .frame(height: 1)
                    }
                    .padding(.vertical, 20)

                    GuideMarkdownBody(markdown: entry.markdown)
                }
                .padding(.horizontal, 34)
                .padding(.top, 30)
                .padding(.bottom, 54)
                .frame(maxWidth: 720, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background {
                ZStack {
                    SanguoPalette.parchment
                    MapPaperTexture()
                        .opacity(0.10)
                }
            }
        }
    }

    private func guideError(_ message: String) -> some View {
        VStack(spacing: 13) {
            Text("無法開啟攻略手冊")
                .font(.custom("STSong", size: 11).weight(.bold))
                .tracking(1.3)
                .foregroundStyle(SanguoPalette.lacquer)
            Text(message)
                .font(.system(size: 13, design: .serif))
                .multilineTextAlignment(.center)
                .foregroundStyle(SanguoPalette.ink.opacity(0.72))
                .frame(maxWidth: 330)
            Text("請重新建置應用程式，以恢復隨附的 Markdown 攻略檔。")
                .font(.system(size: 10))
                .foregroundStyle(SanguoPalette.ink.opacity(0.5))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(SanguoPalette.parchment)
    }

    private var guideFooter: some View {
        HStack(spacing: 9) {
            Circle()
                .fill(SanguoPalette.jade)
                .frame(width: 6, height: 6)
            Text(
                "離線攻略手冊 · 整理改寫自 \(CampaignGuide.sourceName)，\(CampaignGuide.publishedYear)"
            )
            Spacer()
            Text("建議使用視窗模式")
                .font(.custom("STSong", size: 9).weight(.bold))
                .tracking(0.8)
                .foregroundStyle(SanguoPalette.bronze)
        }
        .font(.system(size: 9))
        .foregroundStyle(SanguoPalette.parchment.opacity(0.48))
        .padding(.horizontal, 14)
        .frame(height: 35)
        .background(SanguoPalette.ink)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(SanguoPalette.bronze.opacity(0.4))
                .frame(height: 1)
        }
    }
}

private struct GuideMarkdownBody: View {
    let markdown: String

    private enum Block {
        case paragraph(String)
        case bullets([String])
    }

    private var blocks: [Block] {
        markdown
            .components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .map { source in
                let lines = source.components(separatedBy: .newlines)
                guard lines.first?.hasPrefix("- ") == true else {
                    return .paragraph(normalizedParagraph(source))
                }

                var items: [String] = []
                for line in lines {
                    if line.hasPrefix("- ") {
                        items.append(String(line.dropFirst(2)))
                    } else if let last = items.indices.last {
                        items[last] += " " + line.trimmingCharacters(
                            in: .whitespaces
                        )
                    }
                }
                return .bullets(items)
            }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                switch block {
                case let .bullets(items):
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(
                            Array(items.enumerated()),
                            id: \.offset
                        ) { _, item in
                            HStack(alignment: .firstTextBaseline, spacing: 9) {
                                Circle()
                                    .fill(SanguoPalette.lacquer)
                                    .frame(width: 4, height: 4)
                                Text(attributed(item))
                                    .font(.system(size: 13, design: .serif))
                                    .lineSpacing(4)
                            }
                        }
                    }
                case let .paragraph(source):
                    Text(attributed(source))
                        .font(.system(size: 13, design: .serif))
                        .lineSpacing(5)
                }
            }
        }
        .foregroundStyle(SanguoPalette.ink.opacity(0.84))
        .textSelection(.enabled)
    }

    private func attributed(_ source: String) -> AttributedString {
        (try? AttributedString(
            markdown: source,
            options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        )) ?? AttributedString(source)
    }

    private func normalizedParagraph(_ source: String) -> String {
        let hardBreak = "\u{2028}"
        return source
            .replacingOccurrences(of: "  \n", with: hardBreak)
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: hardBreak, with: "\n")
    }
}

private struct GuideWindowLevelAccessor: NSViewRepresentable {
    let staysVisible: Bool

    func makeNSView(context: Context) -> NSView {
        NSView(frame: .zero)
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            nsView.window?.level = staysVisible ? .floating : .normal
        }
    }
}
