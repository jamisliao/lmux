// Test hygiene: no test window may ever reach a display, and no test process may show up in
// the Dock / ⌘Tab. Polls the window server every 50 ms while a harness runs (apptest.sh).
//
//   window-watch ROOT_PID OUT [STOP_FILE]
//     watches every process descended from ROOT_PID; each window of theirs whose bounds meet
//     a display, and each of them with a regular (Dock) activation policy, is written to OUT
//     once. Stops when STOP_FILE exists or ROOT_PID is gone. OUT empty = clean.
//   window-watch --all OUT [STOP_FILE]
//     same for every process named lmux* not running from /Applications (manual audits).
//   window-watch --test-attribution
//     checks process attribution with synthetic PID reuse and ancestry changes.

import AppKit
import Darwin

let args = CommandLine.arguments
if args.count == 2 && args[1] == "--test-attribution" { exit(testAttribution()) }
guard args.count >= 3 else { FileHandle.standardError.write("usage: window-watch ROOT_PID|--all OUT [STOP_FILE]\n".data(using: .utf8)!); exit(2) }
let all = args[1] == "--all"
let root = pid_t(args[1]) ?? 0
let out = args[2]
let stop = args.count > 3 ? args[3] : nil
FileManager.default.createFile(atPath: out, contents: nil)
let fh = FileHandle(forWritingAtPath: out)!
let me = getpid()

struct ProcessIdentity: Equatable {
    let pid: pid_t
    let parent: pid_t
    let startSeconds: UInt64
    let startMicroseconds: UInt64

    var startStamp: String { "\(startSeconds).\(String(format: "%06llu", startMicroseconds))" }
    var key: String { "\(pid)@\(startStamp)" }

    func sameLifetime(as other: Self) -> Bool {
        pid == other.pid && startSeconds == other.startSeconds && startMicroseconds == other.startMicroseconds
    }

    func startedNoLater(than other: Self) -> Bool {
        (startSeconds, startMicroseconds) <= (other.startSeconds, other.startMicroseconds)
    }
}

func processIdentity(_ p: pid_t) -> ProcessIdentity? {
    var info = proc_bsdinfo()
    let n = proc_pidinfo(p, PROC_PIDTBSDINFO, 0, &info, Int32(MemoryLayout<proc_bsdinfo>.size))
    guard n == MemoryLayout<proc_bsdinfo>.size else { return nil }
    return ProcessIdentity(pid: p, parent: pid_t(info.pbi_ppid),
                           startSeconds: info.pbi_start_tvsec, startMicroseconds: info.pbi_start_tvusec)
}

func attributedProcess(_ pid: pid_t, root: ProcessIdentity,
                       lookup: (pid_t) -> ProcessIdentity?) -> ProcessIdentity? {
    guard let owner = lookup(pid) else { return nil }
    var chain = [owner]
    var current = owner
    // Parent PIDs can be reused independently of the window owner's PID.
    for _ in 0..<64 {
        if current.pid == root.pid {
            guard current.sameLifetime(as: root), chain.allSatisfy({ lookup($0.pid) == $0 }) else { return nil }
            return owner
        }
        guard current.parent > 1, let parent = lookup(current.parent),
              parent.startedNoLater(than: current) else { return nil }
        chain.append(parent)
        current = parent
    }
    return nil
}

func testAttribution() -> Int32 {
    func fixture(_ pid: pid_t, parent: pid_t, start: UInt64) -> ProcessIdentity {
        ProcessIdentity(pid: pid, parent: parent, startSeconds: start, startMicroseconds: 0)
    }
    let root = fixture(100, parent: 1, start: 10)
    let child = fixture(300, parent: 100, start: 20)
    var processes = [root.pid: root, child.pid: child]
    func lookup(_ pid: pid_t) -> ProcessIdentity? { processes[pid] }
    func check(_ name: String, _ pass: Bool) -> Bool {
        print("\(pass ? "PASS" : "FAIL") \(name)")
        return pass
    }
    var passed = check("accepts a descendant", attributedProcess(child.pid, root: root, lookup: lookup) == child)
    processes[child.pid] = fixture(child.pid, parent: 1, start: 30)
    passed = check("rejects a reused PID outside the harness", attributedProcess(child.pid, root: root, lookup: lookup) == nil) && passed
    processes[child.pid] = fixture(child.pid, parent: 100, start: 40)
    passed = check("accepts a reused PID inside the harness",
                   attributedProcess(child.pid, root: root, lookup: lookup)?.startSeconds == 40) && passed
    processes[child.pid] = fixture(child.pid, parent: 1, start: 40)
    passed = check("rejects a reparented live process", attributedProcess(child.pid, root: root, lookup: lookup) == nil) && passed
    processes[root.pid] = fixture(root.pid, parent: 1, start: 50)
    processes[child.pid] = fixture(child.pid, parent: 100, start: 60)
    passed = check("rejects a reused harness root", attributedProcess(child.pid, root: root, lookup: lookup) == nil) && passed
    processes[root.pid] = root
    processes[child.pid] = child
    let reusedParent = fixture(400, parent: root.pid, start: 50)
    processes[400] = reusedParent
    processes[child.pid] = fixture(child.pid, parent: reusedParent.pid, start: 20)
    passed = check("rejects a reused parent newer than the owner",
                   attributedProcess(child.pid, root: root, lookup: lookup) == nil) && passed
    processes[child.pid] = child
    var reads = 0
    func changingLookup(_ pid: pid_t) -> ProcessIdentity? {
        if pid == child.pid {
            reads += 1
            if reads > 1 { return fixture(child.pid, parent: 1, start: 70) }
        }
        return lookup(pid)
    }
    passed = check("rejects identity changes while sampling",
                   attributedProcess(child.pid, root: root, lookup: changingLookup) == nil) && passed
    return passed ? 0 : 1
}
/// The process's command line (which harness mode it is), for the report.
func command(_ p: pid_t) -> String {
    var mib = [CTL_KERN, KERN_PROCARGS2, p], size = 0
    guard sysctl(&mib, 3, nil, &size, nil, 0) == 0, size > 4 else { return "" }
    var buf = [UInt8](repeating: 0, count: size)
    guard sysctl(&mib, 3, &buf, &size, nil, 0) == 0 else { return "" }
    let argc = Int(buf.withUnsafeBytes { $0.load(as: Int32.self) })
    var parts = buf[4..<size].split(separator: 0, omittingEmptySubsequences: true).map { String(decoding: $0, as: UTF8.self) }
    parts.removeFirst()  // the exec path
    return parts.prefix(argc).map { ($0 as NSString).lastPathComponent }.joined(separator: " ")
}
func path(_ p: pid_t) -> String {
    var buf = [CChar](repeating: 0, count: 4 * Int(MAXPATHLEN))
    return proc_pidpath(p, &buf, UInt32(buf.count)) > 0 ? String(cString: buf) : ""
}
let rootIdentity = all ? nil : processIdentity(root)
func watched(_ p: pid_t) -> ProcessIdentity? {
    guard p != me else { return nil }
    if all {
        guard let process = processIdentity(p) else { return nil }
        let exe = path(p)
        guard (exe as NSString).lastPathComponent.hasPrefix("lmux"), !exe.hasPrefix("/Applications/"),
              processIdentity(p) == process else { return nil }
        return process
    }
    guard let rootIdentity else { return nil }
    return attributedProcess(p, root: rootIdentity, lookup: processIdentity)
}
func provenance(_ process: ProcessIdentity) -> String {
    let harness = rootIdentity.map { "root=\($0.pid) rootStarted=\($0.startStamp)" } ?? "root=--all"
    return "pid=\(process.pid) ppid=\(process.parent) started=\(process.startStamp) \(harness)"
}
func allPids() -> [pid_t] {
    let n = proc_listallpids(nil, 0)
    var pids = [pid_t](repeating: 0, count: Int(n) + 64)
    let got = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.size))
    return Array(pids.prefix(Int(max(got, 0))))
}
func displays() -> [CGRect] {
    var ids = [CGDirectDisplayID](repeating: 0, count: 16), n: UInt32 = 0
    CGGetActiveDisplayList(16, &ids, &n)
    return ids.prefix(Int(n)).map { CGDisplayBounds($0) }
}

var seen = Set<String>()
func report(_ key: String, _ line: String) {
    guard seen.insert(key).inserted else { return }
    let ts = String(format: "%.2f", Date().timeIntervalSince1970)
    fh.write("\(ts) \(line)\n".data(using: .utf8)!)
}

var tick = 0
while true {
    if let stop, FileManager.default.fileExists(atPath: stop) { break }
    if !all {
        guard let rootIdentity, let currentRoot = processIdentity(root),
              currentRoot.sameLifetime(as: rootIdentity) else { break }
    }
    let screens = displays()
    let list = CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]] ?? []
    for w in list {
        guard let pid = w[kCGWindowOwnerPID as String] as? pid_t,
              (w[kCGWindowIsOnscreen as String] as? Bool) == true,
              let b = w[kCGWindowBounds as String] as? NSDictionary,
              let r = CGRect(dictionaryRepresentation: b),
              r.width > 0, r.height > 0, screens.contains(where: { $0.intersects(r) }),
              let process = watched(pid) else { continue }
        let owner = w[kCGWindowOwnerName as String] as? String ?? "?"
        let num = w[kCGWindowNumber as String] as? Int ?? 0
        let layer = w[kCGWindowLayer as String] as? Int ?? 0
        let alpha = w[kCGWindowAlpha as String] as? Double ?? 1
        let name = w[kCGWindowName as String] as? String ?? ""
        let argv = command(pid)
        guard watched(pid) == process else { continue }
        report("w\(process.key).\(num)", "WINDOW \(owner) \(provenance(process)) [\(argv)] #\(num) layer=\(layer) alpha=\(alpha) bounds=\(r) name=\(name)")
    }
    // The Dock / ⌘Tab: a regular activation policy (checked every 4th tick, ~200 ms).
    if tick % 4 == 0 {
        for p in allPids() where p > 0 && p != me {
            guard let app = NSRunningApplication(processIdentifier: p), app.activationPolicy == .regular,
                  let process = watched(p) else { continue }
            let argv = command(p)
            guard watched(p) == process else { continue }
            report("d\(process.key)", "DOCK \(provenance(process)) [\(argv)] activationPolicy=regular")
        }
    }
    tick += 1
    usleep(50_000)
}
