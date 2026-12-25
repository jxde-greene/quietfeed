import XCTest
@testable import Quietfeed

final class RedirectTests: XCTestCase {
    private func go(_ site: String, _ url: String, from: String? = nil) -> String? {
        SiteRules.shared.redirect(siteID: site, url: URL(string: url)!, from: from.flatMap(URL.init))?.absoluteString
    }
    private let ig = "https://www.instagram.com"
    private let yt = "https://m.youtube.com"

    func testInstagramReelsFeedIsBlocked() {
        XCTAssertEqual(go("instagram", ig + "/reels/"), ig + "/")
        XCTAssertEqual(go("instagram", ig + "/reels"), ig + "/")
        XCTAssertEqual(go("instagram", ig + "/reels/audio/123456/"), ig + "/")
    }

    func testSingleReelOpens() {
        XCTAssertNil(go("instagram", ig + "/reel/DhNspMByB-v/"))
        XCTAssertNil(go("instagram", ig + "/reels/DhNspMByB-v/", from: ig + "/direct/t/1/"))
        XCTAssertNil(go("instagram", ig + "/someone/reel/DhNspMByB-v/", from: ig + "/someone/"))
    }

    func testReelAndReelsWithSameIDNeverRedirect() {
        XCTAssertNil(go("instagram", ig + "/reels/DhNspMByB-v/", from: ig + "/reel/DhNspMByB-v/"))
        XCTAssertNil(go("instagram", ig + "/reel/DhNspMByB-v/?x=1", from: ig + "/reels/DhNspMByB-v/"))
    }

    func testMovingFromOneReelToAnotherIsBlocked() {
        XCTAssertEqual(go("instagram", ig + "/reels/AAAAAAA/", from: ig + "/reel/BBBBBBB/"), ig + "/")
    }

    func testInstagramPagesToKeep() {
        for path in ["/", "/explore/", "/explore/search/", "/direct/inbox/", "/p/DhNspMByB-v/", "/someone/", "/someone/reels/", "/accounts/login/"] {
            XCTAssertNil(go("instagram", ig + path), path)
        }
    }

    func testShortsBecomeNormalVideos() {
        XCTAssertEqual(go("youtube", yt + "/shorts/wkLjwXkvDdE"), yt + "/watch?v=wkLjwXkvDdE")
        XCTAssertEqual(go("youtube", yt + "/shorts/wkLjwXkvDdE?feature=share"), yt + "/watch?v=wkLjwXkvDdE")
        XCTAssertEqual(go("youtube", yt + "/shorts/"), yt + "/")
        XCTAssertNil(go("youtube", yt + "/watch?v=wkLjwXkvDdE"))
        XCTAssertNil(go("youtube", yt + "/feed/subscriptions"))
        XCTAssertNil(go("youtube", yt + "/results?search_query=shorts"))
    }

    func testARedirectNeverLeadsToAnother() {
        for (site, url) in [("instagram", ig + "/reels/"), ("youtube", yt + "/shorts/wkLjwXkvDdE"), ("youtube", yt + "/shorts/")] {
            let target = go(site, url)!
            XCTAssertNil(go(site, target, from: url), url)
        }
    }

    func testBrokenSitesFileAllowsEverything() {
        let broken = SiteRules(source: "var QFSites = (function () { oops")
        XCTAssertNil(broken.redirect(siteID: "instagram", url: URL(string: ig + "/reels/")!, from: nil))
    }
}

final class NavigationPolicyTests: XCTestCase {
    private func decide(_ site: String, _ url: String, from: String? = nil, main: Bool = true) -> NavigationPolicy.Decision {
        NavigationPolicy(site: Site.builtIn.first { $0.id == site }!)
            .decide(url: URL(string: url)!, from: from.flatMap(URL.init), isMainFrame: main)
    }

    func testAppLinksAreCancelled() {
        for url in ["instagram://user?username=a", "vnd.youtube://watch?v=1", "reddit://r/all", "itms-apps://x",
                    "https://applink.instagram.com/reels/", "https://reddit.onelink.me/MRHZ", "https://apps.apple.com/app/id1"] {
            XCTAssertEqual(decide("instagram", url), .cancel, url)
        }
    }

    func testUnrelatedSitesOpenOutside() {
        let url = "https://example.com/story"
        XCTAssertEqual(decide("reddit", url, from: "https://www.reddit.com/r/news/"), .openOutside(URL(string: url)!))
        XCTAssertEqual(decide("reddit", "https://notreddit.com/"), .openOutside(URL(string: "https://notreddit.com/")!))
    }

    func testLoginPagesStayInside() {
        XCTAssertEqual(decide("youtube", "https://accounts.google.com/signin"), .allow)
        XCTAssertEqual(decide("instagram", "https://www.facebook.com/login.php?next=x"), .allow)
        XCTAssertEqual(decide("reddit", "https://sso.example.com/", from: "https://accounts.google.com/x"), .allow)
        XCTAssertEqual(decide("instagram", "https://www.facebook.com/somepage"),
                       .openOutside(URL(string: "https://www.facebook.com/somepage")!))
    }

    func testRulesApplyBeforeLoading() {
        XCTAssertEqual(decide("instagram", "https://www.instagram.com/reels/"), .load(URL(string: "https://www.instagram.com/")!))
        XCTAssertEqual(decide("youtube", "https://www.youtube.com/shorts/abcdefg"), .load(URL(string: "https://www.youtube.com/watch?v=abcdefg")!))
    }

    func testFramesAreLeftAlone() {
        XCTAssertEqual(decide("reddit", "https://www.redditmedia.com/embed", main: false), .allow)
    }

    func testQuietfeedLinks() {
        XCTAssertEqual(Site.id(fromLink: URL(string: "quietfeed://open/instagram")!), "instagram")
        XCTAssertEqual(Site.id(fromLink: URL(string: "QUIETFEED://open/YouTube/")!), "youtube")
        XCTAssertNil(Site.id(fromLink: URL(string: "quietfeed://open/nope")!))
        XCTAssertNil(Site.id(fromLink: URL(string: "quietfeed://other/instagram")!))
    }
}

final class BudgetTests: XCTestCase {
    private let limits = Limits(screens: 12, videos: 5, breakLength: 1800)
    private let start = Date(timeIntervalSince1970: 1_000_000)
    private func minutes(_ m: Double) -> Date { start.addingTimeInterval(m * 60) }

    func testScrollLimit() {
        var b = Budget()
        b.open(at: start, limits: limits)
        b.add(screens: 11.9, at: start, limits: limits)
        XCTAssertFalse(b.isUsedUp(limits))
        b.add(screens: 0.1, at: start, limits: limits)
        XCTAssertTrue(b.isUsedUp(limits))
    }

    func testNegativeDistanceNeverRefunds() {
        var b = Budget(screens: 5)
        b.add(screens: -3, at: start, limits: limits)
        XCTAssertEqual(b.screens, 5)
    }

    func testZeroTurnsScrollLimitOff() {
        let off = Limits(screens: 0, videos: 5, breakLength: 1800)
        XCTAssertFalse(Budget(screens: 500).isUsedUp(off))
    }

    func testFiveVideosAllowedSixthIsNot() {
        XCTAssertFalse(Budget(videos: 5).isUsedUp(limits))
        XCTAssertTrue(Budget(videos: 6).isUsedUp(limits))
    }

    func testShortAbsenceKeepsBudgetAndBreakResetsIt() {
        var b = Budget()
        b.open(at: start, limits: limits)
        b.add(screens: 6, at: minutes(1), limits: limits)
        b.markUsed(at: minutes(2), limits: limits)
        b.open(at: minutes(31), limits: limits)
        XCTAssertEqual(b.screens, 6)
        b.markUsed(at: minutes(31), limits: limits)
        b.open(at: minutes(61), limits: limits)
        XCTAssertEqual(b.screens, 0)
    }

    func testCheckingBackEarlyDoesNotRestartTheBreak() {
        var b = Budget()
        b.open(at: start, limits: limits)
        b.add(screens: 12, at: start, limits: limits)
        b.open(at: minutes(20), limits: limits)
        b.markUsed(at: minutes(21), limits: limits)
        XCTAssertTrue(b.isUsedUp(limits))
        b.open(at: minutes(30), limits: limits)
        XCTAssertFalse(b.isUsedUp(limits))
    }

    func testBudgetsArePerSiteAndSurviveRelaunch() {
        let store = UserDefaults(suiteName: "BudgetTests")!
        store.removePersistentDomain(forName: "BudgetTests")
        let settings = AppSettings(store: store)
        let keeper = BudgetKeeper(settings: settings, store: store)
        keeper.open("instagram")
        keeper.add("instagram", screens: 12)
        let relaunched = BudgetKeeper(settings: AppSettings(store: store), store: store)
        XCTAssertTrue(relaunched.isUsedUp("instagram"))
        XCTAssertFalse(relaunched.isUsedUp("youtube"))
    }
}

final class SettingsTests: XCTestCase {
    func testDefaultsAndSaving() {
        let store = UserDefaults(suiteName: "SettingsTests")!
        store.removePersistentDomain(forName: "SettingsTests")
        let first = AppSettings(store: store)
        XCTAssertTrue(first.hidesHome(for: "reddit"))
        XCTAssertEqual([first.scrollLimit, first.videoLimit, first.breakMinutes], [12, 5, 30])
        first.scrollLimit = 0
        first.hideHomeOverrides["reddit"] = false
        let second = AppSettings(store: store)
        XCTAssertEqual(second.scrollLimit, 0)
        XCTAssertFalse(second.hidesHome(for: "reddit"))
        XCTAssertTrue(second.hidesHome(for: "youtube"))
    }
}

final class WebStoreTests: XCTestCase {
    func testKeepsOnlyTheThreeMostRecent() {
        let store = UserDefaults(suiteName: "WebStoreTests")!
        let settings = AppSettings(store: store)
        let web = WebStore(settings: settings, budgets: BudgetKeeper(settings: settings, store: store))
        let sites = ["a", "b", "c", "d"].map {
            Site(id: $0, name: $0, url: URL(string: "about:blank")!, domains: [], symbol: "globe")
        }
        weak var dropped: WebController?
        autoreleasepool {
            let a = web.controller(for: sites[0])
            _ = web.controller(for: sites[1])
            dropped = web.recent.first
            _ = web.controller(for: sites[2])
            XCTAssertTrue(web.controller(for: sites[0]) === a, "a recent site is reused")
            _ = web.controller(for: sites[3])
        }
        XCTAssertEqual(web.recent.map(\.site.id), ["d", "a", "c"])
        XCTAssertNil(dropped, "the oldest web view is freed")
    }
}
