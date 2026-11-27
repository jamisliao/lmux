import AppKit
import GhosttyKit
import LmuxTerminal
import LmuxTokens
import SwiftUI

private typealias T = LmuxTokens

private struct AskFontDeltaKey: EnvironmentKey {
    static let defaultValue: CGFloat = 0
}

extension EnvironmentValues {
    var askFontDelta: CGFloat {
        get { self[AskFontDeltaKey.self] }
        set { self[AskFontDeltaKey.self] = newValue }
    }
}

/// Zero-token session context summary card with adaptive default disclosure state.
public struct AskContextCardView: View {
    public let context: AskSessionContext?
    public let isLoading: Bool
    @State private var isExpanded: Bool
    @Environment(\.askFontDelta) private var fontDelta

    private func fs(_ base: CGFloat) -> CGFloat { max(10, base + fontDelta) }

    public init(context: AskSessionContext?, isLoading: Bool, lenient: Bool, intro: String) {
        self.context = context
        self.isLoading = isLoading
        _isExpanded = State(initialValue: Self.defaultExpanded(lenient: lenient, intro: intro))
    }

    public static func defaultExpanded(lenient: Bool, intro: String) -> Bool {
        lenient || intro.count < 80
    }

    public static func hasVisibleContent(_ context: AskSessionContext?) -> Bool {
        guard let context else { return false }
        return !context.isEmpty
    }

    public var body: some View {
        if isLoading || Self.hasVisibleContent(context) {
            VStack(alignment: .leading, spacing: 6) {
                Button {
                    isExpanded.toggle()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                            .font(.system(size: fs(16), weight: .semibold))
                        Text("Session 上下文補充")
                            .font(.system(size: fs(17), weight: .semibold))
                        if let branch = context?.gitBranch {
                            Text(branch)
                                .font(.system(size: fs(15.5), design: .monospaced))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1)
                                .background(Capsule().fill(T.Colors.glassSurfaceRecessed.color))
                                .foregroundColor(T.Colors.textSecondary.color)
                                .lineLimit(1)
                        }
                        if let count = context?.gitChangedCount, count > 0 {
                            Text("\(count) 變更")
                                .font(.system(size: fs(15.5)))
                                .foregroundColor(T.Colors.stateNeedsInput.color)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 0)
                    }
                    .foregroundColor(T.Colors.textPrimary.color)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if isExpanded {
                    if let ctx = context, !ctx.isEmpty {
                        expandedDetails(ctx)
                    } else if isLoading {
                        Text("正在抽取本地對話與工作區脈絡…")
                            .font(.system(size: fs(17)))
                            .foregroundColor(T.Colors.textTertiary.color)
                    }
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(T.Colors.glassCard.color))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(T.Colors.glassBorder.color, lineWidth: 0.5))
        }
    }

    @ViewBuilder
    private func expandedDetails(_ ctx: AskSessionContext) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if let title = ctx.sessionTitle {
                Text("任務：\(title)")
                    .font(.system(size: fs(17), weight: .medium))
                    .foregroundColor(T.Colors.textPrimary.color)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let goal = ctx.initialGoal {
                Text("目標：\(goal)")
                    .font(.system(size: fs(17)))
                    .foregroundColor(T.Colors.textSecondary.color)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !ctx.touchedFiles.isEmpty {
                Text("異動檔：\(ctx.touchedFiles.prefix(6).joined(separator: "、"))")
                    .font(.system(size: fs(16), design: .monospaced))
                    .foregroundColor(T.Colors.textSecondary.color)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !ctx.recentTools.isEmpty {
                Text("近期工具：\(ctx.recentTools.joined(separator: " · "))")
                    .font(.system(size: fs(16)))
                    .foregroundColor(T.Colors.textTertiary.color)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(ctx.recentTurns, id: \.index) { turn in
                VStack(alignment: .leading, spacing: 2) {
                    Text("#\(turn.index) \(turn.promptSummary)")
                        .font(.system(size: fs(16.5), weight: .medium))
                        .foregroundColor(T.Colors.textSecondary.color)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    if let reply = turn.replySummary {
                        Text(reply)
                            .font(.system(size: fs(16)))
                            .foregroundColor(T.Colors.textTertiary.color)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Renders parsed Markdown blocks purely natively with inline links routed through `GhosttyRuntime`.
public struct AskMarkdownBlocksView: View {
    public let blocks: [AskMarkdownBlock]
    @Environment(\.askFontDelta) private var fontDelta

    private func fs(_ base: CGFloat) -> CGFloat { max(10, base + fontDelta) }

    public init(_ markdown: String) {
        self.blocks = AskMarkdownParser.parse(markdown)
    }

    public static func isAllowedURL(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased(),
              ["http", "https", "mailto"].contains(scheme) else {
            return false
        }
        if (scheme == "http" || scheme == "https"), (url.host?.isEmpty ?? true) {
            return false
        }
        return !url.path.lowercased().hasSuffix(".app")
    }

    public static func handleOpenURL(
        _ url: URL,
        window: NSWindow?,
        opener: (String, ghostty_action_open_url_kind_e, NSWindow?) -> Void = { value, kind, win in
            GhosttyRuntime.openTerminalURL(value, kind: kind, window: win)
        }
    ) -> OpenURLAction.Result {
        guard isAllowedURL(url) else { return .handled }
        opener(url.absoluteString, GHOSTTY_ACTION_OPEN_URL_KIND_OSC8, window)
        return .handled
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                blockView(block)
            }
        }
        .environment(\.openURL, OpenURLAction { url in
            Self.handleOpenURL(url, window: NSApp.keyWindow ?? NSApp.mainWindow)
        })
    }

    @ViewBuilder
    private func blockView(_ block: AskMarkdownBlock) -> some View {
        switch block {
        case .heading(let level, let text):
            inlineText(text)
                .font(.system(size: fs(level <= 2 ? 18.5 : 17.5), weight: .semibold))
                .foregroundColor(T.Colors.textPrimary.color)
                .fixedSize(horizontal: false, vertical: true)
        case .paragraph(let text):
            inlineText(text)
                .font(.system(size: fs(17.5)))
                .foregroundColor(T.Colors.textSecondary.color)
                .fixedSize(horizontal: false, vertical: true)
        case .bulletItem(let text):
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("•").font(.system(size: fs(17), weight: .bold)).foregroundColor(T.Colors.textTertiary.color)
                inlineText(text)
                    .font(.system(size: fs(17.5)))
                    .foregroundColor(T.Colors.textSecondary.color)
                    .fixedSize(horizontal: false, vertical: true)
            }
        case .taskItem(let checked, let text):
            HStack(alignment: .top, spacing: 6) {
                Image(systemName: checked ? "checkmark.square.fill" : "square")
                    .font(.system(size: fs(15.5)))
                    .foregroundColor(checked ? T.Colors.diffAddedFg.color : T.Colors.textTertiary.color)
                    .padding(.top, 2)
                inlineText(text)
                    .font(.system(size: fs(17.5)))
                    .foregroundColor(checked ? T.Colors.textTertiary.color : T.Colors.textSecondary.color)
                    .strikethrough(checked)
                    .fixedSize(horizontal: false, vertical: true)
            }
        case .numberedItem(let prefix, let text):
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(prefix).font(.system(size: fs(17), design: .monospaced)).foregroundColor(T.Colors.textTertiary.color)
                inlineText(text)
                    .font(.system(size: fs(17.5)))
                    .foregroundColor(T.Colors.textSecondary.color)
                    .fixedSize(horizontal: false, vertical: true)
            }
        case .blockquote(let text):
            HStack(spacing: 8) {
                Rectangle().fill(T.Colors.accent.color.opacity(0.6)).frame(width: 2)
                inlineText(text)
                    .font(.system(size: fs(17)))
                    .foregroundColor(T.Colors.textSecondary.color)
                    .fixedSize(horizontal: false, vertical: true)
            }
        case .horizontalRule:
            Divider().overlay(T.Colors.glassBorder.color)
        case .codeBlock(let lang, let code):
            VStack(alignment: .leading, spacing: 4) {
                if let lang { Text(lang).font(.system(size: fs(15.5), design: .monospaced)).foregroundColor(T.Colors.textTertiary.color) }
                ScrollView(.horizontal, showsIndicators: true) {
                    Text(code).font(.system(size: fs(16.5), design: .monospaced)).foregroundColor(T.Colors.textPrimary.color)
                }
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 6).fill(T.Colors.glassSurfaceRecessed.color))
        case .diffBlock(let lines):
            AskDiffLinesView(lines: lines)
        }
    }

    private func inlineText(_ raw: String) -> Text {
        if let attr = try? AttributedString(markdown: raw, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)) {
            return Text(attr)
        }
        return Text(raw)
    }
}

struct AskDiffLinesView: View {
    let lines: [GitDiffLine]
    @Environment(\.askFontDelta) private var fontDelta

    private func fs(_ base: CGFloat) -> CGFloat { max(10, base + fontDelta) }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(lines) { line in
                    Text(line.text)
                        .font(.system(size: fs(16.5), design: .monospaced))
                        .foregroundColor(fg(line.kind))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(bg(line.kind))
                }
            }
        }
        .background(RoundedRectangle(cornerRadius: 6).fill(T.Colors.glassSurfaceRecessed.color.opacity(0.5)))
    }

    private func fg(_ kind: GitDiffLine.Kind) -> Color {
        switch kind {
        case .added: return T.Colors.diffAddedFg.color
        case .removed: return T.Colors.diffRemovedFg.color
        case .hunkHeader: return T.Colors.textTertiary.color
        case .context: return T.Colors.textPrimary.color
        }
    }

    private func bg(_ kind: GitDiffLine.Kind) -> Color {
        switch kind {
        case .added: return T.Colors.diffAddedBg.color
        case .removed: return T.Colors.diffRemovedBg.color
        case .hunkHeader: return T.Colors.glassSurfaceRecessed.color.opacity(0.45)
        case .context: return .clear
        }
    }
}

/// Renders either local file snippet references (`refs`) or single-file diffs (`gitDiff`).
public struct AskRefCardView: View {
    public let fileRef: AskFileRefResult?
    public let gitDiffRef: AskGitDiffRefResult?
    public var onOpenPreview: ((URL) -> Void)?
    public var onOpenPreviewWithRoot: ((URL, PreviewRoot?) -> Void)?
    @State private var unsupportedHint = false
    @State private var showRawSource = false
    @Environment(\.askFontDelta) private var fontDelta

    private func fs(_ base: CGFloat) -> CGFloat { max(10, base + fontDelta) }

    private static func isMarkdownPath(_ path: String) -> Bool {
        let ext = URL(fileURLWithPath: path).pathExtension.lowercased()
        return ["md", "markdown", "mdown", "mkd"].contains(ext)
    }

    public init(
        fileRef: AskFileRefResult,
        onOpenPreview: ((URL) -> Void)? = nil,
        onOpenPreviewWithRoot: ((URL, PreviewRoot?) -> Void)? = nil
    ) {
        self.fileRef = fileRef
        self.gitDiffRef = nil
        self.onOpenPreview = onOpenPreview
        self.onOpenPreviewWithRoot = onOpenPreviewWithRoot
    }

    public init(gitDiffRef: AskGitDiffRefResult) {
        self.fileRef = nil
        self.gitDiffRef = gitDiffRef
        self.onOpenPreview = nil
        self.onOpenPreviewWithRoot = nil
    }

    @discardableResult
    public static func handlePreviewTap(
        for ref: AskFileRefResult,
        onOpenPreview: ((URL) -> Void)?,
        onOpenPreviewWithRoot: ((URL, PreviewRoot?) -> Void)? = nil
    ) -> Bool {
        guard let url = ref.resolvedURL, PreviewTarget.kind(url) != nil else { return false }
        if let onOpenPreviewWithRoot {
            onOpenPreviewWithRoot(url, ref.approvedRoot)
        } else {
            guard ref.approvedRoot == nil else { return false }
            onOpenPreview?(url)
        }
        return true
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let fileRef {
                let isMarkdown = Self.isMarkdownPath(fileRef.relativePath)
                HStack(spacing: 8) {
                    Button {
                        unsupportedHint = !Self.handlePreviewTap(
                            for: fileRef,
                            onOpenPreview: onOpenPreview,
                            onOpenPreviewWithRoot: onOpenPreviewWithRoot
                        )
                    } label: {
                        Text(fileRef.raw)
                            .font(.system(size: fs(16.5), weight: .medium, design: .monospaced))
                            .foregroundColor(fileRef.resolvedURL != nil ? T.Colors.accent.color : T.Colors.textSecondary.color)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    .buttonStyle(.plain)
                    Spacer(minLength: 0)
                    if isMarkdown && fileRef.errorMessage == nil {
                        Button {
                            showRawSource.toggle()
                        } label: {
                            Text(showRawSource ? "渲染" : "原文")
                                .font(.system(size: fs(14), weight: .medium))
                                .foregroundColor(T.Colors.textSecondary.color)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(RoundedRectangle(cornerRadius: 4).fill(T.Colors.glassCard.color))
                        }
                        .buttonStyle(.plain)
                    }
                }
                if let err = fileRef.errorMessage {
                    Text(err).font(.system(size: fs(16.5))).foregroundColor(T.Colors.stateNeedsInput.color)
                } else {
                    if unsupportedHint {
                        Text("此檔案格式不支援右側預覽").font(.system(size: fs(16))).foregroundColor(T.Colors.textTertiary.color)
                    }
                    if isMarkdown && !showRawSource {
                        AskMarkdownBlocksView(fileRef.lines.joined(separator: "\n"))
                            .padding(.top, 2)
                    } else {
                        ScrollView(.horizontal, showsIndicators: true) {
                            VStack(alignment: .leading, spacing: 1) {
                                ForEach(Array(fileRef.lines.enumerated()), id: \.offset) { idx, line in
                                    let lineNo = (fileRef.startLine ?? 1) + idx
                                    Text("\(lineNo)  \(line)")
                                        .font(.system(size: fs(16.5), design: .monospaced))
                                        .foregroundColor(T.Colors.textPrimary.color)
                                }
                            }
                        }
                    }
                    if fileRef.truncated {
                        Text("已截斷至前 120 行").font(.system(size: fs(15.5))).foregroundColor(T.Colors.textTertiary.color)
                    }
                }
            } else if let gitDiffRef {
                Text("diff: \(gitDiffRef.relativePath)")
                    .font(.system(size: fs(16.5), weight: .medium, design: .monospaced))
                    .foregroundColor(T.Colors.textSecondary.color)
                    .lineLimit(1)
                    .truncationMode(.middle)
                if let err = gitDiffRef.errorMessage {
                    Text(err).font(.system(size: fs(16.5))).foregroundColor(T.Colors.stateNeedsInput.color)
                } else {
                    AskDiffLinesView(lines: gitDiffRef.lines)
                }
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 6).fill(T.Colors.glassSurfaceRecessed.color.opacity(0.6)))
    }
}

/// Renders Mermaid diagrams natively via `AskMermaidRenderer` (offscreen SVG -> NSImage, zero WebView in Inspector),
/// with a zoom sheet, collapsible source view, and clipboard copy fallback.
public struct AskMermaidCardView: View {
    public let code: String
    @State private var showSource = false
    @State private var showZoomSheet = false
    @State private var copied = false
    @State private var renderedImage: NSImage?
    @State private var renderError: String?
    @State private var isRendering = false
    @Environment(\.askFontDelta) private var fontDelta
    @Environment(\.colorScheme) private var colorScheme

    private func fs(_ base: CGFloat) -> CGFloat { max(10, base + fontDelta) }

    public init(code: String) {
        self.code = code
    }

    public static func copyMermaid(_ code: String, to pasteboard: NSPasteboard = .general) {
        pasteboard.clearContents()
        pasteboard.setString(code, forType: .string)
    }

    public var body: some View {
        let isDark = colorScheme == .dark
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Button { showSource.toggle() } label: {
                    HStack(spacing: 4) {
                        Image(systemName: showSource ? "chevron.down" : "chevron.right").font(.system(size: fs(14)))
                        Text(renderedImage != nil ? "Mermaid 圖表" : "Mermaid 圖表語法")
                            .font(.system(size: fs(16), weight: .medium))
                    }
                    .foregroundColor(T.Colors.textSecondary.color)
                }
                .buttonStyle(.plain)
                Spacer(minLength: 0)
                if renderedImage != nil {
                    Button { showZoomSheet = true } label: {
                        Text("放大")
                            .font(.system(size: fs(14.5), weight: .medium))
                            .foregroundColor(T.Colors.textSecondary.color)
                    }
                    .buttonStyle(.plain)
                }
                Button {
                    showSource.toggle()
                } label: {
                    Text(showSource ? "隱藏語法" : "語法")
                        .font(.system(size: fs(14.5), weight: .medium))
                        .foregroundColor(T.Colors.textSecondary.color)
                }
                .buttonStyle(.plain)
                Button {
                    Self.copyMermaid(code)
                    copied = true
                } label: {
                    Text(copied ? "已複製" : "複製語法")
                        .font(.system(size: fs(14.5), weight: .medium))
                        .foregroundColor(T.Colors.accent.color)
                }
                .buttonStyle(.plain)
            }

            if let image = renderedImage {
                ScrollView(.horizontal, showsIndicators: true) {
                    Image(nsImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(
                            minWidth: min(image.size.width, 320),
                            maxWidth: max(image.size.width, 320),
                            maxHeight: 420
                        )
                        .padding(6)
                        .onTapGesture { showZoomSheet = true }
                }
                .background(RoundedRectangle(cornerRadius: 6).fill(T.Colors.glassCard.color.opacity(0.6)))
            } else if isRendering {
                HStack(spacing: 6) {
                    ProgressView().controlSize(.small)
                    Text("正在渲染 Mermaid 圖表…")
                        .font(.system(size: fs(14.5)))
                        .foregroundColor(T.Colors.textTertiary.color)
                }
            } else if let renderError {
                Text("Mermaid 語法渲染失敗：\(renderError)")
                    .font(.system(size: fs(14.5)))
                    .foregroundColor(T.Colors.stateNeedsInput.color)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if showSource || renderError != nil {
                ScrollView(.horizontal, showsIndicators: true) {
                    Text(code)
                        .font(.system(size: fs(15.5), design: .monospaced))
                        .foregroundColor(T.Colors.textPrimary.color)
                }
                .padding(6)
                .background(RoundedRectangle(cornerRadius: 6).fill(T.Colors.glassCard.color.opacity(0.5)))
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 6).fill(T.Colors.glassSurfaceRecessed.color.opacity(0.6)))
        .task(id: "\(code)|\(isDark)") {
            guard AskMermaidRenderer.bundledMermaidJSURL() != nil else { return }
            isRendering = true
            let result = await AskMermaidRenderer.shared.render(code: code, isDark: isDark)
            isRendering = false
            switch result {
            case .image(let img):
                renderedImage = img
                renderError = nil
            case .error(let msg):
                renderedImage = nil
                renderError = msg
            case .unavailable:
                renderedImage = nil
                renderError = nil
            }
        }
        .sheet(isPresented: $showZoomSheet) {
            if let image = renderedImage {
                VStack(spacing: 0) {
                    HStack {
                        Text("Mermaid 圖表檢視")
                            .font(.system(size: 16, weight: .semibold))
                        Spacer()
                        Button("關閉") { showZoomSheet = false }
                            .keyboardShortcut(.cancelAction)
                    }
                    .padding(12)
                    Divider()
                    ScrollView([.horizontal, .vertical], showsIndicators: true) {
                        Image(nsImage: image)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(
                                width: max(image.size.width * 1.25, 640),
                                height: max(image.size.height * 1.25, 360)
                            )
                            .padding(20)
                    }
                }
                .frame(minWidth: 720, minHeight: 480)
            }
        }
    }
}
