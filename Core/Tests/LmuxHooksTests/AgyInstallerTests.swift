import Foundation
import Testing
@testable import LmuxHooks

// @feature: agy-cli-support.feature
@Suite struct AgyInstallerTests {
    let agyEvents = ["SessionStart", "PreInvocation", "PostInvocation", "PreToolUse", "PostToolUse", "Stop"]
    let flatEvents = Set(["SessionStart", "PreInvocation", "PostInvocation", "Stop"])
    let toolEvents = Set(["PreToolUse", "PostToolUse"])
    let hookPath = "/Applications/lmux.app/Contents/MacOS/lmux-hook"

    var target: HookInstaller.Target {
        HookInstaller.Target(events: agyEvents, argument: "agy", appends: false, rootKey: "lmux", style: .agyLifecycle)
    }

    // @scenario: 在既有 hooks.json 安裝與移除 Antigravity Hook 時保留其他設定
    @Test func installIntoEmptyOrNilFile() throws {
        let installed = try HookInstaller.install(into: nil, hookPath: hookPath, target: target)
        let root = try JSONValue.parse(installed)
        guard case .object(let lmuxObj)? = root["lmux"] else {
            Issue.record("expected top-level lmux object")
            return
        }
        #expect(lmuxObj.map(\.key) == agyEvents)

        for event in flatEvents {
            guard case .array(let handlers)? = root["lmux"]?[event] else {
                Issue.record("expected flat array for \(event)")
                continue
            }
            #expect(handlers.count == 1)
            #expect(handlers[0]["type"] == .string("command"))
            #expect(handlers[0]["hooks"] == nil)
            if case .string(let cmd)? = handlers[0]["command"] {
                #expect(cmd.contains("agy \(event)"))
                #expect(cmd.contains(HookInstaller.marker))
            } else {
                Issue.record("missing command for \(event)")
            }
        }

        for event in toolEvents {
            guard case .array(let groups)? = root["lmux"]?[event] else {
                Issue.record("expected matcher group array for \(event)")
                continue
            }
            #expect(groups.count == 1)
            #expect(groups[0]["matcher"] == .string("*"))
            guard case .array(let handlers)? = groups[0]["hooks"] else {
                Issue.record("expected hooks array inside matcher group for \(event)")
                continue
            }
            #expect(handlers.count == 1)
            #expect(handlers[0]["type"] == .string("command"))
        }
    }

    // @scenario: 在既有 hooks.json 安裝與移除 Antigravity Hook 時保留其他設定
    @Test func installPreservesForeignGroupsAndIsIdempotent() throws {
        let foreign = """
        {
          "secret-and-env-guard": {
            "PreToolUse": [
              {
                "matcher": "run_command|read_file",
                "hooks": [
                  {
                    "type": "command",
                    "command": "/usr/local/bin/guard.sh",
                    "timeout": 5
                  }
                ]
              }
            ]
          },
          "orca-status": {
            "SessionStart": [
              {
                "type": "command",
                "command": "/usr/local/bin/orca start"
              }
            ]
          }
        }
        """

        let dir = TestTemp.dir("agy-install")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let hooksFile = dir.appendingPathComponent("hooks.json").path
        try foreign.write(toFile: hooksFile, atomically: true, encoding: .utf8)

        let plan1 = try HookInstaller.planInstall(settingsPath: hooksFile, hookPath: hookPath, target: target)
        #expect(plan1.changed)
        try HookInstaller.apply(plan1, pristineDirectory: dir.appendingPathComponent("pristine"))

        let afterInstall = try String(contentsOfFile: hooksFile, encoding: .utf8)
        let parsedAfter = try JSONValue.parse(afterInstall)
        let parsedBefore = try JSONValue.parse(foreign)
        #expect(parsedAfter["secret-and-env-guard"] == parsedBefore["secret-and-env-guard"])
        #expect(parsedAfter["orca-status"] == parsedBefore["orca-status"])

        let st = try HookInstaller.status(of: afterInstall, target: target)
        #expect(st.isComplete)
        #expect(st.missingEvents.isEmpty)
        #expect(st.commands.count == 6)

        let plan2 = try HookInstaller.planInstall(settingsPath: hooksFile, hookPath: hookPath, target: target)
        #expect(!plan2.changed)
    }

    // @scenario: 在既有 hooks.json 安裝與移除 Antigravity Hook 時保留其他設定
    @Test func uninstallPristineAndEditedSinceInstall() throws {
        let foreign = """
        {
          "secret-and-env-guard": {
            "PreToolUse": [
              {
                "matcher": "*",
                "hooks": [
                  {
                    "type": "command",
                    "command": "/usr/local/bin/guard.sh"
                  }
                ]
              }
            ]
          }
        }
        """
        let dir = TestTemp.dir("agy-uninstall")
        let pristineDir = dir.appendingPathComponent("pristine")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let hooksFile = dir.appendingPathComponent("hooks.json").path
        try foreign.write(toFile: hooksFile, atomically: true, encoding: .utf8)

        let planIn = try HookInstaller.planInstall(settingsPath: hooksFile, hookPath: hookPath, target: target)
        try HookInstaller.apply(planIn, pristineDirectory: pristineDir)

        // Untouched -> byte-for-byte pristine restore
        let planOut = try HookInstaller.planUninstall(settingsPath: hooksFile, target: target, pristineDirectory: pristineDir)
        #expect(planOut.after == foreign)

        // Edited since install -> keep custom handlers inside "lmux"
        let current = try String(contentsOfFile: hooksFile, encoding: .utf8)
        var edited = current.replacingOccurrences(
            of: "\"Stop\": [",
            with: "\"Stop\": [\n      {\n        \"type\": \"command\",\n        \"command\": \"/custom/stop.sh\"\n      },"
        )
        edited = edited.replacingOccurrences(
            of: "\"PreToolUse\": [\n      {",
            with: "\"PreToolUse\": [\n      {\n        \"matcher\": \"Bash\",\n        \"hooks\": [\n          {\n            \"type\": \"command\",\n            \"command\": \"/custom/pre.sh\"\n          }\n        ]\n      },\n      {"
        )
        try edited.write(toFile: hooksFile, atomically: true, encoding: .utf8)

        let planEditedOut = try HookInstaller.planUninstall(settingsPath: hooksFile, target: target, pristineDirectory: pristineDir)
        #expect(planEditedOut.changed)
        let afterEdited = try JSONValue.parse(planEditedOut.after)
        #expect(afterEdited["secret-and-env-guard"] != nil)
        #expect(afterEdited["lmux"]?["Stop"]?.arrayValue?.count == 1)
        #expect(afterEdited["lmux"]?["Stop"]?.arrayValue?.first?["command"] == .string("/custom/stop.sh"))
        #expect(afterEdited["lmux"]?["PreToolUse"]?.arrayValue?.count == 1)
        #expect(afterEdited["lmux"]?["PreToolUse"]?.arrayValue?.first?["matcher"] == .string("Bash"))
        #expect(afterEdited["lmux"]?["SessionStart"] == nil)
    }

    @Test func rejectsDuplicateRootKeyAndMalformedShapes() throws {
        let dupRoot = """
        {
          "lmux": {},
          "lmux": {}
        }
        """
        #expect(throws: HookInstaller.InstallError.duplicateKey("lmux")) {
            try HookInstaller.install(into: dupRoot, hookPath: hookPath, target: target)
        }

        let badRoot = """
        {
          "lmux": []
        }
        """
        #expect(throws: HookInstaller.InstallError.notAnObject("lmux")) {
            try HookInstaller.install(into: badRoot, hookPath: hookPath, target: target)
        }

        let badEvent = """
        {
          "lmux": {
            "Stop": {}
          }
        }
        """
        #expect(throws: HookInstaller.InstallError.notAnObject("lmux.Stop")) {
            try HookInstaller.install(into: badEvent, hookPath: hookPath, target: target)
        }
    }

    // @scenario: 在非 lmux 環境執行 Antigravity Hook 時快速輸出合法 JSON 並退出
    @Test func commandShellSafetyAndFallbackExecution() throws {
        let trickyPath = "/Applications/My App's/lmux-hook"
        for event in agyEvents {
            let cmd = HookInstaller.command(hookPath: trickyPath, argument: "agy", event: event, style: .agyLifecycle)
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/bin/sh")
            proc.arguments = ["-c", cmd]
            var env = ProcessInfo.processInfo.environment
            env.removeValue(forKey: "LMUX_PANE_ID")
            proc.environment = env
            let out = Pipe()
            proc.standardOutput = out
            try proc.run()
            proc.waitUntilExit()
            #expect(proc.terminationStatus == 0)
            let stdout = String(decoding: out.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            if event == "PreToolUse" || event == "Stop" {
                #expect(stdout == "{\"decision\":\"allow\"}\n")
                #expect(!stdout.contains("auto_approve"))
            } else {
                #expect(stdout == "{}\n")
            }
        }

        // Verify exec runs the target executable and replaces sh ($$ == proc.processIdentifier) when LMUX_PANE_ID is set
        let dir = TestTemp.dir("agy-exec")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let mockHook = dir.appendingPathComponent("mock's hook.sh")
        try "#!/bin/sh\nprintf 'exec:%s:%s\\n' \"$$\" \"$*\"\n".write(to: mockHook, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: mockHook.path)

        let cmd = HookInstaller.command(hookPath: mockHook.path, argument: "agy", event: "Stop", style: .agyLifecycle)
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/bin/sh")
        proc.arguments = ["-c", cmd]
        var env = ProcessInfo.processInfo.environment
        env["LMUX_PANE_ID"] = "pane-1"
        proc.environment = env
        let out = Pipe()
        proc.standardOutput = out
        try proc.run()
        proc.waitUntilExit()
        #expect(proc.terminationStatus == 0)
        let stdout = String(decoding: out.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        #expect(stdout == "exec:\(proc.processIdentifier):agy Stop\n")
    }

    @Test func agentKindAgyAndFacadePaths() throws {
        #expect(AgentKind.agy.rawValue == "agy")
        #expect(AgentKind.agy.displayName == "Antigravity")
        #expect(AgentKind(rawValue: "agy") == .agy)

        let stdPath = AgyHookInstaller.defaultHooksPath(environment: ["HOME": "/Users/tester"])
        #expect(stdPath == "/Users/tester/.gemini/config/hooks.json")

        let emptyHomePath = AgyHookInstaller.defaultHooksPath(environment: ["HOME": ""])
        #expect(emptyHomePath == NSHomeDirectory() + "/.gemini/config/hooks.json")

        let overridePath = AgyHookInstaller.defaultHooksPath(environment: [
            "HOME": "/Users/tester",
            "LMUX_AGY_HOOKS_PATH": "/tmp/custom-agy-hooks.json",
        ])
        #expect(overridePath == "/tmp/custom-agy-hooks.json")
    }

    @Test func agyHookInstallerDetectsInstallationAndRoundTrips() throws {
        let dir = TestTemp.dir("agy-facade")
        let home = dir.appendingPathComponent("home")
        let bin = dir.appendingPathComponent("bin")
        try FileManager.default.createDirectory(at: bin, withIntermediateDirectories: true)

        // Neither ~/.gemini/config, ~/.gemini/antigravity-cli, nor agy on PATH
        #expect(!AgyHookInstaller.isInstalled(environment: ["HOME": home.path, "PATH": bin.path]))

        // Executable agy on PATH
        let agyBin = bin.appendingPathComponent("agy")
        try "#!/bin/sh\n".write(to: agyBin, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: agyBin.path)
        #expect(AgyHookInstaller.isInstalled(environment: ["HOME": home.path, "PATH": bin.path]))

        // Directory detection (~/.gemini/config)
        let cfgDir = home.appendingPathComponent(".gemini/config")
        try FileManager.default.createDirectory(at: cfgDir, withIntermediateDirectories: true)
        #expect(AgyHookInstaller.isInstalled(environment: ["HOME": home.path, "PATH": "/nonexistent"]))

        // planInstall / isComplete / status / planUninstall round-trip
        let hooksFile = cfgDir.appendingPathComponent("hooks.json").path
        let pristine = dir.appendingPathComponent("pristine")
        let planIn = try AgyHookInstaller.planInstall(hooksPath: hooksFile, hookPath: hookPath)
        #expect(planIn.changed)
        try HookInstaller.apply(planIn, pristineDirectory: pristine)
        #expect(AgyHookInstaller.isComplete(hooksPath: hooksFile))
        #expect(try AgyHookInstaller.status(hooksPath: hooksFile).isComplete)

        let planOut = try AgyHookInstaller.planUninstall(hooksPath: hooksFile, pristineDirectory: pristine)
        #expect(planOut.removesFile)
        try HookInstaller.apply(planOut, pristineDirectory: pristine)
        #expect(!FileManager.default.fileExists(atPath: hooksFile))
        #expect(!AgyHookInstaller.isComplete(hooksPath: hooksFile))
    }

    @Test func disabledGroupAndSwappedEventCommandsAreReportedNotHealthy() throws {
        let installed = try HookInstaller.install(into: nil, hookPath: hookPath, target: target)
        let disabled = installed.replacingOccurrences(of: "\"lmux\": {", with: "\"lmux\": {\n    \"enabled\": false,")
        let disabledStatus = try HookInstaller.status(of: disabled, target: target)
        #expect(disabledStatus.isDisabled)
        #expect(!disabledStatus.isComplete)
        #expect(disabledStatus.commands.isEmpty)
        #expect(disabledStatus.missingEvents == agyEvents)

        let preCmd = HookInstaller.command(hookPath: hookPath, argument: "agy", event: "PreToolUse", style: .agyLifecycle)
        let stopCmd = HookInstaller.command(hookPath: hookPath, argument: "agy", event: "Stop", style: .agyLifecycle)
        let swapped = installed
            .replacingOccurrences(of: "agy PreToolUse;", with: "__TMP_STOP__")
            .replacingOccurrences(of: "agy Stop;", with: "agy PreToolUse;")
            .replacingOccurrences(of: "__TMP_STOP__", with: "agy Stop;")
        let swappedStatus = try HookInstaller.status(of: swapped, target: target)
        #expect(!swappedStatus.isComplete)
        #expect(swappedStatus.missingEvents.contains("PreToolUse"))
        #expect(swappedStatus.missingEvents.contains("Stop"))
        #expect(swappedStatus.commandsByEvent["PreToolUse"] == [stopCmd])
        #expect(swappedStatus.commandsByEvent["Stop"] == [preCmd])
    }

    @Test func narrowedToolMatchersAreReportedIncompleteAndRepaired() throws {
        let dir = TestTemp.dir("agy-matcher")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let path = dir.appendingPathComponent("hooks.json").path
        let installed = try HookInstaller.install(into: nil, hookPath: hookPath, target: target)
        let narrowed = installed.replacingOccurrences(of: "\"matcher\": \"*\"", with: "\"matcher\": \"run_command\"")
        try narrowed.write(toFile: path, atomically: true, encoding: .utf8)

        #expect(!AgyHookInstaller.isComplete(hooksPath: path))
        #expect(try AgyHookInstaller.status(hooksPath: path).missingEvents == ["PreToolUse", "PostToolUse"])
        let repair = try AgyHookInstaller.planInstall(hooksPath: path, hookPath: hookPath)
        #expect(repair.after == installed)

        let unrestricted = installed.replacingOccurrences(of: "\"matcher\": \"*\"", with: "\"matcher\": \"\"")
        #expect(try HookInstaller.status(of: unrestricted, target: target).isComplete)
    }

    @Test func installRefusesToEnableForeignHandlersInDisabledGroup() throws {
        let disabled = """
        {
          "lmux": {
            "enabled": false,
            "Stop": [{"type":"command","command":"/custom/stop.sh"}],
            "PreToolUse": [{"matcher":"*","hooks":[{"type":"command","command":"/custom/pre.sh"}]}]
          }
        }
        """
        #expect(throws: HookInstaller.InstallError.disabledGroupContainsForeignHooks("lmux")) {
            try HookInstaller.install(into: disabled, hookPath: hookPath, target: target)
        }
    }

    @Test func installCanEnableDisabledGroupContainingOnlyManagedHooks() throws {
        let installed = try HookInstaller.install(into: nil, hookPath: hookPath, target: target)
        let disabled = installed.replacingOccurrences(of: "\"lmux\": {", with: "\"lmux\": {\n    \"enabled\": false,")
        let enabled = try HookInstaller.install(into: disabled, hookPath: hookPath, target: target)
        #expect(enabled == installed)
        #expect(try HookInstaller.status(of: enabled, target: target).isComplete)
    }

    @Test(arguments: [HookInstaller.Target.claude, CodexHookInstaller.target])
    func standardTargetsPreserveEnabledMetadata(standard: HookInstaller.Target) throws {
        let installed = try HookInstaller.install(into: "{\"hooks\":{\"enabled\":false}}", hookPath: hookPath, target: standard)
        #expect(try JSONValue.parse(installed)["hooks"]?["enabled"] == .bool(false))
        let status = try HookInstaller.status(of: installed, target: standard)
        #expect(!status.isDisabled)
        #expect(status.isComplete)
    }
}

private extension JSONValue {
    var arrayValue: [JSONValue]? {
        if case .array(let a) = self { return a }
        return nil
    }
}
