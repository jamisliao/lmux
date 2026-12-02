import Foundation
import LmuxHooks

// lmux-hook                      hook mode (invoked by Claude Code; reads hook JSON on stdin)
// lmux-hook codex                hook mode for Codex CLI (same, events tagged "codex")
// lmux-hook agy <Event>          hook mode for Antigravity CLI (tagged "agy", emits JSON stdout)
// lmux-hook install   [--codex|--agy] [--settings <path>] [--hook-path <path>] [--dry-run]
// lmux-hook uninstall [--codex|--agy] [--settings <path>] [--dry-run]
// lmux-hook status    [--codex|--agy] [--settings <path>]
//
// Claude mode prepares the shell startup block. Legacy hooks are retired after App verification.
// --codex edits $CODEX_HOME/hooks.json (default ~/.codex/hooks.json).
// --agy edits $LMUX_AGY_HOOKS_PATH (default ~/.gemini/config/hooks.json, "lmux" group).
//
// Hook mode always exits 0 (Antigravity requires a JSON response on stdout).

func emitAgyResponse(event: String?) {
    let json = (event == "PreToolUse" || event == "Stop") ? "{\"decision\":\"allow\"}\n" : "{}\n"
    let bytes = Array(json.utf8)
    bytes.withUnsafeBytes { raw in
        guard let base = raw.baseAddress else { return }
        var sent = 0
        while sent < bytes.count {
            let n = write(STDOUT_FILENO, base.advanced(by: sent), bytes.count - sent)
            if n > 0 { sent += n; continue }
            if n < 0, errno == EINTR { continue }
            break
        }
    }
}

func runHookMode(agent: AgentKind? = nil, event: String? = nil, scopedVerification: UUID? = nil) -> Never {
    let recognizedEvent: String? = agent == .agy
        ? event.flatMap { AgyHookInstaller.events.contains($0) ? $0 : nil }
        : event
    func finish() -> Never {
        if agent == .agy { emitAgyResponse(event: recognizedEvent) }
        exit(0)
    }
    let startNanos = clock_gettime_nsec_np(CLOCK_REALTIME)
    signal(SIGPIPE, SIG_IGN)
    guard let paneC = getenv("LMUX_PANE_ID"), paneC.pointee != 0 else { finish() }
    guard isatty(STDIN_FILENO) == 0 else { finish() }

    var input: [UInt8] = []
    var buf = [UInt8](repeating: 0, count: 64 * 1024)
    while true {
        let n = buf.withUnsafeMutableBytes { read(STDIN_FILENO, $0.baseAddress, $0.count) }
        if n > 0 { input.append(contentsOf: buf[0..<n]); continue }
        if n < 0, errno == EINTR { continue }
        break
    }

    // The pane's secret: the app drops events for a pane that don't carry its token. LMUX_PANE_NONCE
    // (Codex can strip *TOKEN* names from what it runs); LMUX_PANE_TOKEN still read for one release.
    func variable(_ name: String) -> String? { getenv(name).flatMap { $0.pointee != 0 ? String(cString: $0) : nil } }
    let token = variable("LMUX_PANE_NONCE") ?? variable("LMUX_PANE_TOKEN")
    let legacySettingsPath = scopedVerification.map { _ in
        let home = variable("HOME") ?? NSHomeDirectory()
        let directory = variable("CLAUDE_CONFIG_DIR") ?? home + "/.claude"
        return URL(fileURLWithPath: directory, isDirectory: true).appendingPathComponent("settings.json").path
    }
    if let line = HookClient.envelope(pane: String(cString: paneC), payload: input, sentNanos: startNanos,
                                       process: .current(), token: token, agent: agent, eventName: recognizedEvent,
                                       scopedVerification: scopedVerification, verificationLegacySettings: legacySettingsPath) {
        let path = getenv("LMUX_SOCKET").flatMap { $0.pointee != 0 ? String(cString: $0) : nil }
            ?? HookSocket.defaultPath()
        HookClient.send(line, socketPath: path)
    }
    finish()
}

func fail(_ msg: String) -> Never {
    FileHandle.standardError.write(Data("lmux-hook: \(msg)\n".utf8))
    exit(1)
}

func option(_ name: String, in args: [String]) -> String? {
    guard let i = args.firstIndex(of: name) else { return nil }
    guard i + 1 < args.count else { fail("\(name) needs a value") }
    return args[i + 1]
}

func showDiff(_ change: HookInstaller.Change) {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent("lmux-diff-\(getpid())")
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    let a = dir.appendingPathComponent("before.json"), b = dir.appendingPathComponent("after.json")
    try? Data((change.before ?? "").utf8).write(to: a)
    try? Data(change.after.utf8).write(to: b)
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/diff")
    p.arguments = ["-u", "--label", change.path, "--label", change.path + " (lmux)", a.path, b.path]
    if (try? p.run()) != nil { p.waitUntilExit() }
}

func selfPath() -> String {
    var size: UInt32 = 0
    _NSGetExecutablePath(nil, &size)
    var buf = [CChar](repeating: 0, count: Int(size))
    _NSGetExecutablePath(&buf, &size)
    return URL(fileURLWithPath: String(decoding: buf.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)).resolvingSymlinksInPath().path
}

func statusLineHookPath(in args: [String]) -> String {
    guard let path = option("--hook-path", in: args) else { return selfPath() }
    guard path.utf8.first == UInt8(ascii: "/") else { fail("--hook-path must be an absolute path for statusline commands") }
    return path
}

let args = Array(CommandLine.arguments.dropFirst())
guard let sub = args.first else { runHookMode() }
if sub == AgentKind.codex.rawValue { runHookMode(agent: .codex) }
if sub == "verify-scoped", args.count == 2, let verification = UUID(uuidString: args[1]) {
    runHookMode(scopedVerification: verification)
}

let environment = ProcessInfo.processInfo.environment
let claudeHome = URL(fileURLWithPath: environment["HOME"].flatMap { $0.isEmpty ? nil : $0 } ?? NSHomeDirectory(),
                     isDirectory: true)
let claudeConfig = environment["CLAUDE_CONFIG_DIR"].flatMap { $0.isEmpty ? nil : URL(fileURLWithPath: $0, isDirectory: true) }
    ?? claudeHome.appendingPathComponent(".claude", isDirectory: true)
if sub == AgentKind.agy.rawValue { runHookMode(agent: .agy, event: args.dropFirst().first) }

if sub == "statusline" {
    let rest = Array(args.dropFirst())
    if rest == ["--capability"] {
        print(StatusLineInstaller.capabilityToken)
        exit(0)
    }
    let downstream: String?
    if rest.isEmpty {
        downstream = nil
    } else if rest.count == 2, rest[0] == "--", !rest[1].isEmpty {
        downstream = rest[1]
    } else {
        downstream = nil
    }
    exit(StatusLineBridge.run(downstream: downstream, installSignalForwarders: true))
}

let isCodex = args.contains("--codex")
let isAgy = args.contains("--agy")
if isCodex && isAgy { fail("--codex and --agy cannot be used together") }

let selectedAgent: AgentKind = isCodex ? .codex : (isAgy ? .agy : .claude)
let target: HookInstaller.Target = switch selectedAgent {
case .claude: .claude
case .codex: CodexHookInstaller.target
case .agy: AgyHookInstaller.target
}
let settings = option("--settings", in: args) ?? {
    switch selectedAgent {
    case .claude: return claudeConfig.appendingPathComponent("settings.json").path
    case .codex: return CodexHookInstaller.defaultHooksPath()
    case .agy: return AgyHookInstaller.defaultHooksPath()
    }
}()
let dryRun = args.contains("--dry-run")

func runClaudeCommand(_ sub: String) throws -> Never {
    let shell = ShellStartupInstaller.loginShell(environment: environment)
    let legacyPristine = HookInstaller.defaultPristineDirectory(environment: environment)
    let shellPristine = ShellStartupInstaller.pristineDirectory(home: claudeHome)
    if sub == "status" {
        let status = try ShellStartupInstaller.status(home: claudeHome, loginShell: shell,
                                                      settingsPath: settings, environment: environment)
        for file in status.startupFiles {
            print("\(file.path): \(file.hasBlock ? "lmux startup block installed" : "no lmux startup block")")
        }
        print("\(settings): \(status.hasLegacyHooks ? "legacy lmux hooks present" : "no legacy lmux hooks")")
        if let issue = status.loginIssue { print(issue) }
        exit(status.isInstalled ? 0 : 3)
    }

    let changes = sub == "install"
        ? try ShellStartupInstaller.planMigration(home: claudeHome, loginShell: shell, settingsPath: settings,
                                                   pristineDirectory: legacyPristine, environment: environment)
        : try ShellStartupInstaller.planUninstall(home: claudeHome, pristineDirectory: shellPristine,
                                                   fallbackPristineDirectory: legacyPristine)
    if changes.isEmpty {
        print(sub == "install" ? "Claude Code hooks already installed" : "No lmux startup blocks to remove")
    }
    for change in changes {
        if dryRun {
            if sub == "install", change.path == settings {
                print("Legacy removal after verification in lmux:")
            }
            showDiff(change)
        } else if sub == "install", change.path == settings {
            print("Legacy Claude hooks kept in \(settings). Complete migration from lmux to verify the new pane's scoped hooks.")
        } else {
            do {
                try ShellStartupInstaller.apply(change, pristineDirectory: shellPristine,
                                                 legacyPristineDirectory: legacyPristine)
                print("\(change.path): updated")
            } catch {
                let reason = (error as? HookInstaller.InstallError)?.description ?? error.localizedDescription
                fail("\(change.path): \(reason)")
            }
        }
    }
    exit(0)
}

do {
    switch sub {
    case "install", "uninstall":
        if selectedAgent == .claude { try runClaudeCommand(sub) }
        let change = sub == "install"
            ? try HookInstaller.planInstall(settingsPath: settings, hookPath: option("--hook-path", in: args) ?? selfPath(),
                                            target: target)
            : try HookInstaller.planUninstall(settingsPath: settings, target: target)
        if !change.changed { print("\(settings): no changes (\(sub == "install" ? "already installed" : "nothing to remove"))"); exit(0) }
        if dryRun { showDiff(change); exit(0) }
        try HookInstaller.apply(change)
        print("\(settings): lmux hooks \(sub == "install" ? "installed" : "removed")")
        if selectedAgent == .codex, sub == "install" {
            print("Codex asks once to trust new hooks: choose \"Trust all and continue\" (until then they don't run)")
        }
    case "status":
        if selectedAgent == .claude { try runClaudeCommand(sub) }
        let s = try HookInstaller.status(of: try? HookInstaller.read(settings), target: target)
        print("settings: \(settings)")
        print("installed: \(s.installedEvents.isEmpty ? "-" : s.installedEvents.joined(separator: ", "))")
        print("missing:   \(s.missingEvents.isEmpty ? "-" : s.missingEvents.joined(separator: ", "))")
        for c in s.commands { print("command:   \(c)") }
        if selectedAgent == .codex {
            switch CodexHookInstaller.trust(hooksPath: settings, configPath: CodexHookInstaller.configPath()) {
            case .trusted: print("trust:     trusted in Codex")
            case .needsReview(let n): print("trust:     \(n) not trusted yet (Codex asks on its next start)")
            case .notInstalled: break
            }
        }
        exit(s.isComplete ? 0 : 3)
    case "statusline-install", "statusline-uninstall":
        let slSettings = option("--settings", in: args) ?? HookInstaller.defaultSettingsPath()
        let change = sub == "statusline-install"
            ? try StatusLineInstaller.planInstall(settingsPath: slSettings, hookPath: statusLineHookPath(in: args))
            : try StatusLineInstaller.planUninstall(settingsPath: slSettings)
        if !change.changed {
            print("\(slSettings): no changes (\(sub == "statusline-install" ? "already installed" : "nothing to remove"))")
            exit(0)
        }
        if dryRun { showDiff(change); exit(0) }
        try StatusLineInstaller.apply(change)
        print("\(slSettings): lmux statusline \(sub == "statusline-install" ? "installed" : "removed")")
    case "statusline-status":
        let slSettings = option("--settings", in: args) ?? HookInstaller.defaultSettingsPath()
        let currentHook = statusLineHookPath(in: args)
        let st = try StatusLineInstaller.status(of: try? HookInstaller.read(slSettings), currentHookPath: currentHook)
        print("settings: \(slSettings)")
        switch st {
        case .notInstalled:
            print("status:   not installed")
            exit(3)
        case .installed(let path, _):
            print("status:   installed")
            print("hook:     \(path)")
        case .stale(let path, _):
            print("status:   stale")
            print("hook:     \(path)")
            exit(4)
        }
    case "-h", "--help", "help":
        print("usage: lmux-hook [install|uninstall|status|statusline|statusline-install|statusline-uninstall|statusline-status] [--codex|--agy] [--settings <path>] [--hook-path <path>] [--dry-run]")
        print("statusline-install and statusline-status require an absolute --hook-path when supplied.")
        print("Claude Code install adds shell startup blocks and removes legacy lmux hooks from --settings (default ~/.claude/settings.json).")
    default:
        // Unknown args in hook context must still never break claude.
        runHookMode()
    }
} catch {
    if let startup = error as? ShellStartupInstaller.StartupError { fail(startup.localizedDescription) }
    fail("\(error)")
}
