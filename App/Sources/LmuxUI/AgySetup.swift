import AppKit
import LmuxHooks

/// Antigravity (`agy` CLI) hooks setup: the paths and plans the sheet and Settings use.
public enum AgyHooksSetup {
    public static let onboardingDoneKey = "agyHooksOnboardingDone"
    public static let updateOfferedKey = "agyHooksUpdateOfferedFor"

    public static func hooksPath() -> String { AgyHookInstaller.defaultHooksPath() }

    public static func planInstall(hooksPath: String, hookBinary: String) throws -> HookInstaller.Change {
        try AgyHookInstaller.planInstall(hooksPath: hooksPath, hookPath: hookBinary)
    }

    public static func planUninstall(hooksPath: String) throws -> HookInstaller.Change {
        try AgyHookInstaller.planUninstall(hooksPath: hooksPath, pristineDirectory: HooksSetup.pristineDirectory)
    }

    public static func isInstalled(hooksPath: String = hooksPath()) -> Bool {
        AgyHookInstaller.isComplete(hooksPath: hooksPath)
    }

    /// lmux's Antigravity hooks are out of date (point to another `lmux-hook` binary, or
    /// have mismatched event commands or narrowed tool coverage). Disabled groups are inactive.
    public static func installedHookIsStale(hooksPath: String, hookBinary: String) -> Bool {
        guard let text = try? HookInstaller.read(hooksPath),
              let status = try? HookInstaller.status(of: text, target: AgyHookInstaller.target),
              !status.isDisabled else { return false }
        for (event, cmds) in status.commandsByEvent {
            let expected = HookInstaller.command(hookPath: hookBinary, argument: AgentKind.agy.rawValue, event: event, style: .agyLifecycle)
            if status.missingEvents.contains(event) || cmds.contains(where: { $0 != expected }) { return true }
        }
        return false
    }
}

extension LmuxController {
    /// After Codex's onboarding: offer Antigravity's hooks when Antigravity is on this Mac (once),
    /// or an update when lmux's Antigravity hooks point at another lmux-hook (once per path).
    func offerAgyHooksIfNeeded() {
        guard !headless, let hook = paths.hookBinary, FileManager.default.isExecutableFile(atPath: hook) else { return }
        let path = AgyHooksSetup.hooksPath()
        let defaults = UserDefaults.standard
        if AgyHooksSetup.installedHookIsStale(hooksPath: path, hookBinary: hook),
           defaults.string(forKey: AgyHooksSetup.updateOfferedKey) != hook {
            presentWhenWindowIsUp { c in
                defaults.set(hook, forKey: AgyHooksSetup.updateOfferedKey)
                c.presentHooksSheet(install: true, update: true, agent: .agy)
            }
            return
        }
        guard !defaults.bool(forKey: AgyHooksSetup.onboardingDoneKey), AgyHookInstaller.isInstalled() else { return }
        if AgyHooksSetup.isInstalled(hooksPath: path) {
            defaults.set(true, forKey: AgyHooksSetup.onboardingDoneKey)
            return
        }
        presentWhenWindowIsUp { $0.presentHooksSheet(install: true, firstRun: true, agent: .agy) }
    }

    /// Capture how the pane's `agy` was started (its argv, read once at SessionStart), so restore
    /// resumes it with the same safe flags via `agy … --resume <id>`.
    func captureAgyResumeCommand(_ pane: Pane, _ e: HookEvent, sessionID sid: String) {
        let p = e.claudePID ?? ClaudeProcess.representative(ofGroup: pane.foregroundPID)
        let tail = " --resume " + ClaudeCommand.shellQuote(sid)
        guard let cl = p.flatMap(ClaudeProcess.commandLine), let first = cl.argv.first, Self.isAgyArgument(first) else {
            if !(pane.resumeCommand?.hasSuffix(tail) ?? false) {
                pane.resumeCommand = e.kind == .sessionStart ? AgyCommand.resume(argv: nil, sessionID: sid) : nil
            }
            return
        }
        pane.resumeCommand = AgyCommand.resume(argv: cl.argv, sessionID: sid)
    }

    nonisolated static func isAgyArgument(_ a: String) -> Bool {
        (a as NSString).lastPathComponent == "agy"
    }
}
