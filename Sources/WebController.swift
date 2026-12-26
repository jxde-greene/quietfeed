import UIKit
import WebKit

/// Owns one site's web view.
final class WebController: NSObject, ObservableObject {
    /// Our scripts run here, separate from the page's own code.
    static let world = WKContentWorld.world(name: "quietfeed")

    let site: Site
    let webView: WKWebView
    @Published var popup: WKWebView?
    @Published var loadFailed = false

    private let settings: AppSettings
    private let budgets: BudgetKeeper
    private let policy: NavigationPolicy
    private var isOnScreen = false
    private var needsReload = false
    private var recentRedirects: [Date] = []

    init(site: Site, settings: AppSettings, budgets: BudgetKeeper) {
        self.site = site
        self.settings = settings
        self.budgets = budgets
        policy = NavigationPolicy(site: site)

        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()                     // stay logged in
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = .all   // no autoplay
        webView = WKWebView(frame: .zero, configuration: config)
        super.init()

        webView.customUserAgent = Self.safariUserAgent
        webView.allowsBackForwardNavigationGestures = true
        webView.navigationDelegate = self
        webView.uiDelegate = self
        config.userContentController.add(WeakMessageHandler(self), contentWorld: Self.world, name: "quietfeed")
        installScripts()

        let refresh = UIRefreshControl()
        refresh.addTarget(self, action: #selector(pullToRefresh), for: .valueChanged)
        webView.scrollView.refreshControl = refresh
        loadFrontPage()
    }

    /// Matches Safari on this phone. Since iOS 26, Safari reports a fixed "OS 18_7"
    /// and puts the real version in "Version/".
    static var safariUserAgent: String {
        let v = ProcessInfo.processInfo.operatingSystemVersion
        let os = v.majorVersion >= 26 ? "18_7" : "\(v.majorVersion)_\(v.minorVersion)"
        return "Mozilla/5.0 (iPhone; CPU iPhone OS \(os) like Mac OS X) AppleWebKit/605.1.15 "
            + "(KHTML, like Gecko) Version/\(v.majorVersion).\(v.minorVersion) Mobile/15E148 Safari/604.1"
    }

    // MARK: Scripts

    static func scripts(siteID: String, hideHome: Bool) -> [WKUserScript] {
        // Separate scripts, so a mistake in sites.js can't stop universal.js.
        ["var QF_CONFIG = \(configJSON(siteID: siteID, hideHome: hideHome));", Scripts.universal, Scripts.sites].map {
            WKUserScript(source: $0, injectionTime: .atDocumentStart, forMainFrameOnly: true, in: world)
        }
    }

    private static func configJSON(siteID: String, hideHome: Bool) -> String {
        let data = try? JSONSerialization.data(withJSONObject: ["site": siteID, "hideHome": hideHome])
        return data.flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
    }

    private func installScripts() {
        let content = webView.configuration.userContentController
        content.removeAllUserScripts()
        Self.scripts(siteID: site.id, hideHome: settings.hidesHome(for: site.id)).forEach(content.addUserScript)
    }

    /// Applies a changed "Hide home feeds" switch to the page that is already open.
    func settingsChanged() {
        installScripts()
        let config = Self.configJSON(siteID: site.id, hideHome: settings.hidesHome(for: site.id))
        webView.evaluateJavaScript("QFSites.configure(\(config))", in: nil, in: Self.world)
    }

    // MARK: Showing and hiding

    func appear() {
        isOnScreen = true
        budgets.open(site.id)
        updatePlayback()
        if needsReload { reload() }
    }

    func disappear() {
        guard isOnScreen else { return }
        isOnScreen = false
        budgets.close(site.id)
        updatePlayback()
    }

    /// Silences the page when it's hidden or its budget has run out.
    func updatePlayback() {
        webView.setAllMediaPlaybackSuspended(!isOnScreen || budgets.isUsedUp(site.id))
    }

    // MARK: Loading

    private func loadFrontPage() { webView.load(URLRequest(url: site.url)) }

    func reload() {
        needsReload = false
        loadFailed = false
        if webView.url == nil { loadFrontPage() } else { webView.reload() }
    }

    @objc private func pullToRefresh() { reload() }

    private func finishedLoading(failed: Bool) {
        webView.scrollView.refreshControl?.endRefreshing()
        loadFailed = failed
    }

    private func openOutside(_ url: URL) {
        // "x-safari-https" goes to Safari even when an installed app wants the link.
        if #available(iOS 17.0, *), url.scheme?.hasPrefix("http") == true,
           let safari = URL(string: "x-safari-" + url.absoluteString) {
            UIApplication.shared.open(safari, options: [:]) { opened in
                if !opened { UIApplication.shared.open(url) }
            }
        } else {
            UIApplication.shared.open(url)
        }
    }

    /// Gives up redirecting if a site keeps sending us back.
    private func isRedirectLoop(at now: Date = Date()) -> Bool {
        recentRedirects = recentRedirects.filter { now.timeIntervalSince($0) < 10 } + [now]
        return recentRedirects.count > 5
    }
}

// MARK: - Navigation

extension WebController: WKNavigationDelegate {
    /// "Allow, but don't open the site's real app." Apple's own value for this
    /// isn't in the public headers, so fall back to a plain allow if it changes.
    private static let allowInApp =
        WKNavigationActionPolicy(rawValue: WKNavigationActionPolicy.allow.rawValue + 2) ?? .allow

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = action.request.url else { return decisionHandler(.cancel) }
        if webView === popup {
            let isWeb = ["http", "https", "about", "blob", "data"].contains(url.scheme?.lowercased() ?? "")
            return decisionHandler(isWeb ? Self.allowInApp : .cancel)
        }
        // No target frame means a new window, which createWebViewWith handles.
        guard let frame = action.targetFrame else { return decisionHandler(.allow) }

        switch policy.decide(url: url, from: webView.url, isMainFrame: frame.isMainFrame,
                             hideHome: settings.hidesHome(for: site.id)) {
        case .allow:
            decisionHandler(Self.allowInApp)
        case .cancel:
            decisionHandler(.cancel)
        case .openOutside(let url):
            decisionHandler(.cancel)
            openOutside(url)
        case .load(let target):
            if isRedirectLoop() { return decisionHandler(Self.allowInApp) }
            decisionHandler(.cancel)
            webView.load(URLRequest(url: target))
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        if webView === self.webView { finishedLoading(failed: false) }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        if webView === self.webView { webView.scrollView.refreshControl?.endRefreshing() }
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        guard webView === self.webView else { return }
        // Cancelled loads are normal: our own redirects cause them.
        let code = (error as NSError).code
        let wasCancelled = code == NSURLErrorCancelled || code == 102
        finishedLoading(failed: !wasCancelled)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        guard webView === self.webView else { popup = nil; return }
        if isOnScreen { reload() } else { needsReload = true }
    }
}

// MARK: - New windows

extension WebController: WKUIDelegate {
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        let url = action.request.url
        let isBlank = url == nil || url?.absoluteString == "" || url?.scheme == "about"
        if isBlank || url.map(NavigationPolicy.isLogin) == true {
            // Sign-in windows need a real second window to report back to the page.
            let window = WKWebView(frame: .zero, configuration: configuration)
            window.customUserAgent = Self.safariUserAgent
            window.navigationDelegate = self
            window.uiDelegate = self
            popup = window
            return window
        }
        guard let url else { return nil }
        switch policy.decide(url: url, from: self.webView.url, isMainFrame: true,
                             hideHome: settings.hidesHome(for: site.id)) {
        case .allow: self.webView.load(action.request)
        case .load(let target): self.webView.load(URLRequest(url: target))
        case .openOutside(let url): openOutside(url)
        case .cancel: break
        }
        return nil
    }

    func webViewDidClose(_ webView: WKWebView) {
        if webView === popup { popup = nil }
    }
}

// MARK: - Messages from universal.js

extension WebController: WKScriptMessageHandler {
    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.webView === webView, isOnScreen,
              let body = message.body as? [String: Any], let type = body["type"] as? String else { return }
        switch type {
        case "scroll": budgets.add(site.id, screens: (body["screens"] as? NSNumber)?.doubleValue ?? 0)
        case "videos": budgets.add(site.id, videos: (body["count"] as? NSNumber)?.intValue ?? 0)
        default: return
        }
        if budgets.isUsedUp(site.id) { updatePlayback() }
    }
}

/// Web views hold their message handler forever. This lets old ones be freed.
private final class WeakMessageHandler: NSObject, WKScriptMessageHandler {
    private weak var target: WKScriptMessageHandler?
    init(_ target: WKScriptMessageHandler) { self.target = target }
    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.userContentController(controller, didReceive: message)
    }
}
