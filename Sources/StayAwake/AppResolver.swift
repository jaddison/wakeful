import AppKit
import Darwin

struct AppRef: Hashable {
    let id: String
    let name: String
    let icon: NSImage?
    /// False for daemons and command-line tools.
    let isApp: Bool

    static func == (a: AppRef, b: AppRef) -> Bool { a.id == b.id }
    func hash(into h: inout Hasher) { h.combine(id) }
}

private typealias ResponsibleFn = @convention(c) (pid_t) -> pid_t

/// Private but long-stable libsystem call; maps helper and XPC processes
/// (e.g. Safari's WebKit GPU process) to the app that owns them.
private let responsibleFn: ResponsibleFn? = {
    guard let sym = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "responsibility_get_pid_responsible_for_pid") else {
        return nil
    }
    return unsafeBitCast(sym, to: ResponsibleFn.self)
}()

/// Maps a process to the app a person would recognise.
final class AppResolver {
    private var cache: [pid_t: AppRef] = [:]

    func resolve(pid: pid_t, coreAudioBundleID: String?) -> AppRef {
        if let cached = cache[pid] { return cached }
        let ref = lookup(pid: pid, coreAudioBundleID: coreAudioBundleID)
        cache[pid] = ref
        return ref
    }

    func prune(keeping pids: Set<pid_t>) {
        cache = cache.filter { pids.contains($0.key) }
    }

    private func lookup(pid: pid_t, coreAudioBundleID: String?) -> AppRef {
        let owner = responsiblePID(pid)

        // Outermost .app in the executable path also catches Electron/Chromium helpers.
        if let appURL = outermostApp(pid: owner) ?? outermostApp(pid: pid),
           let id = Bundle(url: appURL)?.bundleIdentifier {
            var name = FileManager.default.displayName(atPath: appURL.path)
            if name.hasSuffix(".app") { name = String(name.dropLast(4)) }
            return AppRef(id: id, name: name, icon: NSWorkspace.shared.icon(forFile: appURL.path), isApp: true)
        }

        if let running = NSRunningApplication(processIdentifier: owner), let id = running.bundleIdentifier {
            return AppRef(id: id, name: running.localizedName ?? id, icon: running.icon,
                          isApp: running.activationPolicy == .regular)
        }

        let exe = executablePath(pid).map { URL(fileURLWithPath: $0).lastPathComponent }
        let id = coreAudioBundleID ?? exe.map { "process:\($0)" } ?? "pid:\(pid)"
        return AppRef(id: id, name: exe ?? id, icon: nil, isApp: false)
    }

    private func responsiblePID(_ pid: pid_t) -> pid_t {
        guard let fn = responsibleFn else { return pid }
        let owner = fn(pid)
        return owner > 0 ? owner : pid
    }

    private func outermostApp(pid: pid_t) -> URL? {
        guard let path = executablePath(pid) else { return nil }
        let parts = path.split(separator: "/", omittingEmptySubsequences: false)
        guard let i = parts.firstIndex(where: { $0.hasSuffix(".app") }) else { return nil }
        return URL(fileURLWithPath: parts[...i].joined(separator: "/"))
    }

    private func executablePath(_ pid: pid_t) -> String? {
        var buf = [CChar](repeating: 0, count: 4096)
        guard proc_pidpath(pid, &buf, UInt32(buf.count)) > 0 else { return nil }
        return String(cString: buf)
    }
}
