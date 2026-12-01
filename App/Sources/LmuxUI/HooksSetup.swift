import AppKit
import LmuxHooks
import LmuxTokens
import SwiftUI

private typealias T = LmuxTokens

/// Paths and diff rendering shared by the hook installers.
public enum HooksSetup {
    public static let onboardingDoneKey = "hooksOnboardingDone"
    /// Claude hook migration offers by installation path.
    public static let updateOfferedKey = "hooksUpdateOfferedFor"

    public static func settingsPath() -> String { HookInstaller.defaultSettingsPath() }

    static var pristineDirectory: URL { LmuxPaths().stateDir.appendingPathComponent("hooks-pristine", isDirectory: true) }

    static func claudeShellContext() throws -> (home: URL, loginShell: String, environment: [String: String], testRunRoot: URL?) {
        let environment = ProcessInfo.processInfo.environment
        guard Bundle.main.executableURL?.lastPathComponent == "lmux-apptest" else {
            return (FileManager.default.homeDirectoryForCurrentUser, ShellStartupInstaller.loginShell(environment: environment), environment, nil)
        }
        guard let homePath = environment["LMUX_APPTEST_HOOKS_HOME"], let tmp = environment["TMPDIR"] else {
            throw CocoaError(.fileReadInvalidFileName)
        }
        let home = URL(fileURLWithPath: homePath, isDirectory: true)
        let root = URL(fileURLWithPath: tmp, isDirectory: true).deletingLastPathComponent().resolvingSymlinksInPath()
        guard root.lastPathComponent.hasPrefix("lmux-apptest."),
              home.resolvingSymlinksInPath().path == root.path + "/hooks-home" else {
            throw CocoaError(.fileReadInvalidFileName)
        }
        return (home, "/bin/zsh", [:], root)
    }

    static func claudeStatus(settingsPath: String = settingsPath()) throws -> ShellStartupInstaller.Status {
        let shell = try claudeShellContext()
        return try ShellStartupInstaller.status(home: shell.home, loginShell: shell.loginShell,
                                                settingsPath: settingsPath, environment: shell.environment)
    }

    public static func apply(_ change: HookInstaller.Change) throws {
        try HookInstaller.apply(change, pristineDirectory: pristineDirectory)
    }

    static func legacyClaudeHooksPresent(settingsPath: String) -> Bool {
        guard let status = try? HookInstaller.status(of: HookInstaller.read(settingsPath)) else { return false }
        return !status.installedEvents.isEmpty
    }

    static func shouldOfferClaudeMigration(settingsPath: String, hookBinary: String, defaults: UserDefaults) -> Bool {
        legacyClaudeHooksPresent(settingsPath: settingsPath)
            && !claudeMigrationOffers(defaults).contains(hookBinary + "|session-scoped")
    }

    static func recordClaudeMigrationOffer(hookBinary: String, defaults: UserDefaults) {
        var offers = claudeMigrationOffers(defaults)
        offers.insert(hookBinary + "|session-scoped")
        defaults.set(offers.sorted(), forKey: updateOfferedKey)
    }

    private static func claudeMigrationOffers(_ defaults: UserDefaults) -> Set<String> {
        let paths = defaults.stringArray(forKey: updateOfferedKey)
            ?? defaults.string(forKey: updateOfferedKey).map { [$0] } ?? []
        return Set(paths)
    }

    /// lmux runs from a copy macOS made because it was opened where it was unzipped (App
    /// Translocation, e.g. straight from Downloads): the path changes on every launch, so hooks
    /// pointing into it would stop working after a quit.
    public static func runsFromTemporaryCopy(_ hookBinary: String) -> Bool {
        hookBinary.contains("/AppTranslocation/")
    }

    public static func isInstalled(settingsPath: String) -> Bool {
        (try? claudeStatus(settingsPath: settingsPath))?.isInstalled ?? false
    }

    /// Unified diff of a planned change (what the sheet shows).
    public static func diff(_ change: HookInstaller.Change) -> String {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("lmux-diff-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let a = dir.appendingPathComponent("before.json"), b = dir.appendingPathComponent("after.json")
        try? Data((change.before ?? "").utf8).write(to: a)
        try? Data(change.after.utf8).write(to: b)
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/diff")
        p.arguments = ["-u", "--label", change.path, "--label", change.path + " (after)", a.path, b.path]
        let pipe = Pipe()
        p.standardOutput = pipe
        do { try p.run() } catch { return change.after }
        let out = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return String(decoding: out, as: UTF8.self)
    }
}

struct ClaudeHooksPreview {
    let install: Bool
    let changes: [HookInstaller.Change]
    let shellPristine: URL
    let legacyRemoval: (settings: String, startup: String)?
    let diff: String
    var paths: [String] { changes.map(\.path) }
    var menuItem: String { install ? "Install Claude Code Hooks…" : "Uninstall Claude Code Hooks…" }

    init(install: Bool, changes: [HookInstaller.Change], shellPristine: URL, legacyRemoval: (settings: String, startup: String)?) {
        self.install = install
        self.changes = changes
        self.shellPristine = shellPristine
        self.legacyRemoval = legacyRemoval
        diff = changes.map(HooksSetup.diff).joined(separator: "\n")
    }
}

extension LmuxController {
    /// Offer to migrate legacy Claude hooks once per installation path.
    public func offerHooksOnboardingIfNeeded() {
        guard !headless else { return }
        offerClaudeHooksOnboarding { $0.offerCodexHooksIfNeeded() }
    }

    func offerClaudeHooksOnboarding(continueWithCodex: @escaping (LmuxController) -> Void) {
        guard let hook = paths.hookBinary, FileManager.default.isExecutableFile(atPath: hook) else { return }
        let settings = HooksSetup.settingsPath()
        if HooksSetup.legacyClaudeHooksPresent(settingsPath: settings) {
            guard HooksSetup.shouldOfferClaudeMigration(settingsPath: settings, hookBinary: hook, defaults: defaults) else {
                return continueWithCodex(self)
            }
            presentWhenWindowIsUp { c in
                HooksSetup.recordClaudeMigrationOffer(hookBinary: hook, defaults: c.defaults)
                c.presentClaudeHooksPreview(install: true, update: true, afterOnboarding: continueWithCodex)
            }
            return
        }
        guard !defaults.bool(forKey: HooksSetup.onboardingDoneKey) else { return continueWithCodex(self) }
        let status = try? HooksSetup.claudeStatus(settingsPath: settings)
        if status?.loginIssue != nil { return continueWithCodex(self) }
        if status?.isInstalled == true {
            defaults.set(true, forKey: HooksSetup.onboardingDoneKey)
            return continueWithCodex(self)
        }
        presentWhenWindowIsUp { $0.presentClaudeHooksPreview(install: true, afterOnboarding: continueWithCodex) }
    }

    /// A sheet on a window that isn't on screen yet (lmux launched in the background, from a
    /// login item or `open -g`) is never shown: wait until the window is visible and key.
    func presentWhenWindowIsUp(_ body: @escaping (LmuxController) -> Void) {
        if window.isVisible, window.isKeyWindow { body(self); return }
        var token: NSObjectProtocol?
        token = NotificationCenter.default.addObserver(forName: NSWindow.didBecomeKeyNotification, object: window, queue: .main) {
            [weak self] _ in
            MainActor.assumeIsolated {
                if let token { NotificationCenter.default.removeObserver(token) }
                guard let self else { return }
                body(self)
            }
        }
        pendingSheetObserver = token
    }

    func presentMoveToApplications() {
        let a = NSAlert()
        a.messageText = "Move lmux to Applications first"
        a.informativeText = "macOS is running lmux from a temporary copy, so Codex hooks installed now "
            + "would stop working after you quit. Quit lmux, drag lmux.app to Applications, and open it from there."
        a.beginSheetModal(for: window)
    }

    func presentHooksSheet(install: Bool, firstRun: Bool = false, update: Bool = false, agent: AgentKind = .claude,
                           settingsPath: String? = nil) {
        guard !headless else { return }
        guard agent == .codex else {
            presentClaudeHooksPreview(install: install, update: update, settingsPath: settingsPath)
            return
        }
        if install, let hook = paths.hookBinary, HooksSetup.runsFromTemporaryCopy(hook) { presentMoveToApplications(); return }
        let settings = settingsPath ?? CodexHooksSetup.hooksPath()
        let name = "Codex"
        let ch: HookInstaller.Change
        do {
            if install {
                guard let hook = paths.hookBinary else { return }
                ch = try CodexHooksSetup.planInstall(hooksPath: settings, hookBinary: hook)
            } else {
                ch = try CodexHooksSetup.planUninstall(hooksPath: settings)
            }
        } catch {
            let a = NSAlert()
            a.messageText = "Can’t edit \(settings)"
            a.informativeText = "\(error) Check that it’s valid JSON, then choose lmux → "
                + (install ? "Install \(name) Hooks…" : "Uninstall \(name) Hooks…") + " again."
            a.beginSheetModal(for: window)
            return
        }
        if !ch.changed {
            let alert = NSAlert()
            alert.messageText = install ? "\(name) hooks are already installed" : "No lmux hooks to uninstall"
            alert.beginSheetModal(for: window)
            return
        }
        let sheet = HooksSheet.window(install: install, update: update, diff: HooksSetup.diff(ch), settingsPath: settings,
                                      cancelTitle: firstRun || install ? "Not Now" : "Cancel", agent: agent) { [weak self] confirmed in
            guard let self, let s = self.window.attachedSheet else { return }
            self.window.endSheet(s, returnCode: confirmed ? .OK : .cancel)
        }
        window.beginSheet(sheet) { [weak self] resp in
            if firstRun { UserDefaults.standard.set(true, forKey: CodexHooksSetup.onboardingDoneKey) }
            guard let self else { return }
            if resp == .OK, let error = self.applyHooksChange(ch, install: install, agent: agent) {
                let a = NSAlert()
                a.messageText = install ? "Couldn’t install the \(name) hooks" : "Couldn’t uninstall the \(name) hooks"
                a.informativeText = "\(error) Check that \(settings) is valid JSON, then try "
                    + (install ? "Install \(name) Hooks…" : "Uninstall \(name) Hooks…") + " again."
                a.alertStyle = .warning
                // After this sheet has gone (one sheet at a time).
                DispatchQueue.main.async { a.beginSheetModal(for: self.window) }
            }
            self.settingsModel?.refreshHooks()
            self.focusCurrent()
        }
    }

    func planClaudeHooksPreview(install: Bool, settingsPath: String? = nil) throws -> ClaudeHooksPreview {
        let shell = try HooksSetup.claudeShellContext()
        let settings = settingsPath ?? HooksSetup.settingsPath()
        let legacyPristine = paths.stateDir.appendingPathComponent("hooks-pristine", isDirectory: true)
        let shellPristine = ShellStartupInstaller.pristineDirectory(home: shell.home)
        let changes = try install
            ? ShellStartupInstaller.planMigration(home: shell.home, loginShell: shell.loginShell,
                                                  settingsPath: settings, pristineDirectory: legacyPristine,
                                                  environment: shell.environment)
            : ShellStartupInstaller.planUninstall(home: shell.home, pristineDirectory: shellPristine,
                                                   fallbackPristineDirectory: legacyPristine)
        if let root = shell.testRunRoot {
            let destinations = changes.map { URL(fileURLWithPath: $0.path) } + [legacyPristine, shellPristine]
            guard destinations.allSatisfy({ $0.resolvingSymlinksInPath().path.hasPrefix(root.path + "/") }) else {
                throw CocoaError(.fileWriteInvalidFileName)
            }
        }
        let legacyRemoval = install && changes.last?.path == settings
            ? ShellStartupInstaller.loginStartupPath(home: shell.home, loginShell: shell.loginShell).map { (settings, $0) }
            : nil
        return ClaudeHooksPreview(install: install, changes: changes, shellPristine: shellPristine, legacyRemoval: legacyRemoval)
    }

    /// Show the same Claude preview on the app window or on the harness's off-screen window.
    func presentClaudeHooksPreview(install: Bool, update: Bool = false, settingsPath: String? = nil,
                                   afterOnboarding: ((LmuxController) -> Void)? = nil) {
        let finishOnboarding = afterOnboarding.map { continuation in
            { [weak self] (showedOffer: Bool) in
                guard let self else { return }
                if showedOffer && install && !update {
                    self.defaults.set(true, forKey: HooksSetup.onboardingDoneKey)
                }
                continuation(self)
            }
        }
        let onDismiss = finishOnboarding.map { finish in { finish(true) } }
        do {
            let preview = try planClaudeHooksPreview(install: install, settingsPath: settingsPath)
            guard !preview.changes.isEmpty else {
                let alert = NSAlert()
                alert.messageText = install ? "Claude Code hooks are already installed" : "No Claude Code startup blocks to uninstall"
                presentClaudeHooksAlert(alert, onDismiss: onDismiss)
                return
            }
            beginClaudeHooksPreview(preview, update: update, onDismiss: onDismiss)
        } catch {
            let alert = NSAlert()
            alert.messageText = "Can’t prepare the Claude Code hooks preview"
            alert.informativeText = (error as? HookInstaller.InstallError)?.description ?? error.localizedDescription
            presentClaudeHooksAlert(alert, onDismiss: finishOnboarding.map { finish in { finish(false) } })
        }
    }

    func beginClaudeHooksPreview(_ preview: ClaudeHooksPreview, update: Bool = false,
                                 onDismiss: (() -> Void)? = nil) {
        let install = preview.install
        let complete: (Bool) -> Void = { [weak self] confirmed in
            guard let self else { return }
            let failure = confirmed ? self.applyClaudeHooksPreview(preview) : nil
            self.settingsModel?.refreshHooks()
            self.focusCurrent()
            if let failure {
                DispatchQueue.main.async { self.presentClaudeHooksAlert(failure, onDismiss: onDismiss) }
            } else if let onDismiss {
                DispatchQueue.main.async { onDismiss() }
            }
        }
        let sheet = HooksSheet.window(install: install, update: update, diff: preview.diff,
                                      settingsPath: "", cancelTitle: install ? "Not Now" : "Cancel",
                                      affectedPaths: preview.paths) { [weak self] confirmed in
            guard let self else { return }
            if self.headless {
                guard let child = self.window.childWindows?.first(where: { $0 is HooksSheetWindow }) else { return }
                self.window.removeChildWindow(child)
                child.orderOut(nil)
                complete(confirmed)
            } else if let sheet = self.window.attachedSheet {
                self.window.endSheet(sheet, returnCode: confirmed ? .OK : .cancel)
            }
        }
        if headless {
            mountClaudeHooksTestWindow(sheet)
        } else {
            window.beginSheet(sheet) { response in complete(response == .OK) }
        }
    }

    private func presentClaudeHooksAlert(_ alert: NSAlert, onDismiss: (() -> Void)? = nil) {
        if headless {
            let ok = alert.addButton(withTitle: "OK")
            ok.target = self
            ok.action = #selector(dismissClaudeHooksTestAlert(_:))
            ok.cell?.representedObject = onDismiss
            alert.layout()
            // Ordering a native panel as a child can move it onto a display.
            headlessClaudeHooksAlert = alert
        } else {
            alert.beginSheetModal(for: window) { _ in DispatchQueue.main.async { onDismiss?() } }
        }
    }

    @objc private func dismissClaudeHooksTestAlert(_ sender: NSButton) {
        guard let alert = headlessClaudeHooksAlert, alert.buttons.first === sender else { return }
        headlessClaudeHooksAlert = nil
        let onDismiss = sender.cell?.representedObject as? () -> Void
        sender.cell?.representedObject = nil
        onDismiss?()
    }

    /// AppKit repositions native modal sheets onto a display. The harness mounts the actual
    /// view and decision callbacks as a child window at the off-screen test window's origin.
    private func mountClaudeHooksTestWindow(_ child: NSWindow) {
        let origin = NSPoint(x: -10000, y: -10000)
        (child as? HooksSheetWindow)?.testOrigin = origin
        child.setFrameOrigin(origin)
        window.addChildWindow(child, ordered: .above)
    }

    private func applyClaudeHooksPreview(_ preview: ClaudeHooksPreview) -> NSAlert? {
        let legacyPristine = paths.stateDir.appendingPathComponent("hooks-pristine", isDirectory: true)
        var completed: [String] = []
        for change in preview.changes {
            do {
                let requiredStartup = preview.legacyRemoval?.settings == change.path ? preview.legacyRemoval?.startup : nil
                try ShellStartupInstaller.apply(change, pristineDirectory: preview.shellPristine, requiredStartupPath: requiredStartup,
                                                 legacyPristineDirectory: legacyPristine)
                completed.append(change.path)
            } catch {
                let reason: String
                if case HookInstaller.InstallError.changedSincePlanned = error {
                    reason = "The file changed since the preview opened."
                } else {
                    reason = (error as? HookInstaller.InstallError)?.description ?? error.localizedDescription
                }
                let alert = NSAlert()
                alert.messageText = preview.install ? "Couldn’t install the Claude Code hooks" : "Couldn’t uninstall the Claude Code hooks"
                let applied = completed.isEmpty ? "" : "\n\nAlready updated:\n" + completed.joined(separator: "\n")
                alert.informativeText = "\(change.path)\n\(reason)\(applied)\n\nChoose lmux → \(preview.menuItem) to open a fresh preview."
                alert.alertStyle = .warning
                return alert
            }
        }
        return nil
    }

    /// Codex keeps its single-file confirmation and re-plans edits made while the sheet was open.
    func applyHooksChange(_ ch: HookInstaller.Change, install: Bool, agent: AgentKind = .claude) -> Error? {
        do {
            do {
                try HooksSetup.apply(ch)
            } catch HookInstaller.InstallError.changedSincePlanned {
                guard let hook = paths.hookBinary else { throw HookInstaller.InstallError.changedSincePlanned(ch.path) }
                guard agent == .codex else { throw HookInstaller.InstallError.changedSincePlanned(ch.path) }
                let again = install ? try CodexHooksSetup.planInstall(hooksPath: ch.path, hookBinary: hook)
                                    : try CodexHooksSetup.planUninstall(hooksPath: ch.path)
                log("hooks: \(ch.path) changed since shown, planned again")
                try HooksSetup.apply(again)
            }
            return nil
        } catch {
            NSLog("lmux: applying hooks change failed: %@", "\(error)")
            return error
        }
    }

    @objc func installHooksMenu(_ sender: Any?) { presentHooksSheet(install: true) }
    @objc func uninstallHooksMenu(_ sender: Any?) { presentHooksSheet(install: false) }
    @objc func installCodexHooksMenu(_ sender: Any?) { presentHooksSheet(install: true, agent: .codex) }
    @objc func uninstallCodexHooksMenu(_ sender: Any?) { presentHooksSheet(install: false, agent: .codex) }
}

// MARK: - Sheet (POLISH.md 12)

/// The hooks sheet: shows the payoff (three sidebar rows), says what changes in one paragraph,
/// and keeps the exact diff one click away. The uninstall variant has no preview and opens the diff.
enum HooksSheet {
    @MainActor static func window(install: Bool, update: Bool = false, diff: String, settingsPath: String, cancelTitle: String,
                                  agent: AgentKind = .claude, affectedPaths: [String] = [],
                                  done: @escaping (Bool) -> Void) -> HooksSheetWindow {
        let vc = NSHostingController(rootView: HooksSheetView(install: install, update: update, diff: diff, settingsPath: settingsPath,
                                                              cancelTitle: cancelTitle, agent: agent, affectedPaths: affectedPaths,
                                                              done: done))
        vc.sizingOptions = .preferredContentSize
        let w = HooksSheetWindow(contentViewController: vc)
        w.choose = done
        w.styleMask = [.titled, .fullSizeContentView]
        w.titlebarAppearsTransparent = true
        w.titleVisibility = .hidden
        w.backgroundColor = T.Colors.elevatedBackground.nsColor
        let name = agent == .codex ? "Codex" : "Claude Code"
        w.setAccessibilityLabel(install ? "Install \(name) hooks" : "Uninstall \(name) hooks")
        return w
    }
}

final class HooksSheetWindow: NSWindow {
    var choose: ((Bool) -> Void)?
    var testOrigin: NSPoint?

    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        if let testOrigin { return NSRect(origin: testOrigin, size: frameRect.size) }
        return super.constrainFrameRect(frameRect, to: screen)
    }

    override func setFrame(_ frameRect: NSRect, display: Bool, animate: Bool) {
        let frame = testOrigin.map { NSRect(origin: $0, size: frameRect.size) } ?? frameRect
        super.setFrame(frame, display: display, animate: animate)
    }
}

struct HooksSheetView: View {
    let install: Bool
    var update = false
    let diff: String
    let settingsPath: String
    let cancelTitle: String
    var agent: AgentKind = .claude
    let affectedPaths: [String]
    let done: (Bool) -> Void
    @State private var showDiff: Bool

    init(install: Bool, update: Bool = false, diff: String, settingsPath: String, cancelTitle: String,
         agent: AgentKind = .claude, affectedPaths: [String] = [], done: @escaping (Bool) -> Void) {
        self.install = install
        self.update = update
        self.diff = diff
        self.settingsPath = settingsPath
        self.cancelTitle = cancelTitle
        self.agent = agent
        self.affectedPaths = affectedPaths
        self.done = done
        _showDiff = State(initialValue: !install)
    }

    private var shownPath: String { abbreviateHome(settingsPath) }
    private var agentName: String { agent == .codex ? "Codex" : "Claude Code" }
    private var title: String {
        if update { return agent == .codex ? "Update lmux’s Codex hooks" : "Migrate Claude Code hooks" }
        return install ? "Know when \(agent.displayName) needs you" : "Uninstall lmux’s \(agentName) hooks?"
    }
    private var confirmationTitle: String {
        if update { return agent == .codex ? "Update Hooks" : "Migrate Hooks" }
        return install ? "Install Hooks" : "Uninstall Hooks"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if install {
                previewCard.padding(.bottom, 18)
            }
            Text(title)
                .font(T.Typography.sheetTitle.font)
                .foregroundStyle(T.Colors.textPrimary.color)
                .padding(.bottom, 6)
            bodyText
                .font(T.Typography.sheetBody.font)
                .foregroundStyle(T.Colors.textSecondary.color)
                .lineSpacing(T.Typography.sheetBody.lineHeight - 15)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 12)
            if !affectedPaths.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(affectedPaths, id: \.self) { path in
                        Text(abbreviateHome(path))
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundStyle(T.Colors.textSecondary.color)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .help(path)
                    }
                }
                .padding(.bottom, 12)
            }
            if agent == .codex {
                Button(action: toggleDiff) {
                    HStack(spacing: 6) {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 9, weight: .semibold))
                            .rotationEffect(.degrees(showDiff ? 90 : 0))
                        Text(showDiff ? "Hide the exact change" : "Show the exact change")
                    }
                    .font(.system(size: 12))
                    .foregroundStyle(T.Colors.textTertiary.color)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            } else {
                ClaudeHooksDisclosure(expanded: showDiff, toggle: toggleDiff)
                    .fixedSize()
            }
            if showDiff {
                Group {
                    if agent == .codex {
                        ScrollView([.vertical, .horizontal]) {
                            VStack(alignment: .leading, spacing: 0) {
                                ForEach(Array(diff.split(separator: "\n", omittingEmptySubsequences: false).enumerated()), id: \.offset) { _, line in
                                    Text(line.isEmpty ? " " : String(line))
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundStyle(T.Colors.textPrimary.color)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .background(tint(line))
                                }
                            }
                            .padding(8)
                        }
                        .frame(maxHeight: 200)
                        .fixedSize(horizontal: false, vertical: true)
                    } else {
                        ClaudeHooksDiff(text: diff)
                            .frame(height: min(200, 16 + CGFloat(diff.components(separatedBy: "\n").count) * 14))
                    }
                }
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(T.Colors.windowBackground.color))
                .padding(.top, 8)
            }
            HStack(spacing: 8) {
                Spacer()
                SheetButton(title: cancelTitle, primary: false) { done(false) }
                    .keyboardShortcut(.cancelAction)
                SheetButton(title: confirmationTitle, primary: true) { done(true) }
                    .keyboardShortcut(.defaultAction)
            }
            .padding(.top, 20)
        }
        .padding(.top, 22)
        .padding(.horizontal, 24)
        .padding(.bottom, 20)
        .frame(width: T.Layout.sheetWidth)
        .background(T.Colors.elevatedBackground.color)
    }

    private func toggleDiff() {
        withAnimation(T.Motion.reduceMotion ? nil : .easeOut(duration: 0.16)) { showDiff.toggle() }
    }

    private var bodyText: Text {
        if agent != .codex {
            if !install {
                return Text("lmux removes its Claude Code hooks block from the shell startup files shown below. Open a new tab to start a shell without the block.")
            }
            let details = "lmux adds a shell startup block and removes its legacy hooks from the Claude Code settings shown here. "
                + "Open a new tab and run claude after installing. Reopen this preview from lmux → Install Claude Code Hooks…"
            if update {
                return Text(details + " For a separate legacy settings file, run lmux-hook install --settings <path>.")
            }
            return Text(details)
        }
        if update {
            return Text("The hooks in ") + Text(shownPath).font(.system(size: 11.5, design: .monospaced))
                + Text(" run an lmux-hook from another copy of lmux, so the sidebar can’t show what \(agent.displayName) is doing. "
                       + "Updating changes only that path; everything else in the file stays the same.")
        }
        if !install {
            return Text("This is the exact change to ") + Text(shownPath).font(.system(size: 11.5, design: .monospaced))
                + Text(". Everything else in the file stays byte for byte the same.")
        }
        return Text("lmux adds a few hooks to ") + Text(shownPath).font(.system(size: 11.5, design: .monospaced))
            + Text(" so the sidebar can show when Codex is running, done, or waiting on you. Codex asks once to trust "
                   + "new hooks: choose “Trust all and continue” the next time it starts. "
                   + "Uninstalling the hooks restores the file byte for byte.")
    }

    private func tint(_ line: Substring) -> Color {
        if line.hasPrefix("+"), !line.hasPrefix("+++") { return T.Colors.stateDone.color.opacity(0.12) }
        if line.hasPrefix("-"), !line.hasPrefix("---") { return T.Colors.stateFailed.color.opacity(0.12) }
        return .clear
    }

    /// The payoff: three static rows drawn by the sidebar's own row view.
    private var previewCard: some View {
        VStack(spacing: T.Layout.rowGap) {
            WorkspaceRowContent(title: "payments refactor", accent: 0, state: .needsInput("Allow pnpm db:migrate?"),
                                detail: .init(text: "Allow pnpm db:migrate?", tone: .needsInput), unread: 0, selected: false)
            WorkspaceRowContent(title: "flaky IME test", accent: 2, state: .running("Bash · swift test"),
                                detail: .init(text: "Bash · swift test", tone: .secondary), unread: 0, selected: false)
            WorkspaceRowContent(title: "bench script", accent: 3, state: .done("RSS table is ready"),
                                detail: .init(text: "RSS table is ready", tone: .secondary, age: "4m"), unread: 0, selected: false)
        }
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(T.Colors.windowBackground.color))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(T.Colors.separator.color, lineWidth: 1))
        .accessibilityHidden(true)
    }
}

private struct ClaudeHooksDisclosure: NSViewRepresentable {
    let expanded: Bool
    let toggle: () -> Void

    final class Coordinator: NSObject {
        var toggle: () -> Void

        init(toggle: @escaping () -> Void) { self.toggle = toggle }

        @objc func click() { toggle() }
    }

    func makeCoordinator() -> Coordinator { Coordinator(toggle: toggle) }

    func makeNSView(context: Context) -> NSButton {
        let button = NSButton(title: "", target: context.coordinator, action: #selector(Coordinator.click))
        button.isBordered = false
        button.imagePosition = .imageLeading
        button.font = .systemFont(ofSize: 12)
        button.contentTintColor = T.Colors.textTertiary.nsColor
        return button
    }

    func updateNSView(_ button: NSButton, context: Context) {
        context.coordinator.toggle = toggle
        button.title = expanded ? "Hide file changes" : "Show file changes"
        let symbol = NSImage(systemSymbolName: expanded ? "chevron.down" : "chevron.right", accessibilityDescription: nil)
        button.image = symbol?.withSymbolConfiguration(.init(pointSize: 9, weight: .semibold))
    }
}

private struct ClaudeHooksDiff: NSViewRepresentable {
    let text: String

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        scroll.drawsBackground = false
        scroll.hasHorizontalScroller = true
        scroll.autohidesScrollers = true
        guard let document = scroll.documentView as? NSTextView else { return scroll }
        document.drawsBackground = false
        document.isEditable = false
        document.isHorizontallyResizable = true
        document.maxSize.width = .greatestFiniteMagnitude
        document.autoresizingMask = []
        document.textContainerInset = NSSize(width: 8, height: 8)
        document.textContainer?.widthTracksTextView = false
        document.textContainer?.containerSize.width = .greatestFiniteMagnitude
        document.setAccessibilityLabel("File changes")
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let document = scroll.documentView as? NSTextView, document.string != text else { return }
        let styled = NSMutableAttributedString(string: text, attributes: [
            .font: NSFont.monospacedSystemFont(ofSize: 11, weight: .regular),
            .foregroundColor: T.Colors.textPrimary.nsColor
        ])
        var location = 0
        for line in text.components(separatedBy: "\n") {
            let length = line.utf16.count
            if line.hasPrefix("+"), !line.hasPrefix("+++") {
                styled.addAttribute(.backgroundColor, value: T.Colors.stateDone.nsColor.withAlphaComponent(0.12),
                                    range: NSRange(location: location, length: length))
            } else if line.hasPrefix("-"), !line.hasPrefix("---") {
                styled.addAttribute(.backgroundColor, value: T.Colors.stateFailed.nsColor.withAlphaComponent(0.12),
                                    range: NSRange(location: location, length: length))
            }
            location += length + 1
        }
        document.textStorage?.setAttributedString(styled)
    }
}

/// 28pt sheet button: neutral (`rowSelected` fill) or primary (`accent`).
struct SheetButton: View {
    let title: String
    let primary: Bool
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: primary ? .semibold : .regular))
                .foregroundStyle((primary ? T.Colors.onAccent : T.Colors.textPrimary).color)
                .padding(.horizontal, 14)
                .frame(height: 28)
                .background(RoundedRectangle(cornerRadius: T.Radius.button, style: .continuous)
                    .fill(primary ? T.Colors.accent.color : T.Colors.rowSelected.color))
                .overlay(RoundedRectangle(cornerRadius: T.Radius.button, style: .continuous)
                    .fill(hover ? T.Colors.rowHover.color : .clear))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
    }
}
