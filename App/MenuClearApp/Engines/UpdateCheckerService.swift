import Foundation

/// Clean update-checking abstraction matching Sparkle 2 appcast XML feeds.
/// Swappable to SPUStandardUpdaterController when signing release builds with EdDSA keys.
protocol UpdateChecking: Sendable {
    func checkForUpdates(feedURL: URL, currentVersion: String) async -> UpdateCheckResult
}

enum UpdateCheckResult: Equatable, Sendable {
    case upToDate(current: String)
    case updateAvailable(version: String, downloadURL: URL?)
    case unavailable(reason: String)
}

struct AppcastUpdateChecker: UpdateChecking, Sendable {
    func checkForUpdates(feedURL: URL, currentVersion: String) async -> UpdateCheckResult {
        var request = URLRequest(url: feedURL)
        request.timeoutInterval = 8
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
                  let xml = String(data: data, encoding: .utf8) else {
                return .unavailable(reason: "Feed unreachable")
            }
            if let version = extractFirstMatch(in: xml, pattern: #"sparkle:shortVersionString="([^"]+)""#),
               version.compare(currentVersion, options: .numeric) == .orderedDescending {
                return .updateAvailable(version: version, downloadURL: feedURL)
            }
            return .upToDate(current: currentVersion)
        } catch {
            return .unavailable(reason: error.localizedDescription)
        }
    }

    private func extractFirstMatch(in text: String, pattern: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let range = Range(match.range(at: 1), in: text) else { return nil }
        return String(text[range])
    }
}
