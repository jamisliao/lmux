import AppKit
import SwiftUI
import LmuxTerminal
import LmuxTokens

private typealias T = LmuxTokens

public struct InspectorDocumentsView: View {
    public let documents: [SessionDocument]
    public let workspaceCwd: String?
    public var onOpenPreview: ((SessionDocument) -> Void)?
    public var onOpenInTab: ((SessionDocument) -> Void)?
    public var onRevealInFinder: ((SessionDocument) -> Void)?

    public init(
        documents: [SessionDocument],
        workspaceCwd: String? = nil,
        onOpenPreview: ((SessionDocument) -> Void)? = nil,
        onOpenInTab: ((SessionDocument) -> Void)? = nil,
        onRevealInFinder: ((SessionDocument) -> Void)? = nil
    ) {
        self.documents = documents
        self.workspaceCwd = workspaceCwd
        self.onOpenPreview = onOpenPreview
        self.onOpenInTab = onOpenInTab
        self.onRevealInFinder = onRevealInFinder
    }

    public static func displayPath(for url: URL, workspaceCwd: String?) -> String {
        let canonical = PreviewTarget.canonicalPath(url.standardizedFileURL.path)
        if let cwd = workspaceCwd, !cwd.isEmpty {
            let root = PreviewTarget.canonicalPath(URL(fileURLWithPath: cwd).standardizedFileURL.path)
            let prefix = root == "/" ? "/" : root + "/"
            if canonical.hasPrefix(prefix), canonical.count > prefix.count {
                return String(canonical.dropFirst(prefix.count))
            }
            let resolvedRoot = PreviewTarget.canonicalPath(URL(fileURLWithPath: cwd).resolvingSymlinksInPath().path)
            let resolvedCanonical = PreviewTarget.canonicalPath(url.resolvingSymlinksInPath().path)
            let resolvedPrefix = resolvedRoot == "/" ? "/" : resolvedRoot + "/"
            if resolvedCanonical.hasPrefix(resolvedPrefix), resolvedCanonical.count > resolvedPrefix.count {
                return String(resolvedCanonical.dropFirst(resolvedPrefix.count))
            }
        }
        return (canonical as NSString).abbreviatingWithTildeInPath
    }

    public var body: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 0) {
                    headerSummary
                    Divider().overlay(T.Colors.glassBorder.color)
                    if documents.isEmpty {
                        emptyState
                    } else {
                        documentsList
                    }
                }
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(T.Colors.glassCard.color)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [T.Colors.glassHighlightBorder.color, T.Colors.glassBorder.color],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 0.75
                        )
                )
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .padding(12)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var headerSummary: some View {
        HStack(spacing: 8) {
            Image(systemName: "doc.text")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(T.Colors.textSecondary.color)
            Text("本 Session 文件")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(T.Colors.textPrimary.color)
                .lineLimit(1)
            Spacer()
            if !documents.isEmpty {
                Text("\(documents.count) 檔案")
                    .font(.system(size: 10, weight: .medium).monospacedDigit())
                    .foregroundColor(T.Colors.textTertiary.color)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "doc.text")
                .font(.system(size: 22, weight: .light))
                .foregroundColor(T.Colors.textTertiary.color)
            Text("尚無 .md / .html 文件")
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(T.Colors.textSecondary.color)
            Text("本 session 新建或修改的文件會顯示在這裡")
                .font(.system(size: 10.5))
                .foregroundColor(T.Colors.textTertiary.color)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
        .padding(.horizontal, 12)
    }

    private var documentsList: some View {
        VStack(spacing: 0) {
            ForEach(Array(documents.enumerated()), id: \.element.id) { index, doc in
                if index > 0 {
                    Divider().overlay(T.Colors.glassBorder.color.opacity(0.6))
                }
                documentRow(doc)
            }
        }
    }

    private func documentRow(_ doc: SessionDocument) -> some View {
        let subtitle = Self.displayPath(for: doc.url, workspaceCwd: workspaceCwd)
        let badgeColor: Color = doc.kind == .markdown ? T.Colors.accent.color : T.Colors.stateNeedsInput.color
        let changeColor: Color = doc.change == .created ? T.Colors.diffAddedFg.color : T.Colors.textTertiary.color
        return HStack(spacing: 8) {
            Button {
                onOpenPreview?(doc)
            } label: {
                HStack(spacing: 8) {
                    Text(doc.kind.badgeText)
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(badgeColor)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(RoundedRectangle(cornerRadius: 4, style: .continuous).fill(badgeColor.opacity(0.14)))
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(doc.url.lastPathComponent)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(T.Colors.textPrimary.color)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            Text(doc.change.label)
                                .font(.system(size: 9.5, weight: .medium))
                                .foregroundColor(changeColor)
                        }
                        Text(subtitle)
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(T.Colors.textTertiary.color)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("在即時預覽中開啟 \(doc.url.lastPathComponent)")

            if let onOpenInTab {
                Button {
                    onOpenInTab(doc)
                } label: {
                    Image(systemName: "rectangle.badge.plus")
                        .font(.system(size: 11))
                        .foregroundColor(T.Colors.textSecondary.color)
                        .padding(4)
                }
                .buttonStyle(.plain)
                .help("在新 tab 預覽")
                .accessibilityLabel("在新 tab 預覽 \(doc.url.lastPathComponent)")
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .contextMenu {
            Button("在右側欄即時預覽") { onOpenPreview?(doc) }
            if let onOpenInTab {
                Button("在新 tab 預覽") { onOpenInTab(doc) }
            }
            if let onRevealInFinder {
                Button("在 Finder 顯示") { onRevealInFinder(doc) }
            }
            Button("複製路徑") {
                GhosttyRuntime.standardPasteboard.clearContents()
                GhosttyRuntime.standardPasteboard.setString(doc.url.path, forType: .string)
            }
        }
    }
}
