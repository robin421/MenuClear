import Foundation

/// Update checker supporting both GitHub Releases API JSON and Sparkle 2 appcast XML feeds.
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
        request.setValue("MenuClear/\(currentVersion)", forHTTPHeaderField: "User-Agent")
        if feedURL.host == "api.github.com" {
            request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        }

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                return .unavailable(reason: "Update server unreachable")
            }

            // 1. GitHub Releases API JSON (/releases/latest or /releases)
            if let githubResult = parseGitHubReleaseJSON(data: data, currentVersion: currentVersion) {
                return githubResult
            }

            // 2. Sparkle Appcast XML fallback
            if let xml = String(data: data, encoding: .utf8),
               let version = extractFirstMatch(in: xml, pattern: #"sparkle:shortVersionString="([^"]+)""#) {
                if isNewerVersion(version, than: currentVersion) {
                    return .updateAvailable(version: version, downloadURL: feedURL)
                }
                return .upToDate(current: currentVersion)
            }

            return .upToDate(current: currentVersion)
        } catch {
            return .unavailable(reason: error.localizedDescription)
        }
    }

    private func parseGitHubReleaseJSON(data: Data, currentVersion: String) -> UpdateCheckResult? {
        guard let json = try? JSONSerialization.jsonObject(with: data) else { return nil }
        let releaseDict: [String: Any]?
        if let single = json as? [String: Any], single["tag_name"] != nil {
            releaseDict = single
        } else if let list = json as? [[String: Any]] {
            releaseDict = list.first(where: { ($0["draft"] as? Bool) != true })
        } else {
            return nil
        }

        guard let tag = releaseDict?["tag_name"] as? String else { return nil }
        let normalizedTag = tag.hasPrefix("v") ? String(tag.dropFirst()) : tag
        let htmlURL = (releaseDict?["html_url"] as? String).flatMap(URL.init(string:))

        if isNewerVersion(normalizedTag, than: currentVersion) {
            return .updateAvailable(version: normalizedTag, downloadURL: htmlURL)
        }
        return .upToDate(current: currentVersion)
    }

    private func isNewerVersion(_ candidate: String, than current: String) -> Bool {
        let cleanCandidate = candidate.split(separator: "-").first.map(String.init) ?? candidate
        let cleanCurrent = current.split(separator: "-").first.map(String.init) ?? current
        let coreCmp = cleanCandidate.compare(cleanCurrent, options: .numeric)
        if coreCmp != .orderedSame {
            return coreCmp == .orderedDescending
        }
        // Stable release (no prerelease suffix) outranks beta suffix of same version
        let candidateIsPre = candidate.contains("-")
        let currentIsPre = current.contains("-")
        if !candidateIsPre && currentIsPre { return true }
        if candidateIsPre && !currentIsPre { return false }
        return candidate.compare(current, options: .numeric) == .orderedDescending
    }

    private func extractFirstMatch(in text: String, pattern: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let range = Range(match.range(at: 1), in: text) else { return nil }
        return String(text[range])
    }
}
