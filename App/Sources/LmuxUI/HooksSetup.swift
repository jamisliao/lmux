import AppKit
import GhosttyKit
import LmuxHooks
import LmuxTerminal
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

    static func claudeShellContext() throws -> (home: URL, environment: [String: String], testRunRoot: URL?) {
        let environment = ProcessInfo.processInfo.environment
        guard Bundle.main.executableURL?.lastPathComponent == "lmux-apptest" else {
            return (FileManager.default.homeDirectoryForCurrentUser, environment, nil)
        }
        guard let homePath = environment["LMUX_APPTEST_HOOKS_HOME"], let tmp = environment["TMPDIR"] else {
            throw CocoaError(.fileReadInvalidFileName)
        }
        let home = URL(fileURLWithPath: homePath, isDirectory: true)
        let root = URL(fileURLWithPath: tmp, isDirectory: true).deletingLastPathComponent().resolvingSymlinksInPath()
        let testPrefix = environment["LMUX_APPTEST_SESSION_HOOKS"] == "real-claude" ? "lmux-e2e." : "lmux-apptest."
        guard root.lastPathComponent.hasPrefix(testPrefix),
              home.resolvingSymlinksInPath().path == root.path + "/hooks-home" else {
            throw CocoaError(.fileReadInvalidFileName)
        }
        return (home, [:], root)
    }

    static func terminalLoginShell(command: String?) throws -> String {
        // Shell arguments and wrapper commands can disable or change the startup files.
        guard let command, command.range(of: #"^/[A-Za-z0-9_./+-]+\z"#, options: .regularExpression) != nil else {
            throw ClaudeMigrationError.unverifiedTerminalCommand
        }
        let executable = URL(fileURLWithPath: command)
        guard ["zsh", "bash"].contains(executable.lastPathComponent),
              executable.resolvingSymlinksInPath().lastPathComponent == executable.lastPathComponent,
              FileManager.default.isExecutableFile(atPath: command) else {
            throw ClaudeMigrationError.unverifiedTerminalCommand
        }
        return command
    }

    static func claudeStatus(settingsPath: String, terminalCommand: String?,
                             paneCommand: String?) throws -> ShellStartupInstaller.Status {
        let shell = try claudeShellContext()
        // The harness substitutes a shell wrapper for pane execution and uses an isolated home.
        let loginShell = try terminalLoginShell(command: (shell.testRunRoot == nil ? paneCommand : nil) ?? terminalCommand)
        return try ShellStartupInstaller.status(home: shell.home, loginShell: loginShell,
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
        guard let config = LmuxConfig.load() else { return false }
        defer { ghostty_config_free(config) }
        let command = ghostty_config_lmux_shell_command(config).flatMap { String(validatingCString: $0) }
        return (try? claudeStatus(settingsPath: settingsPath, terminalCommand: command,
                                  paneCommand: LmuxPaths().paneCommand))?.isInstalled ?? false
    }

    public static func moveToApplicationsMessage(for agent: AgentKind) -> String {
        let agentName = agent == .claude ? "Claude Code" : agent.displayName
        return "macOS is running lmux from a temporary copy, so \(agentName) hooks installed now "
            + "would stop working after you quit. Quit lmux, drag lmux.app to Applications, and open it from there."
    }

    public static func shouldContinueOnboarding(firstRun: Bool, update: Bool) -> Bool {
        firstRun || update
    }

    public static func statusLineStatus(settingsPath: String, hookBinary: String) -> StatusLineInstaller.InstallStatus {
        let text = try? HookInstaller.read(settingsPath)
        return (try? StatusLineInstaller.status(of: text, currentHookPath: hookBinary)) ?? .notInstalled
    }

    public static func planStatusLineInstall(settingsPath: String, hookBinary: String) throws -> HookInstaller.Change {
        try StatusLineInstaller.planInstall(settingsPath: settingsPath, hookPath: hookBinary)
    }

    public static func planStatusLineUninstall(settingsPath: String) throws -> HookInstaller.Change {
        try StatusLineInstaller.planUninstall(settingsPath: settingsPath)
    }

    public static func applyStatusLine(_ change: HookInstaller.Change) throws {
        try StatusLineInstaller.apply(change)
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

enum ClaudeMigrationError: LocalizedError {
    case unverifiedTerminalCommand
    case terminalCommandChanged
    case scopedSettingsUnavailable(path: String, reason: String)
    case verificationUnavailable

    var errorDescription: String? {
        switch self {
        case .unverifiedTerminalCommand:
            return "lmux can verify startup files for a terminal command set to the absolute path of zsh or Bash without arguments. Check your terminal command before installing the Claude Code hooks."
        case .terminalCommandChanged:
            return "The terminal’s login shell changed while the preview was open."
        case .scopedSettingsUnavailable(let path, let reason):
            return "Could not prepare scoped Claude Code settings at \(path). \(reason)"
        case .verificationUnavailable:
            return "Could not verify scoped hooks in a new pane. The legacy hooks are still installed."
        }
    }
}

struct PendingClaudeMigration {
    let id: UUID
    let paneID: String
    let probeSettings: URL
    let startup: URL
    let startupSnapshot: ShellStartupInstaller.StartupSnapshot
    let configFile: Data?
    let configRevision: Int
    let deadline: DispatchTime
    let change: HookInstaller.Change
    let shellPristine: URL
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
    private var claudeTerminalCommand: String? {
        runtime.app.flatMap { ghostty_app_lmux_shell_command($0) }.flatMap { String(validatingCString: $0) }
    }

    func claudeStatus(settingsPath: String) throws -> ShellStartupInstaller.Status {
        try HooksSetup.claudeStatus(settingsPath: settingsPath, terminalCommand: claudeTerminalCommand,
                                   paneCommand: paths.paneCommand)
    }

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
        let status = try? claudeStatus(settingsPath: settings)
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

    func presentMoveToApplications(agent: AgentKind = .claude) {
        let a = NSAlert()
        a.messageText = "Move lmux to Applications first"
        a.informativeText = HooksSetup.moveToApplicationsMessage(for: agent)
        a.beginSheetModal(for: window)
    }

    func presentHooksSheet(install: Bool, firstRun: Bool = false, update: Bool = false, agent: AgentKind = .claude,
                           settingsPath: String? = nil) {
        guard !headless || headlessHooksSheetPresenter != nil else { return }
        guard agent != .claude else {
            presentClaudeHooksPreview(install: install, update: update, settingsPath: settingsPath)
            return
        }
        if install, let hook = paths.hookBinary, HooksSetup.runsFromTemporaryCopy(hook) {
            if !headless { presentMoveToApplications(agent: agent) }
            return
        }
        let settings: String
        let name: String
        switch agent {
        case .claude:
            settings = settingsPath ?? HooksSetup.settingsPath()
            name = "Claude Code"
        case .codex:
            settings = settingsPath ?? CodexHooksSetup.hooksPath()
            name = "Codex"
        case .agy:
            settings = settingsPath ?? AgyHooksSetup.hooksPath()
            name = "Antigravity"
        }
        let ch: HookInstaller.Change
        do {
            if install {
                guard let hook = paths.hookBinary else { return }
                switch agent {
                case .claude: return
                case .codex: ch = try CodexHooksSetup.planInstall(hooksPath: settings, hookBinary: hook)
                case .agy: ch = try AgyHooksSetup.planInstall(hooksPath: settings, hookBinary: hook)
                }
            } else {
                switch agent {
                case .claude: return
                case .codex: ch = try CodexHooksSetup.planUninstall(hooksPath: settings)
                case .agy: ch = try AgyHooksSetup.planUninstall(hooksPath: settings)
                }
            }
        } catch {
            guard !headless else { return }
            let a = NSAlert()
            a.messageText = "Can’t edit \(settings)"
            a.informativeText = "\(error) Check that it’s valid JSON, then choose lmux → "
                + (install ? "Install \(name) Hooks…" : "Uninstall \(name) Hooks…") + " again."
            a.beginSheetModal(for: window)
            return
        }
        if !ch.changed {
            guard !headless else { return }
            let alert = NSAlert()
            alert.messageText = install ? "\(name) hooks are already installed" : "No lmux hooks to uninstall"
            alert.beginSheetModal(for: window)
            return
        }
        let complete: (NSApplication.ModalResponse) -> Void = { [weak self] resp in
            if firstRun {
                let doneKey: String
                switch agent {
                case .claude: doneKey = HooksSetup.onboardingDoneKey
                case .codex: doneKey = CodexHooksSetup.onboardingDoneKey
                case .agy: doneKey = AgyHooksSetup.onboardingDoneKey
                }
                UserDefaults.standard.set(true, forKey: doneKey)
            }
            guard let self else { return }
            if resp == .OK, let error = self.applyHooksChange(ch), !self.headless {
                let a = NSAlert()
                a.messageText = install ? "Couldn’t install the \(name) hooks" : "Couldn’t uninstall the \(name) hooks"
                let menuItem = install ? "Install \(name) Hooks…" : "Uninstall \(name) Hooks…"
                if (error as? HookInstaller.InstallError) == .changedSincePlanned(ch.path) {
                    a.informativeText = "\(error). Choose \(menuItem) to review a new preview."
                } else {
                    a.informativeText = "\(error) Check that \(settings) is valid JSON, then try \(menuItem) again."
                }
                a.alertStyle = .warning
                // After this sheet has gone (one sheet at a time).
                DispatchQueue.main.async { a.beginSheetModal(for: self.window) }
            }
            self.settingsModel?.refreshHooks()
            self.focusCurrent()
            // Onboarding & stale updates run one agent sheet at a time: Claude Code -> Codex -> Antigravity.
            if HooksSetup.shouldContinueOnboarding(firstRun: firstRun, update: update) {
                switch agent {
                case .claude: break
                case .codex: DispatchQueue.main.async { self.offerAgyHooksIfNeeded() }
                case .agy: break
                }
            }
        }
        let content = HooksSheetView(install: install, update: update, diff: HooksSetup.diff(ch),
                                     settingsPath: settings, cancelTitle: firstRun || install ? "Not Now" : "Cancel",
                                     agent: agent) { [weak self] confirmed in
            guard let self else { return }
            let response: NSApplication.ModalResponse = confirmed ? .OK : .cancel
            if self.headless {
                self.headlessHooksSheetPresenter?(nil)
                complete(response)
            } else if let sheet = self.window.attachedSheet {
                self.window.endSheet(sheet, returnCode: response)
            }
        }
        if headless {
            headlessHooksSheetPresenter?(content)
        } else {
            window.beginSheet(HooksSheet.window(content: content), completionHandler: complete)
        }
    }

    func planClaudeHooksPreview(install: Bool, settingsPath: String? = nil) throws -> ClaudeHooksPreview {
        let shell = try HooksSetup.claudeShellContext()
        let settings = settingsPath ?? HooksSetup.settingsPath()
        let legacyPristine = paths.stateDir.appendingPathComponent("hooks-pristine", isDirectory: true)
        let shellPristine = ShellStartupInstaller.pristineDirectory(home: shell.home)
        let changes: [HookInstaller.Change]
        let legacyRemoval: (settings: String, startup: String)?
        if install {
            let loginShell = try HooksSetup.terminalLoginShell(
                command: (shell.testRunRoot == nil ? paths.paneCommand : nil) ?? claudeTerminalCommand)
            changes = try ShellStartupInstaller.planMigration(home: shell.home, loginShell: loginShell,
                                                              settingsPath: settings, pristineDirectory: legacyPristine,
                                                              environment: shell.environment)
            legacyRemoval = changes.last?.path == settings
                ? ShellStartupInstaller.loginStartupPath(home: shell.home, loginShell: loginShell).map { (settings, $0) } : nil
        } else {
            changes = try ShellStartupInstaller.planUninstall(home: shell.home, pristineDirectory: shellPristine,
                                                              fallbackPristineDirectory: legacyPristine)
            legacyRemoval = nil
        }
        if let root = shell.testRunRoot {
            let destinations = changes.map { URL(fileURLWithPath: $0.path) } + [legacyPristine, shellPristine]
            let rootComponents = root.standardizedFileURL.pathComponents
            if let destination = destinations.map({ $0.resolvingSymlinksInPath().standardizedFileURL }).first(where: {
                let components = $0.pathComponents
                return components.count <= rootComponents.count || !components.starts(with: rootComponents)
            }) {
                throw CocoaError(.fileWriteInvalidFileName,
                                 userInfo: [NSFilePathErrorKey: destination.path, "fixtureRoot": root.path])
            }
        }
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
        if let pendingClaudeMigration { clearClaudeMigration(pendingClaudeMigration) }
        var completed: [String] = []
        for change in preview.changes {
            do {
                let requiredStartup = preview.legacyRemoval?.settings == change.path ? preview.legacyRemoval?.startup : nil
                if let requiredStartup {
                    let shell = try HooksSetup.claudeShellContext()
                    let loginShell = try HooksSetup.terminalLoginShell(
                        command: (shell.testRunRoot == nil ? paths.paneCommand : nil) ?? claudeTerminalCommand)
                    guard ShellStartupInstaller.loginStartupPath(home: shell.home, loginShell: loginShell) == requiredStartup else {
                        throw ClaudeMigrationError.terminalCommandChanged
                    }
                    try prepareClaudeHooksSettings()
                    try verifyClaudeMigration(change, startup: requiredStartup, shellPristine: preview.shellPristine)
                    return nil
                }
                try ShellStartupInstaller.apply(change, pristineDirectory: preview.shellPristine,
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

    private func verifyClaudeMigration(_ change: HookInstaller.Change, startup: String, shellPristine: URL) throws {
        guard hookServer != nil, let hook = paths.hookBinary else { throw ClaudeMigrationError.verificationUnavailable }
        let startup = URL(fileURLWithPath: startup)
        let startupSnapshot = try ShellStartupInstaller.startupSnapshot(for: startup)
        let id = UUID()
        let paneID = UUID().uuidString
        let deadline = DispatchTime.now() + 120
        let probe = paths.claudeVerificationSettings
        try SessionHooks.writeVerification(to: probe, hookPath: hook, id: id)
        let pending = PendingClaudeMigration(id: id, paneID: paneID, probeSettings: probe,
                                            startup: startup, startupSnapshot: startupSnapshot,
                                            configFile: try? Data(contentsOf: LmuxConfig.configFile),
                                            configRevision: claudeTerminalConfigRevision,
                                            deadline: deadline,
                                            change: change, shellPristine: shellPristine)
        pendingClaudeMigration = pending
        let directory = model.selected?.focusedPane?.cwd ?? LmuxConfig.workingDirectory()
        let pane = makePane(id: paneID, cwd: directory, verificationSettings: probe)
        guard pane.surface?.surface != nil else {
            clearClaudeMigration(pending)
            discard(pane)
            throw ClaudeMigrationError.verificationUnavailable
        }
        insertWorkspace(pane, select: true)
        showCard(pane, message: NSAttributedString(string: "Verify Claude Code hooks"),
                 detail: "Run claude in this new pane. lmux will keep the legacy hooks until this pane delivers a scoped event.",
                 confirmTitle: "OK", passive: true, onConfirm: {}, onCancel: { [weak self] in self?.clearClaudeMigration(pending) })
        DispatchQueue.main.asyncAfter(deadline: deadline) { [weak self] in
            guard let self, self.pendingClaudeMigration?.id == id else { return }
            self.clearClaudeMigration(pending)
            self.showClaudeMigrationResult(paneID: paneID, detail: "Verification timed out. The legacy hooks are still installed.")
        }
    }

    func receiveClaudeMigrationVerification(_ event: HookEvent, from pane: Pane) {
        guard let pending = pendingClaudeMigration, event.scopedVerification == pending.id,
              pane.id == pending.paneID, event.agent == .claude, event.kind == .sessionStart,
              !(event.sessionID ?? "").isEmpty, let group = event.claudePGID, group > 0,
              group == pane.foregroundPID, DispatchTime.now() < pending.deadline else { return }
        clearClaudeMigration(pending)
        do {
            let expected = URL(fileURLWithPath: pending.change.path).resolvingSymlinksInPath()
            guard let observed = event.verificationLegacySettings, observed.hasPrefix("/"),
                  expected.path == URL(fileURLWithPath: observed).resolvingSymlinksInPath().path else {
                throw ClaudeMigrationError.verificationUnavailable
            }
            guard pending.configRevision == claudeTerminalConfigRevision,
                  (try? Data(contentsOf: LmuxConfig.configFile)) == pending.configFile else {
                throw ClaudeMigrationError.terminalCommandChanged
            }
            try prepareClaudeHooksSettings()
            try ShellStartupInstaller.apply(pending.change, pristineDirectory: pending.shellPristine,
                                            requiredStartupPath: pending.startup.path,
                                            legacyPristineDirectory: paths.stateDir.appendingPathComponent("hooks-pristine", isDirectory: true),
                                            verifiedStartup: pending.startupSnapshot)
            showClaudeMigrationResult(paneID: pane.id, detail: "Scoped hooks verified. Open a new pane for future Claude Code sessions.")
        } catch {
            showClaudeMigrationResult(paneID: pane.id, detail: "Migration paused. \(error.localizedDescription)")
        }
        settingsModel?.refreshHooks()
    }

    func clearClaudeMigration(_ pending: PendingClaudeMigration) {
        guard pendingClaudeMigration?.id == pending.id else { return }
        pendingClaudeMigration = nil
        try? FileManager.default.removeItem(at: pending.probeSettings)
        if let pane = pane(id: pending.paneID) { dismissCard(pane) }
    }

    private func showClaudeMigrationResult(paneID: String, detail: String) {
        guard let pane = pane(id: paneID) else { return }
        showCard(pane, message: NSAttributedString(string: "Claude Code hook migration"),
                 detail: detail, confirmTitle: "OK", passive: true, onConfirm: {})
    }

    /// Apply the exact preview the user confirmed. An edit made while the sheet was open
    /// requires a new preview and confirmation.
    func applyHooksChange(_ ch: HookInstaller.Change, statusLine: Bool = false) -> Error? {
        do {
            if statusLine {
                try HooksSetup.applyStatusLine(ch)
            } else {
                try HooksSetup.apply(ch)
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
    @objc func installAgyHooksMenu(_ sender: Any?) { presentHooksSheet(install: true, agent: .agy) }
    @objc func uninstallAgyHooksMenu(_ sender: Any?) { presentHooksSheet(install: false, agent: .agy) }
}

extension LmuxController {
    func presentStatusLineSheet(install: Bool, update: Bool = false) {
        guard !headless else { return }
        if install, let hook = paths.hookBinary, HooksSetup.runsFromTemporaryCopy(hook) { presentMoveToApplications(); return }
        let settings = HooksSetup.settingsPath()
        let ch: HookInstaller.Change
        do {
            if install {
                guard let hook = paths.hookBinary else { return }
                ch = try HooksSetup.planStatusLineInstall(settingsPath: settings, hookBinary: hook)
            } else {
                ch = try HooksSetup.planStatusLineUninstall(settingsPath: settings)
            }
        } catch {
            let a = NSAlert()
            a.messageText = "Can’t edit \(settings)"
            a.informativeText = "\(error)"
            a.beginSheetModal(for: window)
            return
        }
        guard ch.changed else {
            let alert = NSAlert()
            alert.messageText = install ? "StatusLine bridge is already installed" : "No lmux StatusLine bridge to uninstall"
            alert.beginSheetModal(for: window)
            return
        }
        let sheet = StatusLineSheet.window(install: install, update: update, diff: HooksSetup.diff(ch), settingsPath: settings) { [weak self] confirmed in
            guard let self, let s = self.window.attachedSheet else { return }
            self.window.endSheet(s, returnCode: confirmed ? .OK : .cancel)
        }
        window.beginSheet(sheet) { [weak self] resp in
            guard let self else { return }
            if resp == .OK, let error = self.applyHooksChange(ch, statusLine: true) {
                let a = NSAlert()
                a.messageText = install ? "Couldn’t install StatusLine bridge" : "Couldn’t uninstall StatusLine bridge"
                if (error as? HookInstaller.InstallError) == .changedSincePlanned(ch.path) {
                    a.informativeText = "\(error). In Settings, reopen the StatusLine bridge preview to review the new changes."
                } else {
                    a.informativeText = "\(error)"
                }
                a.alertStyle = .warning
                DispatchQueue.main.async { a.beginSheetModal(for: self.window) }
            }
            self.settingsModel?.refreshHooks()
            self.focusCurrent()
        }
    }
}

private enum StatusLineSheet {
    @MainActor static func window(install: Bool, update: Bool, diff: String, settingsPath: String,
                                  done: @escaping (Bool) -> Void) -> NSWindow {
        let vc = NSHostingController(rootView: StatusLineSheetView(install: install, update: update, diff: diff,
                                                                   settingsPath: settingsPath, done: done))
        vc.sizingOptions = .preferredContentSize
        let w = NSWindow(contentViewController: vc)
        w.styleMask = [.titled, .fullSizeContentView]
        w.titlebarAppearsTransparent = true
        w.titleVisibility = .hidden
        w.backgroundColor = T.Colors.elevatedBackground.nsColor
        return w
    }
}

private struct StatusLineSheetView: View {
    let install: Bool
    let update: Bool
    let diff: String
    let settingsPath: String
    let done: (Bool) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(update ? "Update lmux StatusLine bridge" : install ? "Install lmux StatusLine bridge" : "Uninstall lmux StatusLine bridge?")
                .font(T.Typography.sheetTitle.font)
                .foregroundStyle(T.Colors.textPrimary.color)
            Text(install
                 ? "Wraps your existing Claude Code statusLine (preserving claude-hud, padding, and refreshInterval) and streams official Context %, cost, and 5h/7d rate limits to lmux."
                 : "Restores your original statusLine command and settings in \(settingsPath).")
                .font(T.Typography.sheetBody.font)
                .foregroundStyle(T.Colors.textSecondary.color)
                .fixedSize(horizontal: false, vertical: true)
            ScrollView([.vertical, .horizontal]) {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(diff.split(separator: "\n", omittingEmptySubsequences: false).enumerated()), id: \.offset) { _, line in
                        Text(line.isEmpty ? " " : String(line))
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(T.Colors.textPrimary.color)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(8)
            }
            .frame(maxHeight: 200)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(T.Colors.windowBackground.color))
            HStack(spacing: 8) {
                Spacer()
                SheetButton(title: "Cancel", primary: false) { done(false) }
                    .keyboardShortcut(.cancelAction)
                SheetButton(title: update ? "Update" : install ? "Install" : "Uninstall", primary: true) { done(true) }
                    .keyboardShortcut(.defaultAction)
            }
            .padding(.top, 6)
        }
        .padding(22)
        .frame(width: T.Layout.sheetWidth)
        .background(T.Colors.elevatedBackground.color)
    }
}

// MARK: - Sheet (POLISH.md 12)

/// The hooks sheet: shows the payoff (three sidebar rows), says what changes in one paragraph,
/// and keeps the exact diff one click away. The uninstall variant has no preview and opens the diff.
enum HooksSheet {
    @MainActor static func window(install: Bool, update: Bool = false, diff: String, settingsPath: String, cancelTitle: String,
                                  agent: AgentKind = .claude, affectedPaths: [String] = [],
                                  done: @escaping (Bool) -> Void) -> HooksSheetWindow {
        window(content: HooksSheetView(install: install, update: update, diff: diff, settingsPath: settingsPath,
                                      cancelTitle: cancelTitle, agent: agent, affectedPaths: affectedPaths, done: done))
    }

    @MainActor static func window(content: HooksSheetView) -> HooksSheetWindow {
        let vc = NSHostingController(rootView: content)
        vc.sizingOptions = .preferredContentSize
        let w = HooksSheetWindow(contentViewController: vc)
        w.choose = content.done
        w.styleMask = [.titled, .fullSizeContentView]
        w.titlebarAppearsTransparent = true
        w.titleVisibility = .hidden
        w.backgroundColor = T.Colors.elevatedBackground.nsColor
        let name: String
        switch content.agent {
        case .claude: name = "Claude Code"
        case .codex: name = "Codex"
        case .agy: name = "Antigravity"
        }
        w.setAccessibilityLabel(content.install ? "Install \(name) hooks" : "Uninstall \(name) hooks")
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
    private var agentName: String {
        switch agent {
        case .claude: return "Claude Code"
        case .codex: return "Codex"
        case .agy: return "Antigravity"
        }
    }
    private var title: String {
        if update { return agent == .claude ? "Migrate Claude Code hooks" : "Update lmux’s \(agentName) hooks" }
        return install ? "Know when \(agent.displayName) needs you" : "Uninstall lmux’s \(agentName) hooks?"
    }
    private var confirmationTitle: String {
        if update { return agent == .claude ? "Migrate Hooks" : "Update Hooks" }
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
            let details = "lmux adds a shell startup block. If legacy hooks are present, run claude in the verification pane before lmux removes them. "
                + "Open a new tab and run claude after installing. Reopen this preview from lmux → Install Claude Code Hooks…"
            if update {
                return Text(details + " lmux-hook install --settings <path> can prepare the startup block from the command line.")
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
        switch agent {
        case .codex:
            return Text("lmux adds a few hooks to ") + Text(shownPath).font(.system(size: 11.5, design: .monospaced))
                + Text(" so the sidebar can show when Codex is running, done, or waiting on you. Codex asks once to trust "
                       + "new hooks: choose “Trust all and continue” the next time it starts. "
                       + "Uninstalling the hooks restores the file byte for byte.")
        case .agy:
            return Text("lmux adds an ") + Text("\"lmux\"").font(.system(size: 11.5, design: .monospaced))
                + Text(" hook group to ") + Text(shownPath).font(.system(size: 11.5, design: .monospaced))
                + Text(" so the sidebar can show when Antigravity is running, done, or waiting on you. "
                       + "Outside lmux, hooks pass through immediately with zero interference. "
                       + "Uninstalling the hooks restores the file byte for byte.")
        case .claude:
            return Text("lmux adds a few hooks to ") + Text(shownPath).font(.system(size: 11.5, design: .monospaced))
                + Text(" so the sidebar can show when Claude is running, done, or waiting on you. Claude runs exactly as before. "
                       + "The first time an agent in another pane needs you, lmux sends a macOS notification, and macOS will ask you to allow it. "
                       + "Uninstalling the hooks restores the file byte for byte.")
        }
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
