import AppKit

// "lmux isn't receiving Claude Code hooks from this pane": a claude has run in a pane for a while
// and no hook event ever came from it. One passive card per pane.
//
// No polling: a pane's title change (a command starting; Claude Code titling the terminal) or a Return arms
// one deferred check; nothing runs while the pane is idle, and nothing once a hook was heard.

extension LmuxController {
    /// Any hook event from the pane: hooks work there, the hint is never needed.
    func heardHook(_ pane: Pane) {
        guard !pane.hooksHeard else { return }
        pane.hooksHeard = true
        pane.hooksHintCheck?.cancel()
        pane.hooksHintCheck = nil
    }

    func considerHooksHint(_ pane: Pane, after delay: TimeInterval? = nil) {
        guard !pane.hooksHeard, !pane.hooksHinted, pane.hooksHintCheck == nil else { return }
        let work = DispatchWorkItem { [weak self, weak pane] in
            MainActor.assumeIsolated {
                guard let self, let pane else { return }
                pane.hooksHintCheck = nil
                self.checkHooksHint(pane)
            }
        }
        pane.hooksHintCheck = work
        DispatchQueue.main.asyncAfter(deadline: .now() + (delay ?? hooksHintDelay), execute: work)
    }

    func checkHooksHint(_ pane: Pane) {
        guard !pane.hooksHeard, !pane.hooksHinted, self.pane(id: pane.id) != nil else { return }
        let fg = pane.foregroundPID
        // Claude Code only: Codex has its own one-time notice (noticeCodexStarting).
        guard fg > 0, let pid = ClaudeProcess.representative(ofGroup: fg), Self.isClaudeNotCodex(pid) else { return }
        // Started since the check was armed: give it the full delay (SessionStart comes within a second).
        let age = ClaudeProcess.age(pid) ?? hooksHintDelay
        if age < hooksHintDelay * 0.8 { considerHooksHint(pane, after: hooksHintDelay - age); return }
        pane.hooksHinted = true
        let installed = (try? claudeStatus(settingsPath: HooksSetup.settingsPath()))?.isInstalled == true
        let detail = installed
            ? "Open a new terminal tab and run claude to load the lmux shell startup block."
            : "Install the lmux shell startup block, then open a new terminal tab and run claude."
        log("hooks hint: \(installed ? "restart" : "install") pane=\(pane.id)")
        showCard(pane, message: Self.bold("", "lmux isn’t receiving Claude Code hooks from this pane.", ""),
                 detail: detail, confirmTitle: installed ? "OK" : "Install Hooks…", passive: true) { [weak self] in
            if !installed { self?.presentHooksSheet(install: true) }
        }
    }

    nonisolated static func isClaudeNotCodex(_ pid: pid_t) -> Bool {
        ClaudeProcess.isClaude(pid) && !(ClaudeProcess.arguments(pid) ?? []).prefix(2).contains(where: isCodexArgument)
    }
}

extension ClaudeProcess {
    /// Seconds since `pid` started.
    static func age(_ pid: pid_t) -> TimeInterval? {
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size else { return nil }
        let start = Double(info.pbi_start_tvsec) + Double(info.pbi_start_tvusec) / 1e6
        return Date().timeIntervalSince1970 - start
    }
}
