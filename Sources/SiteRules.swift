import Foundation
import JavaScriptCore

/// Asks sites.js what to do with an address before it loads.
/// If sites.js is broken this allows everything, and Layer 1 keeps working.
final class SiteRules {
    static let shared = SiteRules(source: Scripts.sites)
    private let context = JSContext()

    init(source: String) { context?.evaluateScript(source) }

    /// True for addresses that look NSFW.
    func isAdult(_ url: URL) -> Bool {
        context?.objectForKeyedSubscript("QFSites")?.invokeMethod("isAdult", withArguments: [url.absoluteString])?.toBool() ?? false
    }

    func redirect(siteID: String, url: URL, from current: URL?, hideHome: Bool = true) -> URL? {
        guard let rules = context?.objectForKeyedSubscript("QFSites"), rules.isObject else { return nil }
        let before: Any = current?.absoluteString ?? NSNull()
        guard let answer = rules.invokeMethod("redirect", withArguments: [siteID, url.absoluteString, before, ["hideHome": hideHome]]),
              answer.isString else { return nil }
        return URL(string: answer.toString())
    }
}

enum Scripts {
    static let universal = load("universal")
    static let sites = load("sites")

    private static func load(_ name: String) -> String {
        guard let url = Bundle.main.url(forResource: name, withExtension: "js") else { return "" }
        return (try? String(contentsOf: url, encoding: .utf8)) ?? ""
    }
}
