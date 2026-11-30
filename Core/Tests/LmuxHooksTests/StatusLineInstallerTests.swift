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

    func testShellWrapperFallbacksViaRealBinSh() throws {
        let missingHook = "/tmp/nonexistent-lmux-hook-\(UUID().uuidString)"

        func runSh(_ script: String, stdin: String, env: [String: String]) throws -> (status: Int32, stdout: String, stderr: String) {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/bin/sh")
            p.arguments = ["-c", script]
            p.environment = env
            let inPipe = Pipe(), outPipe = Pipe(), errPipe = Pipe()
            p.standardInput = inPipe
            p.standardOutput = outPipe
            p.standardError = errPipe
            try p.run()
            inPipe.fileHandleForWriting.write(Data(stdin.utf8))
            inPipe.fileHandleForWriting.closeFile()
            let out = String(decoding: outPipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            let err = String(decoding: errPipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            p.waitUntilExit()
            return (p.terminationStatus, out, err)
        }

        let withDownstream = try StatusLineInstaller.command(hookPath: missingHook, downstream: "cat")
        // 1. Missing hook binary -> fallback to downstream with full stdin.
        let r1 = try runSh(withDownstream, stdin: #"{"ok":1}"#, env: ["PATH": "/bin:/usr/bin", "LMUX_PANE_ID": "p1"])
        XCTAssertEqual(r1.status, 0)
        XCTAssertEqual(r1.stdout, #"{"ok":1}"#)
        XCTAssertEqual(r1.stderr, "")

        // 2. Unset LMUX_PANE_ID -> short-circuit to downstream directly (even if hook executable existed).
        let r2 = try runSh(withDownstream, stdin: #"{"ok":2}"#, env: ["PATH": "/bin:/usr/bin"])
        XCTAssertEqual(r2.status, 0)
        XCTAssertEqual(r2.stdout, #"{"ok":2}"#)
        XCTAssertEqual(r2.stderr, "")

        // 3. Missing hook binary & no downstream -> exit 0, empty stdout/stderr.
        let noDownstream = try StatusLineInstaller.command(hookPath: missingHook, downstream: nil)
        let r3 = try runSh(noDownstream, stdin: "{}", env: ["PATH": "/bin:/usr/bin", "LMUX_PANE_ID": "p1"])
        XCTAssertEqual(r3.status, 0)
        XCTAssertEqual(r3.stdout, "")
        XCTAssertEqual(r3.stderr, "")
    }
}
