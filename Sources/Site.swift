import Foundation

struct Site: Identifiable, Hashable {
    let id: String
    let name: String
    let url: URL
    /// Pages on these domains (and their subdomains) stay in the app.
    let domains: [String]
    let symbol: String
    /// False for sites that only open certain pages, so there's no feed to switch.
    var hasHomeFeed = true

    static let builtIn: [Site] = [
        Site(id: "instagram", name: "Instagram", url: URL(string: "https://www.instagram.com/")!,
             domains: ["instagram.com"], symbol: "camera"),
        Site(id: "facebook", name: "Marketplace", url: URL(string: "https://www.facebook.com/marketplace/")!,
             domains: ["facebook.com"], symbol: "tag", hasHomeFeed: false),
        Site(id: "linkedin", name: "LinkedIn Games", url: URL(string: "https://www.linkedin.com/games/")!,
             domains: ["linkedin.com"], symbol: "puzzlepiece", hasHomeFeed: false),
        Site(id: "youtube", name: "YouTube", url: URL(string: "https://m.youtube.com/")!,
             domains: ["youtube.com", "youtu.be"], symbol: "play.rectangle"),
        Site(id: "reddit", name: "Reddit", url: URL(string: "https://www.reddit.com/")!,
             domains: ["reddit.com", "redd.it"], symbol: "bubble.left.and.bubble.right"),
    ]

    /// Reads `quietfeed://open/<site-id>`. Returns nil for anything else.
    static func id(fromLink url: URL) -> String? {
        guard url.scheme?.lowercased() == "quietfeed", url.host?.lowercased() == "open" else { return nil }
        let id = url.path.split(separator: "/").first.map { $0.lowercased() }
        return builtIn.contains { $0.id == id } ? id : nil
    }
}
