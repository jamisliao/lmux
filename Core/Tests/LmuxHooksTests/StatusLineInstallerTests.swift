// @feature: statusline-bridge.feature
// @scenario: 以獨立選項安裝 StatusLine 中繼並同時維持下游狀態列顯示
// @scenario: 僅安裝一般 Hooks 時不更動既有 statusLine 設定
// @scenario: 在非 lmux 環境或 lmux 執行檔遺失時透明回退執行原命令
// @scenario: lmux 應用程式路徑更新時保留原始下游命令與屬性
// @scenario: 反安裝時完整還原原本的 statusLine 設定
// @scenario: 未設定任何下游狀態列時獨立運作

import Foundation
import XCTest
@testable import LmuxHooks

final class StatusLineInstallerTests: XCTestCase {
    func testInstallAndUninstallWithoutDownstream() throws {
        let before = "{\n  \"theme\": \"dark\"\n}\n"
        let installed = try StatusLineInstaller.install(into: before, hookPath: "/Applications/lmux.app/Contents/Resources/bin/lmux-hook")
        XCTAssertTrue(installed.contains(#""statusLine""#))
        XCTAssertTrue(installed.contains("exit 0 # lmux-statusline"))
        XCTAssertTrue(installed.contains(#""theme": "dark""#))

        let status = try StatusLineInstaller.status(of: installed, currentHookPath: "/Applications/lmux.app/Contents/Resources/bin/lmux-hook")
        XCTAssertEqual(status, .installed(hookPath: "/Applications/lmux.app/Contents/Resources/bin/lmux-hook", downstream: nil))

        let uninstalled = try StatusLineInstaller.uninstall(from: installed)
        XCTAssertFalse(uninstalled.contains("statusLine"))
        XCTAssertTrue(uninstalled.contains(#""theme": "dark""#))
    }

    func testInstallPreservesSiblingAttributesBomAndHooksR17() throws {
        let bom = "\u{FEFF}"
        let before = bom + """
        {
          "model": "opus",
          "statusLine": {
            "type": "command",
            "command": "node ~/.claude/plugins/claude-hud/dist/index.js",
            "padding": 0,
            "refreshInterval": 10
          }
        }
        """
        let hookPath = "/Applications/lmux.app/Contents/Resources/bin/lmux-hook"
        // Normal HookInstaller must not touch statusLine (R17).
        let hooksOnly = try HookInstaller.install(into: before, hookPath: hookPath)
        XCTAssertTrue(hooksOnly.contains(#""command": "node ~/.claude/plugins/claude-hud/dist/index.js""#))

        let installed = try StatusLineInstaller.install(into: hooksOnly, hookPath: hookPath)
        XCTAssertTrue(installed.hasPrefix(bom))
        XCTAssertTrue(installed.contains(#""padding": 0"#))
        XCTAssertTrue(installed.contains(#""refreshInterval": 10"#))
        XCTAssertTrue(installed.contains("# lmux-statusline"))
        XCTAssertTrue(installed.contains(#""model": "opus""#))

        let st = try StatusLineInstaller.status(of: installed, currentHookPath: hookPath)
        XCTAssertEqual(st, .installed(hookPath: hookPath, downstream: "node ~/.claude/plugins/claude-hud/dist/index.js"))

        // Upgrade path keeps downstream and sibling attributes.
        let newHook = "/Users/test/Applications/lmux-beta.app/Contents/Resources/bin/lmux-hook"
        XCTAssertEqual(
            try StatusLineInstaller.status(of: installed, currentHookPath: newHook),
            .stale(installedPath: hookPath, downstream: "node ~/.claude/plugins/claude-hud/dist/index.js")
        )
        let upgraded = try StatusLineInstaller.install(into: installed, hookPath: newHook)
        XCTAssertEqual(
            try StatusLineInstaller.status(of: upgraded, currentHookPath: newHook),
            .installed(hookPath: newHook, downstream: "node ~/.claude/plugins/claude-hud/dist/index.js")
        )
        XCTAssertTrue(upgraded.contains(#""padding": 0"#))
        XCTAssertTrue(upgraded.contains(#""refreshInterval": 10"#))

        let restored = try StatusLineInstaller.uninstall(from: upgraded)
        XCTAssertEqual(restored, hooksOnly)
    }

    func testCommandAndParseCommandEdgeCasesAndRejection() throws {
        let hook = "/path/with 'quote'/lmux-hook"
        let complexCommands = [
            #"echo "a; b" && cat || true"#,
            #"python3 -c 'print("hi # lmux-statusline")' # trailing comment"#,
            "cat <<'EOF'\nhello # lmux-statusline\nEOF",
            "echo line1 \\\n  && echo line2 \\"
        ]
        for orig in complexCommands {
            let cmd = try StatusLineInstaller.command(hookPath: hook, downstream: orig)
            let parsed = StatusLineInstaller.parseCommand(cmd)
            XCTAssertEqual(parsed?.hookPath, hook)
            XCTAssertEqual(parsed?.downstream, orig)
        }

        // Reject NUL bytes.
        XCTAssertThrowsError(try StatusLineInstaller.command(hookPath: "/tmp/h\0", downstream: nil))
        XCTAssertThrowsError(try StatusLineInstaller.command(hookPath: "/tmp/h", downstream: "echo \0"))

        // Tampered wrapper where fallback != escaped arg must return nil.
        let tampered = #"[ -n "$LMUX_PANE_ID" ] && [ -x '/tmp/h' ] && exec '/tmp/h' statusline -- 'echo safe'; echo pwned # lmux-statusline"#
        XCTAssertNil(StatusLineInstaller.parseCommand(tampered))

        let mismatchedHook = #"[ -n "$LMUX_PANE_ID" ] && [ -x '/tmp/a' ] && exec '/tmp/b' statusline -- 'echo hi'; echo hi # lmux-statusline"#
        XCTAssertNil(StatusLineInstaller.parseCommand(mismatchedHook))
    }

    func testCommandAndInstallRequireAnAbsoluteHelperPath() {
        for path in ["", "lmux-hook", "./lmux-hook", "bin/lmux-hook", "~/bin/lmux-hook"] {
            XCTAssertThrowsError(try StatusLineInstaller.command(hookPath: path, downstream: nil))
            XCTAssertThrowsError(try StatusLineInstaller.install(into: "{}", hookPath: path))
        }
    }

    func testPreviouslyInstalledRelativeHelperIsStaleAndCanBeRemoved() throws {
        let relativePath = "bin/lmux-hook"
        let absolutePath = "/Applications/lmux.app/Contents/Resources/bin/lmux-hook"
        let original = #"{"statusLine":{"type":"command","command":"cat","padding":2}}"#
        let absolute = try StatusLineInstaller.install(into: original, hookPath: absolutePath)
        let older = absolute.replacingOccurrences(of: absolutePath, with: relativePath)

        XCTAssertEqual(try StatusLineInstaller.status(of: older, currentHookPath: relativePath),
                       .stale(installedPath: relativePath, downstream: "cat"))
        XCTAssertEqual(try StatusLineInstaller.uninstall(from: older), original)
        XCTAssertEqual(try StatusLineInstaller.install(into: older, hookPath: absolutePath), absolute)
    }

    func testRejectsDuplicateKeysAndNonCommandType() {
        let dupRoot = """
        {
          "statusLine": { "type": "command", "command": "echo 1" },
          "statusLine": { "type": "command", "command": "echo 2" }
        }
        """
        XCTAssertThrowsError(try StatusLineInstaller.install(into: dupRoot, hookPath: "/tmp/hook"))

        let dupCmd = """
        {
          "statusLine": { "type": "command", "command": "echo 1", "command": "echo 2" }
        }
        """
        XCTAssertThrowsError(try StatusLineInstaller.install(into: dupCmd, hookPath: "/tmp/hook"))

        let nonCmd = """
        {
          "statusLine": { "type": "widget", "command": "echo 1" }
        }
        """
        XCTAssertThrowsError(try StatusLineInstaller.install(into: nonCmd, hookPath: "/tmp/hook"))
    }

    func testInstallDeclinesIncompleteExistingStatusLines() {
        for before in [
            #"{"statusLine":{}}"#,
            #"{"statusLine":{"type":"command"}}"#,
            #"{"statusLine":{"type":"command","command":""}}"#
        ] {
            XCTAssertThrowsError(try StatusLineInstaller.install(into: before, hookPath: "/tmp/hook")) {
                XCTAssertEqual($0 as? StatusLineInstaller.StatusLineError, .missingExistingCommand)
            }
            XCTAssertEqual(try StatusLineInstaller.uninstall(from: before), before)
        }
    }

    func testShellWrapperSkipsExecutableHookWithoutPaneID() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("lmux-sl-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let sentinel = dir.appendingPathComponent("sentinel-hook")
        let invoked = dir.appendingPathComponent("invoked").path
        try """
        #!/bin/sh
        : > "$LMUX_TEST_INVOKED"
        exit 90
        """.write(to: sentinel, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: sentinel.path)
        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: sentinel.path))

        let skippedHook = try StatusLineInstaller.command(hookPath: sentinel.path, downstream: "cat")
        let result = try runSh(skippedHook, stdin: #"{"ok":2}"#, env: ["PATH": "/bin:/usr/bin", "LMUX_TEST_INVOKED": invoked])
        XCTAssertEqual(result.status, 0)
        XCTAssertEqual(result.stdout, #"{"ok":2}"#)
        XCTAssertEqual(result.stderr, "")
        XCTAssertFalse(FileManager.default.fileExists(atPath: invoked))
    }

    func testShellWrapperFallsBackWhenHookIsMissing() throws {
        let missingHook = "/tmp/nonexistent-lmux-hook-\(UUID().uuidString)"
        let env = ["PATH": "/bin:/usr/bin", "LMUX_PANE_ID": "p1"]
        let withDownstream = try StatusLineInstaller.command(hookPath: missingHook, downstream: "cat")
        let result = try runSh(withDownstream, stdin: #"{"ok":1}"#, env: env)
        XCTAssertEqual(result.status, 0)
        XCTAssertEqual(result.stdout, #"{"ok":1}"#)
        XCTAssertEqual(result.stderr, "")

        let noDownstream = try StatusLineInstaller.command(hookPath: missingHook, downstream: nil)
        let empty = try runSh(noDownstream, stdin: "{}", env: env)
        XCTAssertEqual(empty.status, 0)
        XCTAssertEqual(empty.stdout, "")
        XCTAssertEqual(empty.stderr, "")
    }

    func testWrapperPreservesDownstreamAfterSamePathHookRollback() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("lmux-sl-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let hook = dir.appendingPathComponent("lmux's hook")
        try FileManager.default.copyItem(at: hookBinary(), to: hook)
        let socketPath = tempSocketPath()
        let telemetry = expectation(description: "supported hook sends telemetry")
        let server = HookSocketServer(path: socketPath, onEvent: { _ in }, onStatusLine: { _ in telemetry.fulfill() })
        try server.start()
        defer { server.stop() }

        let command = try StatusLineInstaller.command(hookPath: hook.path, downstream: "cat; exit 7")
        let env = ["PATH": "/bin:/usr/bin", "LMUX_PANE_ID": "p1", "LMUX_SOCKET": socketPath]
        let payload = #"{"session_id":"s1"}"#
        let supported = try runSh(command, stdin: payload, env: env)
        XCTAssertEqual(supported.status, 7)
        XCTAssertEqual(supported.stdout, payload)
        XCTAssertEqual(supported.stderr, "")
        wait(for: [telemetry], timeout: 2)

        // Older lmux-hook treats an unknown verb as a regular hook invocation and exits 0, silently.
        try FileManager.default.removeItem(at: hook)
        try "#!/bin/sh\nif [ -n \"$LMUX_PANE_ID\" ]; then cat >/dev/null; fi\nexit 0\n"
            .write(to: hook, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: hook.path)
        let rolledBack = try runSh(command, stdin: payload, env: env)
        XCTAssertEqual(rolledBack.status, 7)
        XCTAssertEqual(rolledBack.stdout, payload)
        XCTAssertEqual(rolledBack.stderr, "")
    }

    func testBothPreviousWrapperFormatsCanBeUpgradedAtSamePathAndUninstalled() throws {
        let path = "/Applications/lmux.app/Contents/Resources/bin/lmux-hook"
        let original = #"{"statusLine":{"type":"command","command":"cat","padding":2}}"#
        let legacy = #"[ -n "$LMUX_PANE_ID" ] && [ -x '\#(path)' ] && exec '\#(path)' statusline -- 'cat'; cat # lmux-statusline"#
        let capabilityGuard = #" && [ "$(LMUX_PANE_ID= '\#(path)' statusline --capability </dev/null 2>/dev/null)" = 'lmux-statusline-v1' ]"#
        let withCapability = legacy.replacingOccurrences(of: " ] && exec ", with: " ]\(capabilityGuard) && exec ")
        for oldCommand in [legacy, withCapability] {
            let settings = JSONValue.object([
                .init("statusLine", .object([.init("type", .string("command")), .init("command", .string(oldCommand)),
                                           .init("padding", .number("2"))]))
            ]).render()
            XCTAssertEqual(try StatusLineInstaller.status(of: settings, currentHookPath: path),
                           .stale(installedPath: path, downstream: "cat"))
            let upgraded = try StatusLineInstaller.install(into: settings, hookPath: path)
            XCTAssertNotEqual(upgraded, settings)
            XCTAssertEqual(try StatusLineInstaller.status(of: upgraded, currentHookPath: path),
                           .installed(hookPath: path, downstream: "cat"))
            XCTAssertEqual(try JSONValue.parse(StatusLineInstaller.uninstall(from: settings)), try JSONValue.parse(original))
            XCTAssertEqual(try JSONValue.parse(StatusLineInstaller.uninstall(from: upgraded)), try JSONValue.parse(original))
        }
    }

    func testFallbackMatchesFreshShellStateAndPreservesTrailingBackslash() throws {
        let env = ["PATH": "/bin:/usr/bin"]
        let path = "/tmp/nonexistent-lmux-hook-\(UUID().uuidString)"
        for downstream in [
            #"printf '<%s>\n' "$?" "$_" "$0"; cat; exit 17"#,
            "printf '<%s>\\n' trailing\\"
        ] {
            let direct = try runSh(downstream, stdin: "payload\n", env: env)
            let wrapper = try StatusLineInstaller.command(hookPath: path, downstream: downstream)
            for fallbackEnvironment in [env, env.merging(["LMUX_PANE_ID": "p1"]) { _, pane in pane }] {
                let fallback = try runSh(wrapper, stdin: "payload\n", env: fallbackEnvironment)
                XCTAssertEqual(fallback.status, direct.status)
                XCTAssertEqual(fallback.stdout, direct.stdout)
                XCTAssertEqual(fallback.stderr, direct.stderr)
            }
        }
    }

    func testCLIStatusOmitsDownstreamButExplicitPreviewShowsIt() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("lmux-sl-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let settings = dir.appendingPathComponent("settings.json")
        let sentinel = "synthetic_statusline_value_7c934"
        let original = #"{"statusLine":{"type":"command","command":"printf '%s' '\#(sentinel)'"}}"#
        try Data(original.utf8).write(to: settings)
        let cli = try hookBinary()
        let path = dir.appendingPathComponent("lmux-hook").path
        let env = ["PATH": "/bin:/usr/bin"]
        let base = ["--settings", settings.path, "--hook-path"]
        let absent = try runProcess(cli, arguments: ["statusline-status"] + base + [path], env: env)
        XCTAssertEqual(absent.status, 3)
        XCTAssertTrue(absent.stdout.contains("status:   not installed"))
        let preview = try runProcess(cli, arguments: ["statusline-install"] + base + [path, "--dry-run"], env: env)
        XCTAssertEqual(preview.status, 0)
        XCTAssertTrue(preview.stdout.contains(sentinel))
        XCTAssertEqual(try Data(contentsOf: settings), Data(original.utf8))

        let install = try runProcess(cli, arguments: ["statusline-install"] + base + [path], env: env)
        XCTAssertEqual(install.status, 0)
        for (statusLabel, currentPath, exitCode): (String, String, Int32) in [
            ("installed", path, 0), ("stale", path + "-moved", 4)
        ] {
            let status = try runProcess(cli, arguments: ["statusline-status"] + base + [currentPath], env: env)
            XCTAssertEqual(status.status, exitCode)
            XCTAssertTrue(status.stdout.contains("status:   \(statusLabel)"))
            XCTAssertTrue(status.stdout.contains("hook:     \(path)"))
            XCTAssertFalse(status.stdout.contains(sentinel))
            XCTAssertEqual(status.stderr, "")
        }
    }

    func testStatusLineCLIRejectsRelativeHelperPaths() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("lmux-sl-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let settings = dir.appendingPathComponent("settings.json")
        try Data("{}".utf8).write(to: settings)
        let cli = try hookBinary()

        for verb in ["statusline-install", "statusline-status"] {
            let result = try runProcess(cli, arguments: [verb, "--settings", settings.path, "--hook-path", "bin/lmux-hook"],
                                        env: ["PATH": "/bin:/usr/bin"])
            XCTAssertEqual(result.status, 1)
            XCTAssertTrue(result.stderr.contains("--hook-path must be an absolute path"))
            XCTAssertEqual(try Data(contentsOf: settings), Data("{}".utf8))
        }
    }

    private func runSh(_ script: String, stdin: String, env: [String: String]) throws -> (status: Int32, stdout: String, stderr: String) {
        try runProcess(URL(fileURLWithPath: "/bin/sh"), arguments: ["-c", script], stdin: stdin, env: env)
    }

    private func runProcess(_ executable: URL, arguments: [String], stdin: String = "",
                            env: [String: String]) throws -> (status: Int32, stdout: String, stderr: String) {
        let p = Process()
        p.executableURL = executable
        p.arguments = arguments
        p.environment = env
        let inPipe = Pipe(), outPipe = Pipe(), errPipe = Pipe()
        p.standardInput = inPipe
        p.standardOutput = outPipe
        p.standardError = errPipe
        try p.run()
        signal(SIGPIPE, SIG_IGN)
        try? inPipe.fileHandleForWriting.write(contentsOf: Data(stdin.utf8))
        try inPipe.fileHandleForWriting.close()
        let out = String(decoding: outPipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        let err = String(decoding: errPipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        p.waitUntilExit()
        return (p.terminationStatus, out, err)
    }
}
