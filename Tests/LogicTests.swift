import XCTest
@testable import Quietfeed

final class RedirectTests: XCTestCase {
    private func go(_ site: String, _ url: String, from: String? = nil, hideHome: Bool = true) -> String? {
        SiteRules.shared.redirect(siteID: site, url: URL(string: url)!, from: from.flatMap(URL.init), hideHome: hideHome)?.absoluteString
    }
    private let ig = "https://www.instagram.com"
    private let igFront = "https://www.instagram.com/?variant=following"
    private let yt = "https://m.youtube.com"
    private let fb = "https://www.facebook.com"
    private let li = "https://www.linkedin.com"

    // MARK: Instagram

    func testInstagramHomeBecomesFollowing() {
        XCTAssertEqual(go("instagram", ig + "/"), igFront)
        XCTAssertEqual(go("instagram", ig + "/", from: ig + "/direct/inbox/"), igFront)
        XCTAssertNil(go("instagram", igFront))
        XCTAssertNil(go("instagram", ig + "/", hideHome: false), "Settings can show the normal feed")
    }

    func testInstagramDroppingFollowingDoesNotLoop() {
        XCTAssertNil(go("instagram", ig + "/", from: igFront))
    }

    func testInstagramReelsStoriesAndExploreAreBlocked() {
        for path in ["/reels/", "/reels", "/reels/audio/123456/", "/stories/someone/123/", "/explore/", "/explore/search/", "/popular/cats/"] {
            XCTAssertEqual(go("instagram", ig + path), igFront, path)
        }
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
        XCTAssertEqual(go("instagram", ig + "/reels/AAAAAAA/", from: ig + "/reel/BBBBBBB/"), igFront)
    }

    func testInstagramPagesToKeep() {
        for path in ["/direct/inbox/", "/direct/t/1/", "/p/DhNspMByB-v/", "/someone/", "/create/select/", "/accounts/login/"] {
            XCTAssertNil(go("instagram", ig + path), path)
        }
    }

    // MARK: Facebook and LinkedIn

    func testMarketplaceWorksFully() {
        for path in ["/marketplace/", "/marketplace/item/123/", "/marketplace/richmond/search/?query=desk", "/marketplace/category/vehicles/",
                     "/marketplace/create/item", "/marketplace/you/selling", "/marketplace/profile/123/", "/marketplace/inbox/",
                     "/commerce/listing/123/", "/messages/t/123/", "/photo.php?fbid=1", "/search/?q=desk", "/login/", "/login.php?next=x",
                     "/checkpoint/1/", "/share/abc/", "/?next=https%3A%2F%2Fwww.facebook.com%2Fmarketplace%2F"] {
            XCTAssertNil(go("facebook", fb + path), path)
        }
    }

    func testTheRestOfFacebookIsBlocked() {
        for path in ["/", "/?sk=h_chr", "/home.php", "/watch/", "/reel/123", "/reels/", "/stories/1/", "/groups/feed/", "/friends/", "/notifications/"] {
            XCTAssertEqual(go("facebook", fb + path), fb + "/marketplace/", path)
        }
    }

    func testLinkedInOpensOnlyGamesAndSignIn() {
        for path in ["/games/", "/games/queens/", "/games/zip/results/", "/login", "/uas/login", "/checkpoint/lg/login-submit"] {
            XCTAssertNil(go("linkedin", li + path), path)
        }
        for path in ["/", "/feed/", "/jobs/", "/messaging/", "/in/someone/", "/notifications/", "/gamesroom"] {
            XCTAssertEqual(go("linkedin", li + path), li + "/games/", path)
        }
    }

    // MARK: YouTube

    func testShortsBecomeNormalVideos() {
        XCTAssertEqual(go("youtube", yt + "/shorts/wkLjwXkvDdE"), yt + "/watch?v=wkLjwXkvDdE")
        XCTAssertEqual(go("youtube", yt + "/shorts/wkLjwXkvDdE?feature=share"), yt + "/watch?v=wkLjwXkvDdE")
        XCTAssertEqual(go("youtube", yt + "/shorts/"), yt + "/")
        XCTAssertNil(go("youtube", yt + "/watch?v=wkLjwXkvDdE"))
        XCTAssertNil(go("youtube", yt + "/feed/subscriptions"))
        XCTAssertNil(go("youtube", yt + "/results?search_query=shorts"))
    }

    // MARK: Every site

    func testARedirectNeverLeadsToAnother() {
        for (site, url) in [("instagram", ig + "/"), ("instagram", ig + "/reels/"), ("facebook", fb + "/"), ("linkedin", li + "/feed/"),
                            ("youtube", yt + "/shorts/wkLjwXkvDdE"), ("youtube", yt + "/shorts/")] {
            let target = go(site, url)!
            XCTAssertNil(go(site, target, from: url), url)
        }
    }

    func testEverySiteHasRulesAndItsStartPageSettles() {
        for site in Site.builtIn {
            let first = go(site.id, site.url.absoluteString) ?? site.url.absoluteString
            XCTAssertNil(go(site.id, first), site.id)
        }
    }

    func testNSFWAddressesAndSearchesAreBlocked() {
        let rd = "https://www.reddit.com"
        for path in ["/r/nsfw/", "/r/GoneWild/", "/r/RealNSFWstuff/comments/1/x/", "/search/?q=nude+photos", "/search/?q=sexy%20pics", "/r/pics/comments/1/totally_naked/"] {
            XCTAssertEqual(go("reddit", rd + path), rd + "/", path)
        }
        XCTAssertEqual(go("youtube", yt + "/results?search_query=xxx"), yt + "/")
        XCTAssertEqual(go("facebook", fb + "/marketplace/search/?query=lingerie"), fb + "/marketplace/")
    }

    func testOrdinaryWordsAreNotMistakenForNSFW() {
        for path in ["/r/Essex/", "/r/Milford/", "/search/?q=sextant", "/r/MultipleSclerosis/comments/1/sclerotic/", "/search/?q=ford+escort", "/r/analog/"] {
            XCTAssertNil(go("reddit", "https://www.reddit.com" + path), path)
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
        XCTAssertEqual(decide("instagram", url, from: "https://www.instagram.com/direct/inbox/"), .openOutside(URL(string: url)!))
        XCTAssertEqual(decide("instagram", "https://notinstagram.com/"), .openOutside(URL(string: "https://notinstagram.com/")!))
    }

    func testNSFWLinksDoNotOpenAnywhere() {
        for url in ["https://www.pornhub.com/", "https://onlyfans.com/someone", "https://example.com/nude-gallery"] {
            XCTAssertEqual(decide("instagram", url, from: "https://www.instagram.com/direct/inbox/"), .cancel, url)
        }
    }

    func testLoginPagesStayInside() {
        XCTAssertEqual(decide("instagram", "https://accounts.google.com/signin"), .allow)
        XCTAssertEqual(decide("instagram", "https://www.facebook.com/login.php?next=x"), .allow)
        XCTAssertEqual(decide("instagram", "https://sso.example.com/", from: "https://accounts.google.com/x"), .allow)
        XCTAssertEqual(decide("instagram", "https://www.facebook.com/somepage"),
                       .openOutside(URL(string: "https://www.facebook.com/somepage")!))
    }

    func testRulesApplyBeforeLoading() {
        XCTAssertEqual(decide("instagram", "https://www.instagram.com/reels/"), .load(URL(string: "https://www.instagram.com/?variant=following")!))
        XCTAssertEqual(decide("facebook", "https://www.messenger.com/t/123/"), .allow)
        XCTAssertEqual(decide("linkedin", "https://www.linkedin.com/feed/"), .load(URL(string: "https://www.linkedin.com/games/")!))
    }

    func testFramesAreLeftAlone() {
        XCTAssertEqual(decide("instagram", "https://www.example.com/embed", main: false), .allow)
    }

    func testQuietfeedLinks() {
        XCTAssertEqual(Site.id(fromLink: URL(string: "quietfeed://open/instagram")!), "instagram")
        XCTAssertEqual(Site.id(fromLink: URL(string: "quietfeed://open/linkedin")!), "linkedin")
        XCTAssertEqual(Site.id(fromLink: URL(string: "QUIETFEED://open/Facebook/")!), "facebook")
        XCTAssertEqual(Site.builtIn.map(\.id), ["instagram", "facebook", "linkedin"])
        XCTAssertNil(Site.id(fromLink: URL(string: "quietfeed://open/nope")!))
        XCTAssertNil(Site.id(fromLink: URL(string: "quietfeed://other/instagram")!))
    }
}

final class SettingsTests: XCTestCase {
    func testDefaultsAndSaving() {
        let store = UserDefaults(suiteName: "SettingsTests")!
        store.removePersistentDomain(forName: "SettingsTests")
        let first = AppSettings(store: store)
        XCTAssertTrue(first.hidesHome(for: "reddit"))
        first.hideHomeOverrides["reddit"] = false
        let second = AppSettings(store: store)
        XCTAssertFalse(second.hidesHome(for: "reddit"))
        XCTAssertTrue(second.hidesHome(for: "youtube"))
    }
}

final class WebStoreTests: XCTestCase {
    func testKeepsOnlyTheThreeMostRecent() {
        let store = UserDefaults(suiteName: "WebStoreTests")!
        let settings = AppSettings(store: store)
        let web = WebStore(settings: settings)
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
