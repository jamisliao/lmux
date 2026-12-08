import Foundation
import LmuxPrivateFile
import Testing
@testable import LmuxHooks

@Suite struct SessionHooksTests {
    // @feature: session-scoped-hooks.feature
    // @scenario: hook 設定檔永遠指向這次啟動的 lmux
    @Test func writesCurrentHooksToPrivateSettings() throws {
        let dir = TestTemp.dir("session-hooks")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let settings = dir.appendingPathComponent("claude-hooks.json")
        let old = try HookInstaller.install(into: nil, hookPath: "/old/lmux-hook")
        try PrivateFile.create(settings, Data(old.utf8), mode: 0o644)

        let current = "/new user's lmux/lmux-hook"
        try SessionHooks.write(to: settings, hookPath: current)

        let text = try String(contentsOf: settings, encoding: .utf8)
        let expected = try HookInstaller.install(into: nil, hookPath: current)
        #expect(HookInstaller.events.count == 16)
        #expect(try JSONValue.parse(text) == JSONValue.parse(expected))
        #expect(PrivateFile.mode(of: settings.path) == 0o600)
    }
}

@Suite struct ShellStartupInstallerTests {
    private func home() throws -> URL {
        let home = TestTemp.dir("shell-hooks")
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        return home
    }

    // @feature: session-scoped-hooks.feature
    // @scenario: 寫入每個已存在的 shell 啟動檔
    // @scenario: 已經有 lmux 啟動區塊的檔案不重複加
    @Test func installsIntoExistingFilesAndRepeatsWithoutChanges() throws {
        let home = try home()
        let zsh = home.appendingPathComponent(".zshrc")
        let bash = home.appendingPathComponent(".bash_profile")
        try Data("export FIRST=1".utf8).write(to: zsh)
        try Data("export SECOND=2\n".utf8).write(to: bash)
        let changes = try ShellStartupInstaller.planInstall(home: home, loginShell: "/bin/zsh")
        #expect(changes.map { URL(fileURLWithPath: $0.path).lastPathComponent } == [".zshrc", ".bash_profile"])
        for change in changes { try HookInstaller.apply(change, pristineDirectory: nil) }
        #expect(!FileManager.default.fileExists(atPath: home.appendingPathComponent(".bashrc").path))
        let bytes = try [zsh, bash].map { try Data(contentsOf: $0) }
        #expect(try ShellStartupInstaller.planInstall(home: home, loginShell: "/bin/zsh").isEmpty)
        #expect(try [zsh, bash].map { try Data(contentsOf: $0) } == bytes)
        #expect(changes.allSatisfy { $0.after.components(separatedBy: "# >>> lmux:").count == 2 })
    }

    // @feature: session-scoped-hooks.feature
    // @scenario: 沒有任何 shell 啟動檔時，依登入 shell 建立一個
    @Test(arguments: ["/bin/bash", "/bin/zsh", "/usr/local/bin/fish"])
    func selectsFallback(shell: String) throws {
        let home = try home()
        let changes = try ShellStartupInstaller.planInstall(home: home, loginShell: shell)
        let change = try #require(changes.first)
        #expect(changes.count == 1)
        #expect(URL(fileURLWithPath: change.path).lastPathComponent == (shell.hasSuffix("/bash") ? ".bash_profile" : ".zshrc"))
        try HookInstaller.apply(change, pristineDirectory: nil)
        #expect(try String(contentsOfFile: change.path, encoding: .utf8) == ShellStartupInstaller.block)
    }

    @Test func symlinkedStartupFilesGetOneChange() throws {
        let home = try home()
        let zsh = home.appendingPathComponent(".zshrc")
        let bash = home.appendingPathComponent(".bashrc")
        try Data("# shell\n".utf8).write(to: zsh)
        try FileManager.default.createSymbolicLink(at: bash, withDestinationURL: zsh)
        let changes = try ShellStartupInstaller.planInstall(home: home, loginShell: "/bin/zsh")
        #expect(changes.count == 1)
        try HookInstaller.apply(try #require(changes.first), pristineDirectory: nil)
        #expect(try FileManager.default.destinationOfSymbolicLink(atPath: bash.path) == zsh.path)
    }

    // @feature: session-scoped-hooks.feature
    // @scenario: 終端機 tab 以外的 claude 不執行 Claude hook
    // @scenario: hook 設定檔讀不到時，claude 照常啟動
    @Test(arguments: ["/bin/zsh", "/bin/bash"])
    func startupBlockPassesArgumentsAndChecksSettingsAtLaunch(shell: String) throws {
        let home = try home()
        let cli = home.appendingPathComponent("claude")
        let rc = home.appendingPathComponent("startup")
        let settings = home.appendingPathComponent("hooks settings.json")
        try Data("#!/bin/sh\nprintf '%s\\n' \"$@\"\n".utf8).write(to: cli)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: cli.path)
        try Data(ShellStartupInstaller.block.utf8).write(to: rc)
        try Data("{}".utf8).write(to: settings)

        func run(_ value: String?, invocation: String = #"claude 'one arg' tail"#) throws -> String {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: shell)
            p.arguments = [shell.hasSuffix("/zsh") ? "-f" : "--noprofile", "-c", #"set -u; . "$LMUX_TEST_STARTUP"; "# + invocation]
            var env = ["HOME": home.path, "PATH": home.path + ":/usr/bin:/bin", "LMUX_TEST_STARTUP": rc.path]
            env["LMUX_CLAUDE_SETTINGS"] = value
            p.environment = env
            let out = Pipe()
            p.standardOutput = out
            p.standardError = out
            try p.run()
            let text = String(decoding: out.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            p.waitUntilExit()
            #expect(p.terminationStatus == 0, "\(text)")
            return text
        }

        #expect(try run(nil) == "one arg\ntail\n")
        #expect(try run("") == "one arg\ntail\n")
        #expect(try run(settings.path) == "--settings\n\(settings.path)\none arg\ntail\n")
        #expect(try run(settings.path, invocation: #"source "$LMUX_TEST_STARTUP"; claude 'one arg' tail"#) == "--settings\n\(settings.path)\none arg\ntail\n")
        let aliased = "shopt -s expand_aliases 2>/dev/null || :\nalias claude='printf alias'\n" + ShellStartupInstaller.block
        try Data(aliased.utf8).write(to: rc)
        #expect(try run(settings.path, invocation: #"eval 'claude'"#) == "alias")
        try Data(ShellStartupInstaller.block.utf8).write(to: rc)
        try FileManager.default.removeItem(at: settings)
        #expect(try run(settings.path) == "one arg\ntail\n")
    }

    // @feature: session-scoped-hooks.feature
    // @scenario: 解除安裝移除 lmux 啟動區塊
    // @scenario: 安裝後沒被改過的 shell 啟動檔，解除安裝時還原成安裝前的內容
    @Test func uninstallRestoresUntouchedFilesAndPreservesEdits() throws {
        let home = try home()
        let pristine = home.appendingPathComponent("pristine")
        let zsh = home.appendingPathComponent(".zshrc")
        let bash = home.appendingPathComponent(".bash_profile")
        let original = Data([0xEF, 0xBB, 0xBF]) + Data("# originally no newline".utf8)
        try original.write(to: zsh)
        try Data("# bash\n".utf8).write(to: bash)
        for change in try ShellStartupInstaller.planInstall(home: home, loginShell: "/bin/zsh") {
            try HookInstaller.apply(change, pristineDirectory: pristine)
        }
        let edited = "before\n" + (try String(contentsOf: bash, encoding: .utf8)) + "after\n"
        try Data(edited.utf8).write(to: bash)
        for change in try ShellStartupInstaller.planUninstall(home: home, pristineDirectory: pristine) {
            try HookInstaller.apply(change, pristineDirectory: pristine)
        }
        #expect(try Data(contentsOf: zsh) == original)
        #expect(try String(contentsOf: bash, encoding: .utf8) == "before\n# bash\nafter\n")
    }

    @Test func refusesToWriteWhenPreviewedSymlinkTargetsAnotherFile() throws {
        let home = try home()
        let rc = home.appendingPathComponent(".zshrc")
        let first = home.appendingPathComponent("first")
        let second = home.appendingPathComponent("second")
        let original = Data("# identical startup text\n".utf8)
        try original.write(to: first)
        try original.write(to: second)
        try FileManager.default.createSymbolicLink(at: rc, withDestinationURL: first)
        let change = try #require(ShellStartupInstaller.planInstall(home: home, loginShell: "/bin/zsh").first)
        try FileManager.default.removeItem(at: rc)
        try FileManager.default.createSymbolicLink(at: rc, withDestinationURL: second)
        #expect(throws: HookInstaller.InstallError.changedSincePlanned(rc.path)) {
            try ShellStartupInstaller.apply(change, pristineDirectory: nil)
        }
        #expect(try Data(contentsOf: first) == original)
        #expect(try Data(contentsOf: second) == original)
    }

    @Test(arguments: [false, true])
    func restoresSymlinkedStartupAndClearsItsRecord(useLegacyRecord: Bool) throws {
        let home = try home()
        let rc = home.appendingPathComponent(".zshrc")
        let target = home.appendingPathComponent("actual-zshrc")
        let shared = ShellStartupInstaller.pristineDirectory(home: home)
        let legacy = home.appendingPathComponent("legacy")
        let original = "# original without a newline"
        try Data(original.utf8).write(to: target)
        try FileManager.default.createSymbolicLink(at: rc, withDestinationURL: target)
        let install = try #require(ShellStartupInstaller.planInstall(home: home, loginShell: "/bin/zsh").first)
        if useLegacyRecord {
            try Data(install.after.utf8).write(to: target)
            try HookInstaller.Pristine.save(legacy, rc.path, original: original,
                                            installed: HookInstaller.Pristine.digest(install.after))
        } else {
            try ShellStartupInstaller.apply(install, pristineDirectory: shared)
        }
        let uninstall = try #require(ShellStartupInstaller.planUninstall(home: home, pristineDirectory: shared,
                                                                        fallbackPristineDirectory: legacy).first)
        try ShellStartupInstaller.apply(uninstall, pristineDirectory: shared, legacyPristineDirectory: legacy)
        #expect(try String(contentsOf: target, encoding: .utf8) == original)
        #expect(try FileManager.default.destinationOfSymbolicLink(atPath: rc.path) == target.path)
        #expect(HookInstaller.Pristine.load(shared, target.resolvingSymlinksInPath().path) == nil)
        #expect(HookInstaller.Pristine.load(legacy, rc.path) == nil)
    }

    @Test(arguments: ["", "\n", "\r\n", "\r"])
    func uninstallRemovesOnlyTheInstallerSeparator(lineEnding: String) throws {
        let home = try home()
        let rc = home.appendingPathComponent(".zshrc")
        let pristine = ShellStartupInstaller.pristineDirectory(home: home)
        let original = "# original" + lineEnding
        try Data(original.utf8).write(to: rc)
        let install = try #require(ShellStartupInstaller.planInstall(home: home, loginShell: "/bin/zsh").first)
        try ShellStartupInstaller.apply(install, pristineDirectory: pristine)
        try Data(("# user before\n" + install.after + "# user after\n").utf8).write(to: rc)
        let uninstall = try #require(ShellStartupInstaller.planUninstall(home: home, pristineDirectory: pristine).first)
        try ShellStartupInstaller.apply(uninstall, pristineDirectory: pristine)
        let survivingSeparator = lineEnding.utf8.last == 10 ? "" : "\n"
        #expect(try Data(contentsOf: rc) == Data(("# user before\n" + original + survivingSeparator + "# user after\n").utf8))
    }

    private static let customFunctionCases: [(String, String, String)] = [
        ("/bin/zsh", ".zshrc", "function claude { printf user; }\n"),
        ("/bin/zsh", ".zshrc", "function another_name claude { printf user; }\n"),
        ("/bin/bash", ".bash_profile", "claude () { printf user; }\n"),
        ("/bin/zsh", ".zshrc", "function \\\n  claude { printf user; }\n"),
        ("/bin/bash", ".bash_profile", "function \\\n  claude { printf user; }\n"),
        ("/bin/zsh", ".zshrc", "clau\\\nde() { printf user; }\n"),
        ("/bin/bash", ".bash_profile", "clau\\\nde() { printf user; }\n"),
        ("/bin/zsh", ".zshrc", "label=ready\\\n#suffix; function \\\n  claude { printf user; }\n"),
        ("/bin/bash", ".bash_profile", "label=ready\\\n#suffix; function \\\n  claude { printf user; }\n"),
    ]

    @Test(arguments: ShellStartupInstallerTests.customFunctionCases)
    func migrationPreservesTheLegacyHookWhenUserClaudeFunctionWins(shell: String, file: String, definition: String) throws {
        let home = try home()
        let rc = home.appendingPathComponent(file)
        let settings = home.appendingPathComponent("legacy.json")
        let legacy = Data(try HookInstaller.install(into: "{}", hookPath: "/old/lmux-hook").utf8)
        try legacy.write(to: settings)
        try Data(definition.utf8).write(to: rc)
        let shellProcess = Process()
        shellProcess.executableURL = URL(fileURLWithPath: shell)
        shellProcess.environment = ["HOME": home.path, "PATH": "/usr/bin:/bin", "LMUX_TEST_RC": rc.path]
        shellProcess.arguments = ["-c", #". "$LMUX_TEST_RC"; claude"#]
        let output = Pipe()
        shellProcess.standardOutput = output
        try shellProcess.run()
        let bytes = output.fileHandleForReading.readDataToEndOfFile()
        shellProcess.waitUntilExit()
        #expect(shellProcess.terminationStatus == 0 && bytes == Data("user".utf8))
        #expect(throws: ShellStartupInstaller.StartupError.self) {
            _ = try ShellStartupInstaller.planMigration(home: home, loginShell: shell,
                                                        settingsPath: settings.path, pristineDirectory: nil)
        }
        #expect(try ShellStartupInstaller.status(home: home, loginShell: shell, settingsPath: settings.path).loginIssue != nil)
        #expect(try Data(contentsOf: settings) == legacy)
        #expect(try Data(contentsOf: rc) == Data(definition.utf8))
    }

    @Test(arguments: [("/bin/zsh", ".zshrc", ".claude-functions", true),
                      ("/bin/bash", ".bash_profile", ".bashrc", true),
                      ("/bin/bash", ".bash_profile", ".bashrc", false)])
    func migrationInspectsSourcesThatCanLoadAClaudeFunction(shell: String, startup: String, source: String, isSourced: Bool) throws {
        let home = try home()
        let rc = home.appendingPathComponent(startup)
        let file = home.appendingPathComponent(source)
        let settings = home.appendingPathComponent("legacy.json")
        let legacy = Data(try HookInstaller.install(into: "{}", hookPath: "/old/lmux-hook").utf8)
        try legacy.write(to: settings)
        try Data("claude() { printf user; }\n".utf8).write(to: file)
        let startupText = isSourced ? "source \"$HOME/\(source)\"\n" : "# unrelated login startup\n"
        try Data(startupText.utf8).write(to: rc)
        let status = try ShellStartupInstaller.status(home: home, loginShell: shell, settingsPath: settings.path)
        if isSourced {
            #expect(status.loginIssue?.contains(file.path) == true)
            #expect(throws: ShellStartupInstaller.StartupError.self) {
                _ = try ShellStartupInstaller.planMigration(home: home, loginShell: shell,
                                                            settingsPath: settings.path, pristineDirectory: nil)
            }
        } else {
            #expect(status.loginIssue == nil)
            let changes = try ShellStartupInstaller.planMigration(home: home, loginShell: shell,
                                                                  settingsPath: settings.path, pristineDirectory: nil)
            #expect(changes.last?.path == settings.path)
        }
    }

    private static let sourcedClaudeCases: [(String, String, String)] = [
        ("/bin/zsh", ".zshrc", #"if source "$HOME/.claude-functions"; then :; fi"#),
        ("/bin/zsh", ".zshrc", #"source -- "$HOME/.claude-functions""#),
        ("/bin/bash", ".bash_profile", #"source -- "$HOME/.claude-functions""#),
        ("/bin/zsh", ".zshrc", #"builtin source "$HOME/.claude-functions""#),
        ("/bin/bash", ".bash_profile", #"builtin source "$HOME/.claude-functions""#),
        ("/bin/zsh", ".zshrc", #"builtin . "$HOME/.claude-functions""#),
        ("/bin/bash", ".bash_profile", #"builtin . "$HOME/.claude-functions""#),
        ("/bin/zsh", ".zshrc", "source \\\n  \"$HOME/.claude-functions\""),
        ("/bin/bash", ".bash_profile", "source \\\n  \"$HOME/.claude-functions\""),
        ("/bin/zsh", ".zshrc", "source \"$HOME/.claude-\\\nfunctions\""),
        ("/bin/bash", ".bash_profile", "source \"$HOME/.claude-\\\nfunctions\""),
        ("/bin/zsh", ".zshrc", "(( result = 1 << 3 ))\n" + #"source "$HOME/.claude-functions""#),
        ("/bin/zsh", ".zshrc", "(( result = (1 << 3) + 2 ))\n" + #"source "$HOME/.claude-functions""#
            + "\ncat >/dev/null <<'EXAMPLE'\n3\nEXAMPLE"),
        ("/bin/zsh", ".zshrc", "cat >/dev/null <<'E\\OF'\ntext\nE\\OF\n" + #"source "$HOME/.claude-functions""#),
        ("/bin/zsh", ".zshrc", nestedQuotesBeforeSource),
        ("/bin/bash", ".bash_profile", nestedQuotesBeforeSource),
        ("/bin/zsh", ".zshrc", commentedSubstitutionBeforeSource),
        ("/bin/bash", ".bash_profile", commentedSubstitutionBeforeSource),
        ("/bin/zsh", ".zshrc", continuedHeredocBeforeSource),
        ("/bin/bash", ".bash_profile", continuedHeredocBeforeSource),
        ("/bin/zsh", ".zshrc", "cat >/dev/null <<-EOF\n\\\n\tEOF\n\"\nEOF\n"
            + #"source "$HOME/.claude-functions""# + "\n# \""),
        ("/bin/bash", ".bash_profile", "cat >/dev/null <<-EOF\n\\\n\tEOF\n"
            + #"source "$HOME/.claude-functions""#),
        ("/bin/zsh", ".zshrc", nestedHeredocBeforeSource),
        ("/bin/zsh", ".zshrc", ansiQuoteBeforeSource),
        ("/bin/bash", ".bash_profile", ansiQuoteBeforeSource),
        ("/bin/zsh", ".zshrc", ansiHeredocBeforeSource),
        ("/bin/bash", ".bash_profile", ansiHeredocBeforeSource),
    ]

    @Test(arguments: ShellStartupInstallerTests.sourcedClaudeCases)
    func migrationStopsWhenShellSourcesCustomClaude(shell: String, startup: String, code: String) throws {
        let home = try home()
        let rc = home.appendingPathComponent(startup)
        let settings = home.appendingPathComponent("legacy.json")
        let legacy = Data(try HookInstaller.install(into: "{}", hookPath: "/old/lmux-hook").utf8)
        try legacy.write(to: settings)
        try Data((code + "\n").utf8).write(to: rc)
        try Data("claude() { printf custom; }\n".utf8).write(to: home.appendingPathComponent(".claude-functions"))

        #expect(try startupOutput(shell: shell, rc: rc, command: "claude") == "custom")
        #expect(throws: ShellStartupInstaller.StartupError.self) {
            _ = try ShellStartupInstaller.planMigration(home: home, loginShell: shell,
                                                        settingsPath: settings.path, pristineDirectory: nil)
        }
        let status = try ShellStartupInstaller.status(home: home, loginShell: shell, settingsPath: settings.path)
        #expect(status.loginIssue?.contains(".claude-functions") == true)
        #expect(try Data(contentsOf: settings) == legacy)
    }

    @Test(arguments: [("/bin/zsh", ".zshrc"), ("/bin/bash", ".bash_profile")])
    func continuationDoesNotStartAnotherCommand(shell: String, startup: String) throws {
        let home = try home()
        let rc = home.appendingPathComponent(startup)
        let settings = home.appendingPathComponent("legacy.json")
        let legacy = Data(try HookInstaller.install(into: "{}", hookPath: "/old/lmux-hook").utf8)
        try legacy.write(to: settings)
        try Data("claude() { printf custom; }\n".utf8).write(to: home.appendingPathComponent(".claude-functions"))
        let code = ": \\\nsource \"$HOME/.claude-functions\"\n"
        try Data(code.utf8).write(to: rc)

        #expect(try startupOutput(shell: shell, rc: rc, command: "typeset -f claude > /dev/null || printf absent") == "absent")
        let changes = try ShellStartupInstaller.planMigration(home: home, loginShell: shell,
                                                             settingsPath: settings.path, pristineDirectory: nil)
        #expect(changes.last?.path == settings.path)
        #expect(try Data(contentsOf: settings) == legacy)
    }

    private static let nestedQuotesBeforeSource = #"""
    label="$(printf %s "it's ready")"
    source "$HOME/.claude-functions"
    : 'end'
    """#

    private static let continuedHeredocBeforeSource = #"""
    cat >/dev/null <<EOF
    joined\
    EOF
    "
    EOF
    source "$HOME/.claude-functions"
    """#

    private static let commentedSubstitutionBeforeSource = #"""
    label=$(
      # It isn't necessary to acquire a label from the environment.
      printf %s ready
    )
    source "$HOME/.claude-functions"
    # This comment's closing parenthesis is only text. )
    """#

    private static let nestedHeredocBeforeSource = #"""
    label=$(
      cat <<'EOF'
    it's ready
    EOF
    )
    source "$HOME/.claude-functions"
    # ')
    """#

    private static let ansiQuoteBeforeSource = #"""
    label=$'it\'s valid'
    source "$HOME/.claude-functions"
    # all's well
    """#

    private static let ansiHeredocBeforeSource = #"""
    EOF=:
    cat <<$'EOF' >/dev/null
    text
    EOF
    source "$HOME/.claude-functions"
    $EOF
    """#

    private static let firstInstallStartupCases: [(String, String)] = [
        (#"label=$'it\'s valid'"#, "it's valid"),
        (#"label=$(printf %s ${missing:-a<<b})"#, "a<<b"),
        (#"label=$(printf %s "${missing:-${other:-a<<b}}")"#, "a<<b"),
        ("label=$(\n  cat <<$'EOF'\ntext\nEOF\n)", "text"),
        ("label=$(\n" + #"  cat <<E$'\x4f'F"# + "\ntext\nEOF\n)", "text"),
    ]

    // @feature: session-scoped-hooks.feature
    // @scenario: lmux-hook 指令列安裝採用同一套行為
    @Test(arguments: [("/bin/zsh", ".zshrc"), ("/bin/bash", ".bash_profile")],
          ShellStartupInstallerTests.firstInstallStartupCases)
    func firstInstallPreservesShellExpansions(shell: (String, String), fixture: (String, String)) throws {
        let (shellPath, startup) = shell
        let (code, expected) = fixture
        try checkFirstInstall(shell: shellPath, startup: startup, code: code, expected: expected)
    }

    // @feature: session-scoped-hooks.feature
    // @scenario: lmux-hook 指令列安裝採用同一套行為
    @Test(arguments: [
        #"label="${missing:-it's ready}""#,
        #"label="${missing:-${alsoMissing:-it's ready}}""#,
        #"label="${missing:-$(printf %s "it's ready")}""#,
    ])
    func firstInstallPreservesQuotedZshParameters(code: String) throws {
        try checkFirstInstall(shell: "/bin/zsh", startup: ".zshrc", code: code, expected: "it's ready")
    }

    private func checkFirstInstall(shell: String, startup: String, code: String, expected: String) throws {
        let home = try home()
        let rc = home.appendingPathComponent(startup)
        let settings = home.appendingPathComponent("settings.json")
        let original = code + "\n"
        try Data(original.utf8).write(to: rc)
        #expect(try startupOutput(shell: shell, rc: rc, command: #"printf '%s' "$label""#) == expected)
        let changes = try ShellStartupInstaller.planMigration(home: home, loginShell: shell,
                                                              settingsPath: settings.path, pristineDirectory: nil)
        #expect(changes.map(\.path) == [rc.path])
        for change in changes { try ShellStartupInstaller.apply(change, pristineDirectory: nil) }
        #expect(try String(contentsOf: rc, encoding: .utf8).hasPrefix(original))
        #expect(try startupOutput(shell: shell, rc: rc, command: #"printf '%s' "$label""#) == expected)
    }

    private func startupOutput(shell: String, rc: URL, command: String) throws -> String {
        let process = Process()
        let output = Pipe()
        let home = rc.deletingLastPathComponent().path
        process.executableURL = URL(fileURLWithPath: shell)
        process.arguments = ["-c", #". "$LMUX_TEST_RC" && "# + command]
        process.environment = ["HOME": home, "ZDOTDIR": home, "LMUX_TEST_RC": rc.path, "PATH": "/usr/bin:/bin"]
        process.standardOutput = output
        try process.run()
        let invocation = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        #expect(process.terminationStatus == 0)
        return String(decoding: invocation, as: UTF8.self)
    }

    @Test(arguments: [
        ("<<'EXAMPLE'", "", "EXAMPLE"),
        ("<<-\"EXAMPLE\"", "\t", "EXAMPLE"),
        ("<<EXAMPLE", "", "EXAMPLE"),
        ("<<''", "", ""),
        ("<<E\"OF\"", "", "EOF"),
    ])
    func migrationIgnoresShellExamplesInHeredoc(redirection: String, indent: String, delimiter: String) throws {
        let home = try home()
        let rc = home.appendingPathComponent(".zshrc")
        let settings = home.appendingPathComponent("legacy.json")
        let legacy = try HookInstaller.install(into: "{}", hookPath: "/old/lmux-hook")
        try Data(legacy.utf8).write(to: settings)
        try Data("cat >/dev/null \(redirection)\n\(indent)claude() { printf sample; }\n\(indent)\(delimiter)\n".utf8).write(to: rc)
        let changes = try ShellStartupInstaller.planMigration(home: home, loginShell: "/bin/zsh",
                                                              settingsPath: settings.path, pristineDirectory: nil)
        #expect(changes.map(\.path) == [rc.path, settings.path])
    }

    @Test func refusesLegacyRemovalWhenItsSettingsLinkChangesAfterPreview() throws {
        let home = try home()
        let settings = home.appendingPathComponent("settings.json")
        let first = home.appendingPathComponent("first.json")
        let second = home.appendingPathComponent("second.json")
        let legacy = Data(try HookInstaller.install(into: "{}", hookPath: "/old/lmux-hook").utf8)
        try legacy.write(to: first)
        try legacy.write(to: second)
        let fm = FileManager.default
        try fm.createSymbolicLink(at: settings, withDestinationURL: first)
        let changes = try ShellStartupInstaller.planMigration(home: home, loginShell: "/bin/zsh",
                                                              settingsPath: settings.path, pristineDirectory: nil)
        let removal = try #require(changes.last)
        for change in changes.dropLast() { try ShellStartupInstaller.apply(change, pristineDirectory: nil) }
        try fm.removeItem(at: settings)
        try fm.createSymbolicLink(at: settings, withDestinationURL: second)
        let startup = ShellStartupInstaller.loginStartupPath(home: home, loginShell: "/bin/zsh")
        #expect(throws: HookInstaller.InstallError.changedSincePlanned(settings.path)) {
            try ShellStartupInstaller.apply(removal, pristineDirectory: nil, requiredStartupPath: startup)
        }
        #expect(try Data(contentsOf: first) == legacy)
        #expect(try Data(contentsOf: second) == legacy)
    }

    @Test func uninstallRemovesOnlyUneditedCreatedFiles() throws {
        let home = try home()
        let pristine = home.appendingPathComponent("pristine")
        let plan = try ShellStartupInstaller.planInstall(home: home, loginShell: "/bin/zsh")
        let rc = try #require(plan.first?.path)
        try HookInstaller.apply(try #require(plan.first), pristineDirectory: pristine)
        let uninstall = try ShellStartupInstaller.planUninstall(home: home, pristineDirectory: pristine)
        #expect(uninstall.first?.removesFile == true)
        try HookInstaller.apply(try #require(uninstall.first), pristineDirectory: pristine)
        #expect(!FileManager.default.fileExists(atPath: rc))

        try HookInstaller.apply(try #require(plan.first), pristineDirectory: pristine)
        let edited = ShellStartupInstaller.block + "other\n"
        try Data(edited.utf8).write(to: URL(fileURLWithPath: rc))
        let afterEdit = try ShellStartupInstaller.planUninstall(home: home, pristineDirectory: pristine)
        try HookInstaller.apply(try #require(afterEdit.first), pristineDirectory: pristine)
        #expect(try String(contentsOfFile: rc, encoding: .utf8) == "other\n")
    }

    @Test func incompleteBlockReportsPathAndDoesNotRewrite() throws {
        let home = try home()
        let zsh = home.appendingPathComponent(".zshrc")
        let bytes = Data("# >>> lmux: Claude Code hooks in lmux tabs >>>\nuser code\n".utf8)
        try bytes.write(to: zsh)
        #expect(throws: ShellStartupInstaller.StartupError.self) {
            _ = try ShellStartupInstaller.planUninstall(home: home, pristineDirectory: nil)
        }
        #expect(try Data(contentsOf: zsh) == bytes)
    }

    @Test func migrationPreservesAnInstalledStatusLineBridge() throws {
        let home = try home()
        let settings = home.appendingPathComponent("settings.json")
        let pristine = home.appendingPathComponent("pristine")
        let original = #"{"statusLine":{"type":"command","command":"echo claude-hud"},"hooks":{"Stop":[{"hooks":[{"type":"command","command":"personal"}]}]}}"#
        try Data(original.utf8).write(to: settings)
        try HookInstaller.apply(try HookInstaller.planInstall(settingsPath: settings.path, hookPath: "/old/lmux-hook"),
                                pristineDirectory: pristine)
        let hookPath = "/Applications/lmux-beta.app/Contents/Resources/bin/lmux-hook"
        try StatusLineInstaller.apply(try StatusLineInstaller.planInstall(settingsPath: settings.path, hookPath: hookPath))
        let plan = try ShellStartupInstaller.planMigration(home: home, loginShell: "/bin/zsh", settingsPath: settings.path,
                                                           pristineDirectory: pristine)
        let migrated = try #require(plan.first { $0.path == settings.path }).after
        let expected = try StatusLineInstaller.install(into: original, hookPath: hookPath)
        #expect(try JSONValue.parse(migrated) == JSONValue.parse(expected))
        #expect(try StatusLineInstaller.status(of: migrated, currentHookPath: hookPath)
                == .installed(hookPath: hookPath, downstream: "echo claude-hud"))
    }

    // @feature: session-scoped-hooks.feature
    // @scenario: Codex 的 hook 不受影響
    @Test func migrationPreservesPersonalAndCodexHooks() throws {
        let home = try home()
        let rc = home.appendingPathComponent(".zshrc")
        let settings = home.appendingPathComponent("settings.json")
        let codexHooks = home.appendingPathComponent("hooks.json")
        let codexTrust = home.appendingPathComponent("config.toml")
        let pristine = home.appendingPathComponent("pristine")
        let original = """
        {"model":"opus","hooks":{"Stop":[{"hooks":[{"type":"command","command":"personal"}]}],"SessionEnd":[]}}
        """
        try Data(original.utf8).write(to: settings)
        try Data("codex hooks".utf8).write(to: codexHooks)
        try Data("codex trust".utf8).write(to: codexTrust)
        try HookInstaller.apply(try HookInstaller.planInstall(settingsPath: settings.path, hookPath: "/old/lmux-hook"),
                                pristineDirectory: pristine)
        let installed = try Data(contentsOf: settings)
        let plan = try ShellStartupInstaller.planMigration(home: home, loginShell: "/bin/zsh", settingsPath: settings.path,
                                                           pristineDirectory: pristine)
        #expect(plan.map(\.path) == [rc.path, settings.path])
        #expect(!FileManager.default.fileExists(atPath: rc.path))
        #expect(try Data(contentsOf: settings) == installed)
        try HookInstaller.apply(try #require(plan.first), pristineDirectory: pristine)
        let retry = try ShellStartupInstaller.planMigration(home: home, loginShell: "/bin/zsh", settingsPath: settings.path,
                                                            pristineDirectory: pristine)
        #expect(retry.map(\.path) == [settings.path])
        try HookInstaller.apply(try #require(retry.first), pristineDirectory: pristine)
        let status = try ShellStartupInstaller.status(home: home, loginShell: "/bin/zsh", settingsPath: settings.path)
        #expect(status.isInstalled && !status.hasLegacyHooks)
        #expect(try Data(contentsOf: settings) == Data(original.utf8))
        for change in try ShellStartupInstaller.planUninstall(home: home, pristineDirectory: pristine) {
            try HookInstaller.apply(change, pristineDirectory: pristine)
        }
        #expect(try Data(contentsOf: codexHooks) == Data("codex hooks".utf8))
        #expect(try Data(contentsOf: codexTrust) == Data("codex trust".utf8))
    }

    @Test func malformedLegacySettingsCannotBeMigrated() throws {
        let home = try home()
        let settings = home.appendingPathComponent("settings.json")
        try Data("{\"hooks\":7}".utf8).write(to: settings)
        #expect(throws: HookInstaller.InstallError.self) {
            _ = try ShellStartupInstaller.planMigration(home: home, loginShell: "/bin/zsh",
                                                        settingsPath: settings.path, pristineDirectory: nil)
        }
        #expect(!FileManager.default.fileExists(atPath: home.appendingPathComponent(".zshrc").path))
    }

    @Test func cannotWriteStartupFileWithoutItsRestorationRecord() throws {
        let home = try home()
        let rc = home.appendingPathComponent(".zshrc")
        let recordDir = home.appendingPathComponent("pristine")
        let original = Data("# existing zshrc\n".utf8)
        try original.write(to: rc)
        try Data().write(to: recordDir)
        let change = try #require(ShellStartupInstaller.planInstall(home: home, loginShell: "/bin/zsh").first)
        #expect(throws: (any Error).self) {
            try ShellStartupInstaller.apply(change, pristineDirectory: recordDir)
        }
        #expect(try Data(contentsOf: rc) == original)
    }

    @Test func legacyRemovalRequiresTheStartupBlockAtConfirmation() throws {
        let home = try home()
        let rc = home.appendingPathComponent(".zshrc")
        let settings = home.appendingPathComponent("settings.json")
        let legacy = try HookInstaller.install(into: "{}", hookPath: "/old/lmux-hook")
        try Data(legacy.utf8).write(to: settings)
        try Data(ShellStartupInstaller.block.utf8).write(to: rc)
        let plan = try ShellStartupInstaller.planMigration(home: home, loginShell: "/bin/zsh",
                                                           settingsPath: settings.path, pristineDirectory: nil)
        #expect(plan.map(\.path) == [settings.path])
        try Data("# edited while the preview was open\n".utf8).write(to: rc)
        let removal = try #require(plan.first)
        #expect(throws: ShellStartupInstaller.StartupError.self) {
            try ShellStartupInstaller.apply(removal, pristineDirectory: nil, requiredStartupPath: rc.path)
        }
        #expect(try Data(contentsOf: settings) == Data(legacy.utf8))
    }

    @Test func migrationRejectsChangesInSourcedStartupFilesAfterPreparation() throws {
        let home = try home()
        let rc = home.appendingPathComponent(".zshrc")
        let helper = home.appendingPathComponent("helper.zsh")
        let settings = home.appendingPathComponent("settings.json")
        let legacy = try HookInstaller.install(into: "{}", hookPath: "/old/lmux-hook")
        try Data(legacy.utf8).write(to: settings)
        try Data(("# setup\nsource \"$HOME/helper.zsh\"\n" + ShellStartupInstaller.block).utf8).write(to: rc)
        try Data("# original helper\n".utf8).write(to: helper)
        let plan = try ShellStartupInstaller.planMigration(home: home, loginShell: "/bin/zsh",
                                                           settingsPath: settings.path, pristineDirectory: nil)
        let removal = try #require(plan.first)
        let snapshot = try ShellStartupInstaller.startupSnapshot(for: rc)
        try Data("# edited helper\n".utf8).write(to: helper)
        #expect(throws: HookInstaller.InstallError.changedSincePlanned(rc.path)) {
            try ShellStartupInstaller.apply(removal, pristineDirectory: nil, requiredStartupPath: rc.path,
                                            verifiedStartup: snapshot)
        }
        #expect(try Data(contentsOf: settings) == Data(legacy.utf8))
    }

    @Test func migrationStripsLegacyHooksEvenFromThePristineCopy() throws {
        let home = try home()
        let settings = home.appendingPathComponent("settings.json")
        let old = try HookInstaller.install(into: #"{"model":"opus"}"#, hookPath: "/older/lmux-hook")
        try Data(old.utf8).write(to: settings)
        let pristine = home.appendingPathComponent("pristine")
        try HookInstaller.apply(try HookInstaller.planInstall(settingsPath: settings.path, hookPath: "/old/lmux-hook"),
                                pristineDirectory: pristine)
        let plan = try ShellStartupInstaller.planMigration(home: home, loginShell: "/bin/zsh",
                                                           settingsPath: settings.path, pristineDirectory: pristine)
        let removal = try #require(plan.last)
        #expect(removal.path == settings.path)
        #expect(try HookInstaller.status(of: removal.after).installedEvents.isEmpty)
        #expect(removal.after.contains("opus"))
    }

    @Test func refusesToReplaceDanglingStartupSymlink() throws {
        let home = try home()
        let rc = home.appendingPathComponent(".zshrc")
        let destination = home.appendingPathComponent("missing-rc")
        try FileManager.default.createSymbolicLink(at: rc, withDestinationURL: destination)
        #expect(throws: ShellStartupInstaller.StartupError.self) {
            _ = try ShellStartupInstaller.planInstall(home: home, loginShell: "/bin/zsh")
        }
        #expect(try FileManager.default.destinationOfSymbolicLink(atPath: rc.path) == destination.path)
    }

    @Test(arguments: [(".bashrc", "/bin/bash"), (".bash_profile", "/bin/zsh"), (".profile", "/bin/bash")])
    func protectsLegacyHooksWhenLoginWouldNotLoadTheBlock(file: String, shell: String) throws {
        let home = try home()
        try Data("existing startup\n".utf8).write(to: home.appendingPathComponent(file))
        let settings = home.appendingPathComponent("settings.json")
        let legacy = try HookInstaller.install(into: nil, hookPath: "/old/lmux-hook")
        try Data(legacy.utf8).write(to: settings)
        #expect(throws: ShellStartupInstaller.StartupError.self) {
            _ = try ShellStartupInstaller.planMigration(home: home, loginShell: shell,
                                                        settingsPath: settings.path, pristineDirectory: nil)
        }
        #expect(try Data(contentsOf: settings) == Data(legacy.utf8))
    }

    @Test func zdotdirCheckUsesExplicitEnvironment() throws {
        let home = try home()
        let custom = home.appendingPathComponent("xdg-zsh", isDirectory: true)
        try FileManager.default.createDirectory(at: custom, withIntermediateDirectories: true)
        let settings = home.appendingPathComponent("settings.json")
        let legacy = try HookInstaller.install(into: nil, hookPath: "/old/lmux-hook")
        try Data(legacy.utf8).write(to: settings)

        let blocked = try ShellStartupInstaller.status(home: home, loginShell: "/bin/zsh", settingsPath: settings.path,
                                                       environment: ["ZDOTDIR": custom.path])
        #expect(blocked.loginIssue?.contains(custom.path) == true)
        #expect(throws: ShellStartupInstaller.StartupError.self) {
            _ = try ShellStartupInstaller.planMigration(home: home, loginShell: "/bin/zsh", settingsPath: settings.path,
                                                        pristineDirectory: nil, environment: ["ZDOTDIR": custom.path])
        }

        let clean = try ShellStartupInstaller.status(home: home, loginShell: "/bin/zsh", settingsPath: settings.path,
                                                     environment: [:])
        #expect(clean.loginIssue == nil)
        let changes = try ShellStartupInstaller.planMigration(home: home, loginShell: "/bin/zsh", settingsPath: settings.path,
                                                              pristineDirectory: nil, environment: [:])
        #expect(changes.count == 2)
    }

    @Test func modifiedStartupBlockGuidesRemovalInsteadOfReopenLoop() throws {
        let home = try home()
        let rc = home.appendingPathComponent(".zshrc")
        let edited = ShellStartupInstaller.block.replacingOccurrences(of: "command claude", with: "command custom-claude")
        try Data(edited.utf8).write(to: rc)
        let settings = home.appendingPathComponent("settings.json")
        let legacy = try HookInstaller.install(into: nil, hookPath: "/old/lmux-hook")
        try Data(legacy.utf8).write(to: settings)

        do {
            _ = try ShellStartupInstaller.planMigration(home: home, loginShell: "/bin/zsh",
                                                        settingsPath: settings.path, pristineDirectory: nil,
                                                        environment: [:])
            Issue.record("Expected modifiedStartupBlock error")
        } catch let error as ShellStartupInstaller.StartupError {
            guard case .modifiedStartupBlock(let path) = error else {
                Issue.record("Unexpected error: \(error)")
                return
            }
            #expect(path == rc.path)
            #expect(error.localizedDescription.contains("Uninstall or remove"))
        }
        #expect(try Data(contentsOf: settings) == Data(legacy.utf8))
    }
}

@Suite struct SessionHooksCLITests {
    // @feature: session-scoped-hooks.feature
    // @scenario: lmux-hook 指令列安裝採用同一套行為
    @Test func preparesTheExplicitLegacySettingsUntilAPaneVerifiesTheReplacement() throws {
        let bin = try hookBinary()
        let home = TestTemp.dir("session-cli")
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        let rc = home.appendingPathComponent(".zshrc")
        let original = Data("# existing rc".utf8)
        try original.write(to: rc)
        let settings = home.appendingPathComponent("alternate.json")
        let otherSettings = home.appendingPathComponent(".claude/settings.json")
        try FileManager.default.createDirectory(at: otherSettings.deletingLastPathComponent(), withIntermediateDirectories: true)
        let personal = #"{"hooks":{"Stop":[{"hooks":[{"type":"command","command":"personal"}]}]}}"#
        let legacy = Data(try HookInstaller.install(into: personal, hookPath: "/old/lmux-hook").utf8)
        try legacy.write(to: settings)
        try legacy.write(to: otherSettings)

        func run(_ args: String..., explicitSettings: Bool = true, state: String = "state-a") throws -> (Int32, String) {
            let p = Process()
            p.executableURL = bin
            p.arguments = explicitSettings ? args + ["--settings", settings.path] : args
            p.environment = ["HOME": home.path, "SHELL": "/bin/zsh", "LMUX_STATE_DIR": home.appendingPathComponent(state).path,
                             "PATH": "/usr/bin:/bin"]
            let out = Pipe()
            p.standardOutput = out
            p.standardError = out
            try p.run()
            let bytes = out.fileHandleForReading.readDataToEndOfFile()
            p.waitUntilExit()
            return (p.terminationStatus, String(decoding: bytes, as: UTF8.self))
        }

        #expect(try run("status").0 == 3)
        let defaultStatus = try run("status", explicitSettings: false)
        #expect(defaultStatus.0 == 3 && defaultStatus.1.contains(otherSettings.path))
        let preview = try run("install", "--dry-run")
        #expect(preview.0 == 0)
        #expect(preview.1.contains(rc.path) && preview.1.contains(settings.path))
        #expect(try Data(contentsOf: rc) == original)
        #expect(try Data(contentsOf: settings) == legacy)
        #expect(try run("install").0 == 0)
        let installed = try Data(contentsOf: rc)
        #expect(installed != original)
        #expect(try run("install").0 == 0)
        #expect(try Data(contentsOf: rc) == installed)
        let status = try run("status")
        #expect(status.0 == 3)
        #expect([".zshrc", ".bashrc", ".bash_profile", settings.path].allSatisfy { status.1.contains($0) })
        let migrated = try HookInstaller.read(settings.path)
        #expect(migrated?.contains("personal") == true)
        #expect(try Data(contentsOf: settings) == legacy)
        #expect(try Data(contentsOf: otherSettings) == legacy)
        #expect(try run("uninstall", "--dry-run").0 == 0)
        #expect(try Data(contentsOf: rc) == installed)
        #expect(try run("uninstall", state: "state-b").0 == 0)
        #expect(try Data(contentsOf: rc) == original)
        #expect(try HookInstaller.read(settings.path) == migrated)
        try FileManager.default.removeItem(at: rc)
        #expect(try run("install").0 == 0)
        #expect(try run("uninstall", state: "state-b").0 == 0)
        #expect(!FileManager.default.fileExists(atPath: rc.path))
    }
}
