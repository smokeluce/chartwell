import Cocoa

enum Theme {
    static let navy = NSColor(srgbRed: 0.106, green: 0.157, blue: 0.267, alpha: 1)
    static let accent = NSColor(srgbRed: 0.180, green: 0.459, blue: 0.710, alpha: 1)
    static let warm = NSColor(srgbRed: 0.710, green: 0.431, blue: 0.180, alpha: 1)
    static let warmTint = NSColor(srgbRed: 1.0, green: 0.941, blue: 0.890, alpha: 1)
    static let background = NSColor(srgbRed: 0.961, green: 0.966, blue: 0.974, alpha: 1)
    static let primaryText = NSColor(srgbRed: 0.10, green: 0.12, blue: 0.16, alpha: 1)
    static let secondaryText = NSColor(srgbRed: 0.40, green: 0.44, blue: 0.50, alpha: 1)
}

enum BuildInfo {
    static var parts: (version: String, build: String, sha: String) {
        let info = Bundle.main.infoDictionary ?? [:]
        let version = info["CFBundleShortVersionString"] as? String ?? "?"
        var build = info["CFBundleVersion"] as? String ?? "?"
        var sha = info["GitSHA"] as? String ?? ""
        if let url = Bundle.main.url(forResource: "build_stamp", withExtension: "txt"),
            let text = try? String(contentsOf: url, encoding: .utf8) {
            let bits = text.split(separator: " ").map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            if bits.count > 0, !bits[0].isEmpty { build = bits[0] }
            if bits.count > 1 { sha = bits[1] }
        }
        return (version, build, sha)
    }

    static var summary: String {
        let p = parts
        var s = "v\(p.version) (build \(p.build)"
        if !p.sha.isEmpty { s += " \u{2022} \(p.sha)" }
        return s + ")"
    }
}

enum SafeSave {
    static func timestampedName(_ base: String, ext: String) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HHmm"
        return base + " - " + f.string(from: Date()) + "." + ext
    }

    // Never replaces an existing file: adds " (2)", " (3)" and so on instead.
    static func uniqueURL(_ url: URL) -> URL {
        let fm = FileManager.default
        if !fm.fileExists(atPath: url.path) { return url }
        let dir = url.deletingLastPathComponent()
        let ext = url.pathExtension
        let base = url.deletingPathExtension().lastPathComponent
        var n = 2
        while true {
            let name = base + " (\(n))" + (ext.isEmpty ? "" : "." + ext)
            let candidate = dir.appendingPathComponent(name)
            if !fm.fileExists(atPath: candidate.path) { return candidate }
            n += 1
        }
    }

    static func notifyIfRenamed(requested: URL, saved: URL) {
        if requested.path == saved.path { return }
        let a = NSAlert()
        a.messageText = "Existing file kept"
        a.informativeText = "A file named \u{201C}\(requested.lastPathComponent)\u{201D} already exists, so this export was saved as \u{201C}\(saved.lastPathComponent)\u{201D}. Nothing was replaced."
        a.addButton(withTitle: "OK")
        a.runModal()
    }
}
