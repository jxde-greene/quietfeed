import WebKit
import XCTest
@testable import Quietfeed

/// Runs universal.js and sites.js inside a real web view on small test pages.
/// Nothing is fetched from the internet: other page loads are recorded and stopped.
final class PageTests: XCTestCase, WKNavigationDelegate {
    private var web: WKWebView!
    private var loaded: XCTestExpectation?
    private var requested: [String] = []
    private var firstLoad = true

    private func open(_ html: String, at url: String, site: String, hideHome: Bool = true) {
        let config = WKWebViewConfiguration()
        WebController.scripts(siteID: site, hideHome: hideHome)
            .forEach(config.userContentController.addUserScript)
        web = WKWebView(frame: CGRect(x: 0, y: 0, width: 390, height: 800), configuration: config)
        web.navigationDelegate = self
        web.scrollView.contentInsetAdjustmentBehavior = .never // or the notch makes the page shorter
        let window = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first?.windows.first
        window?.addSubview(web)
        loaded = expectation(description: "loaded")
        web.loadHTMLString("<!doctype html><meta name=viewport content='width=device-width'><body style='margin:0'>" + html,
                           baseURL: URL(string: url)!)
        wait(for: [loaded!], timeout: 120) // the first page can be slow on a cold simulator
    }

    override func setUp() { continueAfterFailure = false }

    override func tearDown() {
        web?.removeFromSuperview()
        web = nil
    }

    func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if firstLoad { firstLoad = false; return decisionHandler(.allow) }
        requested.append(a.request.url?.absoluteString ?? "")
        decisionHandler(.cancel)
    }
    func webView(_ w: WKWebView, didFinish n: WKNavigation!) { loaded?.fulfill() }

    private func pause(_ seconds: Double) {
        RunLoop.current.run(until: Date().addingTimeInterval(seconds))
    }

    /// Runs code as the page itself would.
    @discardableResult
    private func js(_ code: String, in world: WKContentWorld = .page) -> Any? {
        var out: Any?
        let done = expectation(description: "js")
        web.evaluateJavaScript(code, in: nil, in: world) { result in
            switch result {
            case .success(let value): out = value
            case .failure(let error): XCTFail("\(error)")
            }
            done.fulfill()
        }
        wait(for: [done], timeout: 30)
        return out
    }

    private let tall = "<div style='height:20000px'></div>"

    func testNoticesAddressChangesWithoutReload() {
        open("hi", at: "https://www.instagram.com/direct/inbox/", site: "instagram")
        js("history.pushState({}, '', '/reels/'); true")
        pause(0.8)
        XCTAssertEqual(requested, ["https://www.instagram.com/?variant=following"])
    }

    func testSameReelUnderBothAddressesDoesNotLoop() {
        open("hi", at: "https://www.instagram.com/reel/DhNspMByB-v/", site: "instagram")
        js("history.replaceState({}, '', '/reels/DhNspMByB-v/'); true")
        pause(0.8)
        XCTAssertEqual(requested, [])
        js("history.pushState({}, '', '/reels/AAAAAAAAAAA/'); true")
        pause(0.8)
        XCTAssertEqual(requested, ["https://www.instagram.com/?variant=following"])
    }

    func testSharedReelIgnoresSwipesButPanelsStillScroll() {
        open("""
        <video style='position:fixed;top:0;left:0;width:390px;height:100vh'></video>
        <div id=over style='position:fixed;top:0;left:0;width:390px;height:100px'></div>
        <div id=panel style='position:fixed;bottom:0;width:390px;height:200px;overflow:auto'>\(tall)</div>
        """, at: "https://www.instagram.com/reel/DhNspMByB-v/", site: "instagram")
        js("""
        window.seen = 0;
        ['pointermove', 'touchmove'].forEach(function (t) { document.addEventListener(t, function () { window.seen++ }) });
        function drag(el) {
          ['pointerdown', 'touchstart', 'pointermove', 'touchmove', 'pointerup', 'touchend'].forEach(function (t) {
            el.dispatchEvent(new Event(t, { bubbles: true, cancelable: true }));
          });
        }
        drag(over); true
        """)
        XCTAssertEqual(js("window.seen") as? Int, 0)
        js("drag(panel.firstChild); true")
        XCTAssertEqual(js("window.seen") as? Int, 2)
    }

    func testTappingAShortOpensANormalVideo() {
        open("<a id=s href='/shorts/wkLjwXkvDdE'>short</a>", at: "https://m.youtube.com/results", site: "youtube")
        js("s.click(); true")
        pause(0.8)
        XCTAssertEqual(requested, ["https://m.youtube.com/watch?v=wkLjwXkvDdE"])
    }

    private func isHidden(_ selector: String) -> Bool {
        js("(function(){var c=getComputedStyle(document.querySelector('\(selector)'));return c.display==='none'||c.visibility==='hidden'})()") as? Bool ?? false
    }

    func testHomeFeedHidesOnlyOnHome() {
        open("<shreddit-feed>x</shreddit-feed>", at: "https://www.reddit.com/", site: "reddit")
        XCTAssertTrue(isHidden("shreddit-feed"))
        js("history.pushState({}, '', '/r/AskReddit/'); true")
        pause(0.5)
        XCTAssertFalse(isHidden("shreddit-feed"))
        js("history.pushState({}, '', '/r/popular/'); true")
        pause(0.5)
        XCTAssertTrue(isHidden("shreddit-feed"))
    }

    func testHomeFeedShowsWhenSwitchedOff() {
        open("<shreddit-feed>x</shreddit-feed>", at: "https://www.reddit.com/", site: "reddit", hideHome: false)
        XCTAssertFalse(isHidden("shreddit-feed"))
    }

    func testInstagramLoginStaysVisibleButPostsDoNot() {
        open("<main><article id=login><a href='/accounts/login/'>Log in</a></article></main>", at: "https://www.instagram.com/", site: "instagram")
        XCTAssertFalse(isHidden("#login"))
        js("document.querySelector('main').insertAdjacentHTML('beforeend', '<article id=post><a href=\"/p/abc/\">x</a></article>'); true")
        XCTAssertTrue(isHidden("#post"))
        XCTAssertFalse(isHidden("#login"))
    }

    func testFollowingFeedShowsPostsButNotStories() {
        open("<main><ul><li id=story><button aria-label='Story by someone'>s</button></li></ul><article id=post><a href='/p/abc/'>x</a></article></main>",
             at: "https://www.instagram.com/?variant=following", site: "instagram")
        XCTAssertFalse(isHidden("#post"))
        XCTAssertTrue(isHidden("#story"))
    }

    func testTappingHomeAlwaysOpensFollowing() {
        open("<a id=h href='/'>home</a>", at: "https://www.instagram.com/?variant=following", site: "instagram")
        js("h.click(); true")
        pause(0.8)
        XCTAssertEqual(requested, ["https://www.instagram.com/?variant=following"])
    }

    func testNSFWPostsAreHidden() {
        open("""
        <shreddit-post id=labeled nsfw post-title='Hello'>x</shreddit-post>
        <shreddit-post id=worded post-title='My sexy photo'>x</shreddit-post>
        <shreddit-post id=fine post-title='Moving to Essex'>x</shreddit-post>
        """, at: "https://www.reddit.com/r/pics/", site: "reddit")
        pause(0.5)
        XCTAssertTrue(isHidden("#labeled"))
        XCTAssertTrue(isHidden("#worded"))
        XCTAssertFalse(isHidden("#fine"))
        js("document.querySelector('#fine').setAttribute('post-title', 'NSFW now'); true")
        pause(0.5)
        XCTAssertTrue(isHidden("#fine"))
    }

    func testNSFWCommunityIsHidden() {
        open("<shreddit-subreddit-header is-nsfw></shreddit-subreddit-header><main>x</main>", at: "https://www.reddit.com/r/something/", site: "reddit")
        XCTAssertTrue(isHidden("main"))
    }

    func testLeavingLinkedInGamesGoesBackToGames() {
        open("hi", at: "https://www.linkedin.com/games/queens/", site: "linkedin")
        js("history.pushState({}, '', '/feed/'); true")
        pause(0.8)
        XCTAssertEqual(requested, ["https://www.linkedin.com/games/"])
    }

    func testHidingWorksOnPagesWithStrictSecurityRules() {
        open("<meta http-equiv='Content-Security-Policy' content=\"style-src 'none'\"><shreddit-feed>x</shreddit-feed>",
             at: "https://www.reddit.com/", site: "reddit")
        XCTAssertTrue(isHidden("shreddit-feed"))
    }
}
