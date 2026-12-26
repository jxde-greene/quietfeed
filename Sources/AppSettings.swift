import Foundation

/// Everything on the Settings screen, saved between launches.
final class AppSettings: ObservableObject {
    private let store: UserDefaults

    @Published var hideHomeFeeds: Bool { didSet { store.set(hideHomeFeeds, forKey: "hideHomeFeeds") } }
    /// Only sites that differ from the main switch are listed here.
    @Published var hideHomeOverrides: [String: Bool] {
        didSet { store.set(hideHomeOverrides, forKey: "hideHomeOverrides") }
    }

    init(store: UserDefaults = .standard) {
        self.store = store
        hideHomeFeeds = store.object(forKey: "hideHomeFeeds") as? Bool ?? true
        hideHomeOverrides = store.dictionary(forKey: "hideHomeOverrides") as? [String: Bool] ?? [:]
    }

    func hidesHome(for siteID: String) -> Bool { hideHomeOverrides[siteID] ?? hideHomeFeeds }
}
