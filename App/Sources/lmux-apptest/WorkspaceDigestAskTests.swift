// @feature: ask-context-ai-digest.feature

import AppKit
import Foundation
import LmuxSessions
import SwiftUI
import Vision
@testable import LmuxUI

private func askDigestFixture(_ cwd: String, now: Date) -> WorkspaceDigestChunk {
    WorkspaceDigestChunk(
        id: 1, sessionID: "source", cwd: cwd, startTurn: 1, endTurn: 2,
        startTimestamp: now.addingTimeInterval(-60), endTimestamp: now,
        summary: "Completed the cache integration.", createdAt: now
    )
}

@MainActor
func runWorkspaceDigestAskCardChecks(_ report: Report) async {
    let now = Date(timeIntervalSince1970: 10_000)
    let chunk = askDigestFixture("/ask-card", now: now)
    let overview = "Reviewed the workspace digest."
    let toggleLabel = "最近 3 小時時間軸（1）"
    let context = AskSessionContext(workspaceOverview: overview, recentDigestChunks: [chunk])
    let legacy = AskSessionContext(sessionTitle: "Legacy task")
    report.check("Ask card accepts overview-only or timeline-only content",
                 AskContextCardView.hasVisibleContent(AskSessionContext(workspaceOverview: overview))
                    && AskContextCardView.hasVisibleContent(AskSessionContext(recentDigestChunks: [chunk]))
                    && !AskContextCardView.hasVisibleContent(AskSessionContext()))

    let bounds = NSRect(x: 0, y: 0, width: 420, height: 360)
    let offscreen = NSRect(origin: NSPoint(x: -10_000, y: -10_000), size: bounds.size)
    let window = NSWindow(contentRect: offscreen, styleMask: [.borderless], backing: .buffered, defer: false)
    window.collectionBehavior = [.transient, .ignoresCycle]
    window.isReleasedWhenClosed = false
    window.setFrameOrigin(offscreen.origin)
    let intro = String(repeating: "Review the relevant changes before answering. ", count: 3)
    let host = NSHostingView(rootView: AskContextCardView(context: context, isLoading: false, lenient: false, intro: intro))
    let container = NSView(frame: bounds)
    window.contentView = container
    host.sizingOptions = []
    host.frame = bounds
    container.addSubview(host)
    guard NSScreen.screens.allSatisfy({ !$0.frame.intersects(window.frame) }) else {
        report.check("Ask card fixture stays off the display", false)
        return
    }
    window.orderFrontRegardless()
    defer { window.close() }
    func layout() {
        host.layoutSubtreeIfNeeded()
        host.displayIfNeeded()
    }
    let loaded = await waitFor(2) {
        layout()
        return askDigestHasText(overview, in: host)
    }
    let toggle = askDigestNodes(in: host).first {
        $0.accessibilityRole?() == .button && traceNodeTexts($0).contains(toggleLabel)
    }
    func renderedToggleBox() -> CGRect? {
        askDigestRenderedText(in: host).first {
            askDigestTextMatches($0.text, toggleLabel)
        }?.box
    }
    let mountedToggle = toggle != nil || renderedToggleBox() != nil
    report.check("Mounted Ask card displays the overview and a collapsed timeline button",
                 loaded && mountedToggle && !askDigestHasText(chunk.summary, in: host),
                 "AX: \(askDigestNodes(in: host).flatMap(traceNodeTexts)); rendered: \(askDigestRenderedText(in: host).map(\.text))")
    func hasExpandedTimeline() -> Bool {
        layout()
        return askDigestHasText(chunk.summary, in: host)
    }
    var opened = false
    if let toggle {
        if let frame = (toggle as? NSAccessibilityElementProtocol)?.accessibilityFrame(), !frame.isEmpty {
            let point = window.convertPoint(fromScreen: NSPoint(x: frame.midX, y: frame.midY))
            await click(host, at: host.convert(point, from: nil))
        } else if let button = toggle as? NSAccessibilityButton {
            _ = button.accessibilityPerformPress()
        }
        opened = await waitFor(1, hasExpandedTimeline)
    }
    if !opened, let box = renderedToggleBox() {
        let y = host.isFlipped ? 1 - box.midY : box.midY
        await click(host, at: NSPoint(x: box.midX * host.bounds.width, y: y * host.bounds.height))
        opened = await waitFor(2, hasExpandedTimeline)
    }
    report.check("The mounted Ask timeline button reveals the chunk summary", opened,
                 "AX: \(askDigestNodes(in: host).flatMap(traceNodeTexts)); rendered: \(askDigestRenderedText(in: host).map(\.text))")

    host.rootView = AskContextCardView(context: legacy, isLoading: false, lenient: true, intro: "")
    let showedLegacy = await waitFor(2) {
        layout()
        return askDigestHasText("Legacy task", in: host)
    }
    report.check("The mounted legacy card has no digest section",
                 showedLegacy && !askDigestHasText(toggleLabel, in: host) && !askDigestHasText(overview, in: host),
                 "AX: \(askDigestNodes(in: host).flatMap(traceNodeTexts)); rendered: \(askDigestRenderedText(in: host).map(\.text))")
}

@MainActor
private func askDigestNodes(in node: AnyObject, depth: Int = 0) -> [AnyObject] {
    guard depth < 16 else { return [] }
    return [node] + (node.accessibilityChildren?() ?? []).flatMap {
        askDigestNodes(in: $0 as AnyObject, depth: depth + 1)
    }
}

@MainActor
private func askDigestHasText(_ text: String, in host: NSView) -> Bool {
    let labels = askDigestNodes(in: host).flatMap(traceNodeTexts)
    return labels.contains { askDigestTextMatches($0, text) }
        || askDigestRenderedText(in: host).contains { askDigestTextMatches($0.text, text) }
}

private func askDigestTextMatches(_ actual: String, _ expected: String) -> Bool {
    let allowed = CharacterSet.alphanumerics
    let actual = String(String.UnicodeScalarView(actual.unicodeScalars.filter(allowed.contains)))
    let expected = String(String.UnicodeScalarView(expected.unicodeScalars.filter(allowed.contains)))
    return actual.localizedCaseInsensitiveContains(expected)
}

@MainActor
private func askDigestRenderedText(in host: NSView) -> [(text: String, box: CGRect)] {
    guard let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return [] }
    host.cacheDisplay(in: host.bounds, to: bitmap)
    guard let image = bitmap.cgImage else { return [] }
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.recognitionLanguages = ["zh-Hant", "en-US"]
    request.usesLanguageCorrection = false
    guard (try? VNImageRequestHandler(cgImage: image).perform([request])) != nil else { return [] }
    return (request.results ?? []).compactMap { observation in
        observation.topCandidates(1).first.map { ($0.string, observation.boundingBox) }
    }
}

// @scenario: 本機模型不可用或尚無快取時待確認面板靜默降級回現有上下文補充
@MainActor
func runWorkspaceDigestAskChecks(_ report: Report) async {
    let now = Date(timeIntervalSince1970: 10_000)
    let source = AskContextSource(paneID: "pane-b", sessionID: "source", transcriptPath: "/tmp/source.jsonl", cwd: "/tmp/b")
    let cwd = source.cwd!
    let chunk = askDigestFixture(cwd, now: now)
    let legacy = AskSessionContext(sessionTitle: "Original task", gitBranch: "main")
    let snapshot = WorkspaceDigestSnapshot(
        cwd: cwd, overview: " Working in workspace B.  ", chunks: [chunk], nextExpiry: now.addingTimeInterval(60)
    )
    let context = AskContextBuilder.applyingWorkspaceDigest(snapshot, availability: .available, to: legacy, now: now)
    report.check("Ask projects trimmed cached overview independently of legacy context",
                 context.workspaceOverview == "Working in workspace B." && context.recentDigestChunks == [chunk]
                    && context.sessionTitle == legacy.sessionTitle)
    let chunksOnly = WorkspaceDigestSnapshot(cwd: cwd, chunks: [chunk])
    report.check("Ask falls back silently for unavailable models and incomplete cache",
                 AskContextBuilder.applyingWorkspaceDigest(snapshot, availability: .modelNotReady, to: legacy, now: now) == legacy
                    && AskContextBuilder.applyingWorkspaceDigest(chunksOnly, availability: .available, to: legacy, now: now) == legacy)
    report.check("Ask context counts overview-only and chunks-only content",
                 !AskSessionContext(workspaceOverview: "Overview").isEmpty
                    && !AskSessionContext(recentDigestChunks: [chunk]).isEmpty
                    && AskSessionContext(workspaceOverview: " \n ").isEmpty)

    let spec = AskSpec(intro: "Digest test", questions: [AskQuestion(id: "q", question: "Continue?", allowFreeText: true)])
    let store = AskSessionStore(now: { now })
    let open = try! store.create(spec: spec, paneID: source.paneID, createdInsidePane: true, source: source)
    let queued = try! store.create(spec: spec, paneID: source.paneID, createdInsidePane: true, source: source)
    var requestedCwds: [String] = []
    let loader = AskSessionContextLoader(
        warmSnapshot: { key in requestedCwds.append(key); return key == cwd ? snapshot : nil },
        loadSnapshot: { _ in nil }, availability: { .available }, canReadTranscript: { _ in false }
    )
    let reads = [open, queued].map { session in
        let legacyGeneration = session.legacyContextGeneration
        loader.publishWarmDigest(for: session, in: store)
        return (session, legacyGeneration, session.digestContextGeneration)
    }
    report.check("Warm Ask uses the captured source pane cwd before legacy enrichment completes",
                 requestedCwds == [cwd, cwd] && reads.allSatisfy { $0.0.context?.workspaceOverview == "Working in workspace B." })

    for (session, legacyGeneration, _) in reads {
        store.publishLegacyContext(legacy, for: session, generation: legacyGeneration)
    }
    _ = store.invalidateContexts([DigestInvalidation(id: 1, sessionID: "source", path: source.transcriptPath, cwds: [cwd])])
    for (session, legacyGeneration, digestGeneration) in reads {
        store.publishLegacyContext(legacy, for: session, generation: legacyGeneration)
        store.publishWorkspaceDigest(snapshot, availability: .available, for: session, generation: digestGeneration)
    }
    report.check("Invalidation clears open and queued Ask content and rejects old read completions",
                 reads.allSatisfy { session, _, _ in
                     session.context?.workspaceOverview == nil && session.context?.sessionTitle == nil
                         && session.context?.gitBranch == "main" && session.context?.recentDigestChunks.isEmpty == true
                 })

    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    try! FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    let transcript = directory.appendingPathComponent("old-session.jsonl")
    try! [
        #"{"type":"custom-title","customTitle":"Old transcript title"}"#,
        #"{"type":"user","uuid":"u1","parentUuid":null,"turnOrigin":"human","message":{"role":"user","content":"Old transcript prompt"}}"#,
        #"{"type":"assistant","uuid":"a1","parentUuid":"u1","message":{"id":"m1","role":"assistant","content":[{"type":"text","text":"Old transcript reply"}]}}"#,
    ].joined(separator: "\n").appending("\n").write(to: transcript, atomically: true, encoding: .utf8)
    let oldSource = AskContextSource(paneID: "pane-b", sessionID: "old-session", transcriptPath: transcript.path, cwd: directory.path)
    let cache = TranscriptCache()
    let visible = await AskContextBuilder.build(
        for: oldSource, toolEntries: [], transcripts: cache, activeGitSnapshot: nil, canReadTranscript: { _ in true }
    )
    let hidden = await AskContextBuilder.build(
        for: oldSource, toolEntries: [], transcripts: cache, activeGitSnapshot: nil, canReadTranscript: { _ in false }
    )
    var eligibilityChecks = 0
    let hiddenDuringRead = await AskContextBuilder.build(
        for: oldSource, toolEntries: [], transcripts: cache, activeGitSnapshot: nil,
        canReadTranscript: { _ in eligibilityChecks += 1; return eligibilityChecks == 1 }
    )
    report.check("Fresh and in-flight Ask reads suppress hidden transcript bytes even when still on disk",
                 visible.sessionTitle == "Old transcript title" && visible.initialGoal == "Old transcript prompt"
                    && hidden.isEmpty && hiddenDuringRead.isEmpty)
}
