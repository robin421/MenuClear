import CoreFoundation
import Foundation

public struct SearchRankedItem: Equatable, Sendable {
    public let item: MenuBarItemDescriptor
    public let score: Int

    public init(item: MenuBarItemDescriptor, score: Int) {
        self.item = item
        self.score = score
    }
}

public struct FuzzySearchMatcher: Sendable {
    private static let chosungTable: [Character] = [
        "ㄱ", "ㄲ", "ㄴ", "ㄷ", "ㄸ", "ㄹ", "ㅁ", "ㅂ", "ㅃ",
        "ㅅ", "ㅆ", "ㅇ", "ㅈ", "ㅉ", "ㅊ", "ㅋ", "ㅌ", "ㅍ", "ㅎ"
    ]

    public init() {}

    public func rank(
        items: [MenuBarItemDescriptor],
        query rawQuery: String,
        recentIDs: [String]
    ) -> [SearchRankedItem] {
        let trimmed = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        let recentRank: [String: Int] = Dictionary(
            uniqueKeysWithValues: recentIDs.prefix(3).enumerated().map { ($0.element, 3 - $0.offset) }
        )

        if trimmed.isEmpty {
            return items
                .map { item -> SearchRankedItem in
                    let recentBonus = (recentRank[item.id] ?? 0) * 100
                    let zoneBonus: Int
                    switch item.zone {
                    case .hidden: zoneBonus = 30
                    case .visible: zoneBonus = 20
                    case .alwaysHidden: zoneBonus = 10
                    case .privacySafe, .unknown: zoneBonus = 5
                    }
                    return SearchRankedItem(item: item, score: recentBonus + zoneBonus)
                }
                .sorted { lhs, rhs in
                    if lhs.score != rhs.score { return lhs.score > rhs.score }
                    return lhs.item.appName.localizedCaseInsensitiveCompare(rhs.item.appName) == .orderedAscending
                }
        }

        let normQuery = Self.normalizeBase(trimmed)
        let hiraQuery = Self.toHiragana(normQuery)
        let latinQuery = Self.toCompactLatin(normQuery)
        let chosungQuery = Self.koreanChosung(of: normQuery)

        var scored: [SearchRankedItem] = []
        scored.reserveCapacity(items.count)

        for item in items {
            let baseScore = scoreItem(
                item,
                normQuery: normQuery,
                hiraQuery: hiraQuery,
                latinQuery: latinQuery,
                chosungQuery: chosungQuery
            )
            guard baseScore > 0 else { continue }
            let recentBoost = (recentRank[item.id] ?? 0) * 6
            let zoneBoost = item.zone == .hidden ? 4 : 0
            scored.append(SearchRankedItem(item: item, score: baseScore + recentBoost + zoneBoost))
        }

        return scored.sorted { lhs, rhs in
            if lhs.score != rhs.score { return lhs.score > rhs.score }
            return lhs.item.appName.localizedCaseInsensitiveCompare(rhs.item.appName) == .orderedAscending
        }
    }

    private func scoreItem(
        _ item: MenuBarItemDescriptor,
        normQuery: String,
        hiraQuery: String,
        latinQuery: String,
        chosungQuery: String
    ) -> Int {
        var best = 0

        // 1. Custom alias (highest priority)
        if let alias = item.customAlias?.trimmingCharacters(in: .whitespacesAndNewlines), !alias.isEmpty {
            let normAlias = Self.normalizeBase(alias)
            if normAlias == normQuery {
                best = max(best, 140)
            } else if normAlias.hasPrefix(normQuery) {
                best = max(best, 120)
            } else if normAlias.contains(normQuery) || Self.toHiragana(normAlias).contains(hiraQuery) {
                best = max(best, 105)
            }
        }

        let fields = [item.appName, item.itemTitle ?? "", item.axIdentifier ?? ""]
            .filter { !$0.isEmpty }

        for (idx, field) in fields.enumerated() {
            let fieldPenalty = idx == 0 ? 0 : 8
            let normField = Self.normalizeBase(field)
            let hiraField = Self.toHiragana(normField)

            // 2. Direct & Kana-folded matching (EN / ZH / JA Hiragana & Katakana / KO syllables)
            if normField == normQuery || hiraField == hiraQuery {
                best = max(best, 100 - fieldPenalty)
            } else if normField.hasPrefix(normQuery) || hiraField.hasPrefix(hiraQuery) {
                best = max(best, 90 - fieldPenalty)
            } else if normField.contains(normQuery) || hiraField.contains(hiraQuery) {
                best = max(best, 75 - fieldPenalty)
            }

            // 3. Korean Chosung (초성) matching (prefix or subsequence, e.g. ㅋㅌ -> ㅋㅋㅇㅌ)
            if !chosungQuery.isEmpty && Self.containsKoreanJamo(normQuery) {
                let fieldChosung = Self.koreanChosung(of: normField)
                if !fieldChosung.isEmpty {
                    if fieldChosung == chosungQuery {
                        best = max(best, 94 - fieldPenalty)
                    } else if fieldChosung.hasPrefix(chosungQuery) {
                        best = max(best, 86 - fieldPenalty)
                    } else if Self.isSubsequence(chosungQuery, of: fieldChosung) {
                        best = max(best, 72 - fieldPenalty)
                    }
                }
            }

            // 4. Latin / Pinyin / Romaji / Acronym matching (when query has ASCII letters/digits)
            if !latinQuery.isEmpty && normQuery.unicodeScalars.allSatisfy({ $0.isASCII && ($0.properties.isAlphabetic || CharacterSet.decimalDigits.contains($0)) }) {
                let spacedLatin = Self.toSpacedLatin(field)
                let compactLatin = spacedLatin.replacingOccurrences(of: " ", with: "")
                let initials = Self.wordInitials(of: spacedLatin)

                if initials == latinQuery {
                    best = max(best, 92 - fieldPenalty)
                } else if initials.hasPrefix(latinQuery) {
                    best = max(best, 84 - fieldPenalty)
                } else if compactLatin.hasPrefix(latinQuery) {
                    best = max(best, 82 - fieldPenalty)
                } else if compactLatin.contains(latinQuery) {
                    best = max(best, 68 - fieldPenalty)
                } else if Self.isSubsequence(latinQuery, of: initials) {
                    best = max(best, 62 - fieldPenalty)
                }
            }
        }

        return best
    }

    public static func koreanChosung(of text: String) -> String {
        var result = String()
        result.reserveCapacity(text.count)
        for scalar in text.unicodeScalars {
            let v = scalar.value
            if v >= 0xAC00 && v <= 0xD7A3 {
                let index = Int((v - 0xAC00) / 588)
                result.append(chosungTable[index])
            } else if v >= 0x3131 && v <= 0x314E {
                result.unicodeScalars.append(scalar)
            }
        }
        return result
    }

    private static func containsKoreanJamo(_ text: String) -> Bool {
        text.unicodeScalars.contains { $0.value >= 0x3131 && $0.value <= 0x314E }
    }

    private static func normalizeBase(_ text: String) -> String {
        let mutable = NSMutableString(string: text) as CFMutableString
        CFStringTransform(mutable, nil, kCFStringTransformFullwidthHalfwidth, false)
        return (mutable as String).lowercased()
    }

    private static func toHiragana(_ text: String) -> String {
        let mutable = NSMutableString(string: text) as CFMutableString
        // Convert halfwidth katakana -> fullwidth first, then Katakana -> Hiragana
        CFStringTransform(mutable, nil, kCFStringTransformFullwidthHalfwidth, true)
        CFStringTransform(mutable, nil, kCFStringTransformHiraganaKatakana, true)
        return (mutable as String).lowercased()
    }

    private static func toSpacedLatin(_ text: String) -> String {
        let mutable = NSMutableString(string: text) as CFMutableString
        CFStringTransform(mutable, nil, kCFStringTransformToLatin, false)
        CFStringTransform(mutable, nil, kCFStringTransformStripDiacritics, false)
        let raw = (mutable as String).lowercased()
        // Split camelCase and non-alphanumeric separators into single spaces
        var out = String()
        out.reserveCapacity(raw.count + 4)
        for ch in raw {
            if ch.isLetter || ch.isNumber {
                out.append(ch)
            } else if !out.isEmpty && out.last != " " {
                out.append(" ")
            }
        }
        return out.trimmingCharacters(in: .whitespaces)
    }

    private static func toCompactLatin(_ text: String) -> String {
        toSpacedLatin(text).replacingOccurrences(of: " ", with: "")
    }

    private static func wordInitials(of spacedText: String) -> String {
        spacedText
            .split(separator: " ")
            .compactMap(\.first)
            .map(String.init)
            .joined()
    }

    private static func isSubsequence(_ needle: String, of haystack: String) -> Bool {
        guard !needle.isEmpty else { return false }
        var nIdx = needle.startIndex
        for ch in haystack {
            if ch == needle[nIdx] {
                nIdx = needle.index(after: nIdx)
                if nIdx == needle.endIndex {
                    return true
                }
            }
        }
        return false
    }
}
