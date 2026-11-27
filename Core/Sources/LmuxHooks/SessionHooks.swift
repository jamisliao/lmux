import Foundation
import LmuxPrivateFile

public enum SessionHooks {
    public static func settingsJSON(hookPath: String) -> String {
        let group = HookInstaller.group(hookPath: hookPath)
        let events = HookInstaller.events.map { JSONValue.Member($0, .array([group])) }
        return JSONValue.object([.init("hooks", .object(events))]).render() + "\n"
    }

    public static func write(to url: URL, hookPath: String) throws {
        try PrivateFile.replace(url, Data(settingsJSON(hookPath: hookPath).utf8), mode: 0o600)
    }
}
