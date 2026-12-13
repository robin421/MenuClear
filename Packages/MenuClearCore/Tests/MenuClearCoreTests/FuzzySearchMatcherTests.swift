import Testing
@testable import MenuClearCore

@Suite("FuzzySearchMatcher")
struct FuzzySearchMatcherTests {

    private let sampleItems: [MenuBarItemDescriptor] = [
        MenuBarItemDescriptor(id: "vscode", pid: 10, bundleIdentifier: "com.microsoft.VSCode", appName: "Visual Studio Code", zone: .hidden),
        MenuBarItemDescriptor(id: "wechat", pid: 11, bundleIdentifier: "com.tencent.xinWeChat", appName: "微信", itemTitle: "WeChat", zone: .visible),
        MenuBarItemDescriptor(id: "wifi", pid: 12, bundleIdentifier: "com.apple.controlcenter", appName: "コントロールセンター", itemTitle: "ワイファイ", axIdentifier: "com.apple.menuextra.wifi", zone: .hidden, isSystemItem: true),
        MenuBarItemDescriptor(id: "kakao", pid: 13, bundleIdentifier: "com.kakao.KakaoTalkMac", appName: "카카오톡", itemTitle: "KakaoTalk", zone: .hidden),
        MenuBarItemDescriptor(id: "battery", pid: 14, bundleIdentifier: "com.apple.controlcenter", appName: "배터리", itemTitle: "94%", axIdentifier: "com.apple.menuextra.battery", zone: .hidden, isSystemItem: true),
        MenuBarItemDescriptor(id: "surge", pid: 15, bundleIdentifier: "com.nssurge.surge-mac", appName: "Surge", itemTitle: "Proxy", zone: .hidden, customAlias: "梯子"),
        MenuBarItemDescriptor(id: "dropbox", pid: 16, bundleIdentifier: "com.getdropbox.dropbox", appName: "Dropbox", zone: .alwaysHidden)
    ]

    @Test func testEnglishAcronymAndPrefixRanking() {
        let matcher = FuzzySearchMatcher()
        let results = matcher.rank(items: sampleItems, query: "vsc", recentIDs: [])
        #expect(results.first?.item.id == "vscode")
    }

    @Test func testChinesePinyinFullAndInitials() {
        let matcher = FuzzySearchMatcher()
        let byInitials = matcher.rank(items: sampleItems, query: "wx", recentIDs: [])
        #expect(byInitials.first?.item.id == "wechat")

        let byFull = matcher.rank(items: sampleItems, query: "weixin", recentIDs: [])
        #expect(byFull.first?.item.id == "wechat")
    }

    @Test func testJapaneseHiraganaKatakanaHalfwidthAndRomaji() {
        let matcher = FuzzySearchMatcher()
        #expect(matcher.rank(items: sampleItems, query: "わいふぁい", recentIDs: []).first?.item.id == "wifi")
        #expect(matcher.rank(items: sampleItems, query: "ﾜｲﾌｧｲ", recentIDs: []).first?.item.id == "wifi")
        #expect(matcher.rank(items: sampleItems, query: "waifai", recentIDs: []).first?.item.id == "wifi")
    }

    @Test func testKoreanChosungAndSyllableMatch() {
        let matcher = FuzzySearchMatcher()
        #expect(FuzzySearchMatcher.koreanChosung(of: "카카오톡") == "ㅋㅋㅇㅌ")
        #expect(matcher.rank(items: sampleItems, query: "ㅋㅌ", recentIDs: []).first?.item.id == "kakao")
        #expect(matcher.rank(items: sampleItems, query: "ㅋㅋㅇ", recentIDs: []).first?.item.id == "kakao")
        #expect(matcher.rank(items: sampleItems, query: "ㅂㅌㄹ", recentIDs: []).first?.item.id == "battery")
    }

    @Test func testCustomAliasOutranksSubstring() {
        let matcher = FuzzySearchMatcher()
        let results = matcher.rank(items: sampleItems, query: "梯子", recentIDs: [])
        #expect(results.first?.item.id == "surge")
        #expect((results.first?.score ?? 0) >= 100)
    }

    // Review Focus #4: Mixed-script, regex punctuation, and whitespace-only queries never crash
    @Test func testMixedCJKPunctuationAndWhitespaceQueries() {
        let matcher = FuzzySearchMatcher()

        // Blank/whitespace returns up to 3 recent items first, followed by hidden items
        let blank = matcher.rank(items: sampleItems, query: "   \t\n ", recentIDs: ["surge", "kakao"])
        #expect(blank.count == sampleItems.count)
        #expect(blank[0].item.id == "surge")
        #expect(blank[1].item.id == "kakao")
        #expect(blank[2].item.zone == .hidden)

        // Adverse regex metacharacters must never crash
        let punctuated = matcher.rank(items: sampleItems, query: "[vpn]*(a)+?", recentIDs: [])
        #expect(punctuated.isEmpty)
    }
}
