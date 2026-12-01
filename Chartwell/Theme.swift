import Cocoa

enum Theme {
    static let navy = NSColor(srgbRed: 0.106, green: 0.157, blue: 0.267, alpha: 1)
    static let accent = NSColor(srgbRed: 0.180, green: 0.459, blue: 0.710, alpha: 1)
    static let background = NSColor(srgbRed: 0.961, green: 0.966, blue: 0.974, alpha: 1)
    static let primaryText = NSColor(srgbRed: 0.10, green: 0.12, blue: 0.16, alpha: 1)
    static let secondaryText = NSColor(srgbRed: 0.40, green: 0.44, blue: 0.50, alpha: 1)
}

enum BuildInfo {
    static var summary: String {
        let info = Bundle.main.infoDictionary ?? [:]
        let version = info["CFBundleShortVersionString"] as? String ?? "?"
        let build = info["CFBundleVersion"] as? String ?? "?"
        var s = "v\(version) (build \(build)"
        if let sha = info["GitSHA"] as? String, !sha.isEmpty {
            s += " \u{2022} \(sha)"
        }
        return s + ")"
    }
}
