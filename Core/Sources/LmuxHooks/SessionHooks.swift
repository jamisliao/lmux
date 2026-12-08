import Foundation
import LmuxPrivateFile

public enum SessionHooks {
    public static func settingsJSON(hookPath: String) -> String {
        let events = HookInstaller.events.map { event in
            let group = HookInstaller.desired(for: event, hookPath: hookPath, target: .claude)
            return JSONValue.Member(event, .array([group]))
        }
        return JSONValue.object([.init("hooks", .object(events))]).render() + "\n"
    }

    public static func write(to url: URL, hookPath: String) throws {
        try PrivateFile.replace(url, Data(settingsJSON(hookPath: hookPath).utf8), mode: 0o600)
    }

    public static func writeVerification(to url: URL, hookPath: String, id: UUID) throws {
        let group = HookInstaller.desired(for: "SessionStart", hookPath: hookPath, target: .claude,
                                          additionalArguments: ["verify-scoped", id.uuidString])
        let settings = JSONValue.object([.init("hooks", .object([.init("SessionStart", .array([group]))]))])
        try PrivateFile.replace(url, Data((settings.render() + "\n").utf8), mode: 0o600)
    }
}
