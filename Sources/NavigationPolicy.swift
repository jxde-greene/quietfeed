import Foundation

/// Decides what happens to each address a page tries to open.
struct NavigationPolicy {
    enum Decision: Equatable {
        case allow
        case cancel
        case load(URL)          // go here instead
        case openOutside(URL)   // Safari, Mail or Phone
    }

    let site: Site
    var rules: SiteRules = .shared

    func decide(url: URL, from current: URL?, isMainFrame: Bool, hideHome: Bool = true) -> Decision {
        let scheme = url.scheme?.lowercased() ?? ""
        if ["about", "blob", "data", "javascript"].contains(scheme) { return .allow }
        if ["mailto", "tel"].contains(scheme) { return isMainFrame ? .openOutside(url) : .cancel }
        // instagram://, vnd.youtube:// and other app links
        guard scheme == "http" || scheme == "https" else { return .cancel }
        if Self.opensAnApp(url) { return .cancel }
        guard isMainFrame else { return .allow }

        if belongsToSite(url) {
            if let target = rules.redirect(siteID: site.id, url: url, from: current, hideHome: hideHome) { return .load(target) }
            return .allow
        }
        if rules.isAdult(url) { return .cancel }
        // Sign-in can pass through several companies' pages, so follow it.
        if Self.isLogin(url) || current.map(Self.isLogin) == true { return .allow }
        return .openOutside(url)
    }

    func belongsToSite(_ url: URL) -> Bool { Self.host(of: url, isIn: site.domains) }

    static func isLogin(_ url: URL) -> Bool {
        if host(of: url, isIn: ["accounts.google.com", "consent.google.com", "myaccount.google.com",
                                "appleid.apple.com", "idmsa.apple.com"]) { return true }
        let loginPath = #"^/(login|checkpoint|dialog|oauth|two_step_verification|privacy/consent|v[0-9.]+/dialog)"#
        return host(of: url, isIn: ["facebook.com"]) &&
            url.path.range(of: loginPath, options: .regularExpression) != nil
    }

    /// Web addresses whose only job is to open or install an app.
    static func opensAnApp(_ url: URL) -> Bool {
        host(of: url, isIn: ["applink.instagram.com", "onelink.me", "app.link",
                             "apps.apple.com", "itunes.apple.com"])
    }

    private static func host(of url: URL, isIn domains: [String]) -> Bool {
        guard let host = url.host?.lowercased() else { return false }
        return domains.contains { host == $0 || host.hasSuffix("." + $0) }
    }
}
