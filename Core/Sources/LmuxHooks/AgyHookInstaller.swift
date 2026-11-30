import Foundation

/// lmux's hooks for Antigravity (`agy` CLI): `~/.gemini/config/hooks.json` (overridable via
/// `LMUX_AGY_HOOKS_PATH`), edited under the top-level `"lmux"` group via `HookInstaller`.
/// Foreign groups in the shared `hooks.json` (e.g., `secret-and-env-guard`, `orca-status`)
/// remain byte-for-byte untouched.
public enum AgyHookInstaller {
    /// Lifecycle events Antigravity emits that lmux consumes.
    public static let events: [String] = [
        "SessionStart", "PreInvocation", "PostInvocation", "PreToolUse", "PostToolUse", "Stop",
    ]

    public static let target = HookInstaller.Target(
        events: events,
        argument: AgentKind.agy.rawValue,
        appends: false,
        rootKey: "lmux",
        style: .agyLifecycle
    )

    private static func homeDir(environment env: [String: String]) -> String {
        env["HOME"].flatMap { $0.isEmpty ? nil : $0 } ?? NSHomeDirectory()
    }

    /// `$LMUX_AGY_HOOKS_PATH`, else `~/.gemini/config/hooks.json`.
    public static func defaultHooksPath(environment env: [String: String] = ProcessInfo.processInfo.environment) -> String {
        if let override = env["LMUX_AGY_HOOKS_PATH"], !override.isEmpty { return override }
        return URL(fileURLWithPath: homeDir(environment: env), isDirectory: true)
            .appendingPathComponent(".gemini/config/hooks.json").path
    }

    /// Antigravity looks installed: `~/.gemini/config` or `~/.gemini/antigravity-cli` exists,
    /// or an `agy` executable is on `PATH`.
    public static func isInstalled(environment env: [String: String] = ProcessInfo.processInfo.environment) -> Bool {
        let h = homeDir(environment: env)
        let fm = FileManager.default
        for rel in [".gemini/config", ".gemini/antigravity-cli"] {
            var dir: ObjCBool = false
            if fm.fileExists(atPath: "\(h)/\(rel)", isDirectory: &dir), dir.boolValue { return true }
        }
        for p in (env["PATH"] ?? "").split(separator: ":") where fm.isExecutableFile(atPath: "\(p)/agy") {
            return true
        }
        return false
    }

    public static func planInstall(hooksPath: String, hookPath: String) throws -> HookInstaller.Change {
        try HookInstaller.planInstall(settingsPath: hooksPath, hookPath: hookPath, target: target)
    }

    public static func planUninstall(hooksPath: String,
                                     pristineDirectory: URL? = HookInstaller.defaultPristineDirectory()) throws -> HookInstaller.Change {
        try HookInstaller.planUninstall(settingsPath: hooksPath, target: target, pristineDirectory: pristineDirectory)
    }

    public static func status(hooksPath: String) throws -> HookInstaller.Status {
        try HookInstaller.status(of: HookInstaller.read(hooksPath), target: target)
    }

    public static func isComplete(hooksPath: String) -> Bool {
        HookInstaller.isComplete(settingsPath: hooksPath, target: target)
    }
}
