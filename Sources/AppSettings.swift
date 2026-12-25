import Foundation

/// Everything on the Settings screen, saved between launches.
final class AppSettings: ObservableObject {
    private let store: UserDefaults

    @Published var hideHomeFeeds: Bool { didSet { store.set(hideHomeFeeds, forKey: "hideHomeFeeds") } }
    /// Only sites that differ from the main switch are listed here.
    @Published var hideHomeOverrides: [String: Bool] {
        didSet { store.set(hideHomeOverrides, forKey: "hideHomeOverrides") }
    }
    /// In screens. 0 turns the scroll limit off.
    @Published var scrollLimit: Int { didSet { store.set(scrollLimit, forKey: "scrollLimit") } }
    @Published var videoLimit: Int { didSet { store.set(videoLimit, forKey: "videoLimit") } }
    @Published var breakMinutes: Int { didSet { store.set(breakMinutes, forKey: "breakMinutes") } }

    init(store: UserDefaults = .standard) {
        self.store = store
        hideHomeFeeds = store.object(forKey: "hideHomeFeeds") as? Bool ?? true
        hideHomeOverrides = store.dictionary(forKey: "hideHomeOverrides") as? [String: Bool] ?? [:]
        scrollLimit = store.object(forKey: "scrollLimit") as? Int ?? 12
        videoLimit = store.object(forKey: "videoLimit") as? Int ?? 5
        breakMinutes = store.object(forKey: "breakMinutes") as? Int ?? 30
    }

    func hidesHome(for siteID: String) -> Bool { hideHomeOverrides[siteID] ?? hideHomeFeeds }

    var limits: Limits {
        Limits(screens: scrollLimit, videos: videoLimit, breakLength: TimeInterval(breakMinutes * 60))
    }
}
