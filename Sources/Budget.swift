import Foundation

struct Limits: Equatable {
    var screens: Int
    var videos: Int
    var breakLength: TimeInterval
}

/// How much of one site has been used during the current visit.
struct Budget: Codable, Equatable {
    var screens: Double = 0
    var videos: Int = 0
    /// Last time the site was in use. The break is measured from here.
    var lastUsed: Date = .distantPast

    func isUsedUp(_ limits: Limits) -> Bool {
        (limits.screens > 0 && screens >= Double(limits.screens)) || videos > limits.videos
    }

    func breakEnds(_ limits: Limits) -> Date { lastUsed.addingTimeInterval(limits.breakLength) }

    /// Call when the site comes on screen. A long enough break starts a new visit.
    mutating func open(at now: Date, limits: Limits) {
        if now >= breakEnds(limits) { self = Budget() }
        markUsed(at: now, limits: limits)
    }

    /// Once the budget is used up the clock stops, so waiting counts as the break.
    mutating func markUsed(at now: Date, limits: Limits) {
        if !isUsedUp(limits) { lastUsed = now }
    }

    mutating func add(screens: Double = 0, videos: Int = 0, at now: Date, limits: Limits) {
        guard !isUsedUp(limits) else { return }
        self.screens += max(0, screens)
        self.videos += max(0, videos)
        lastUsed = now
    }
}

/// Keeps every site's budget, and saves it so closing the app doesn't reset it.
final class BudgetKeeper: ObservableObject {
    @Published private(set) var budgets: [String: Budget] {
        didSet { store.set(try? JSONEncoder().encode(budgets), forKey: "budgets") }
    }
    private let store: UserDefaults
    private let settings: AppSettings

    init(settings: AppSettings, store: UserDefaults = .standard) {
        self.settings = settings
        self.store = store
        budgets = store.data(forKey: "budgets")
            .flatMap { try? JSONDecoder().decode([String: Budget].self, from: $0) } ?? [:]
    }

    func isUsedUp(_ siteID: String) -> Bool { budgets[siteID, default: Budget()].isUsedUp(settings.limits) }
    func breakEnds(_ siteID: String) -> Date { budgets[siteID, default: Budget()].breakEnds(settings.limits) }

    func open(_ siteID: String, at now: Date = Date()) {
        budgets[siteID, default: Budget()].open(at: now, limits: settings.limits)
    }
    func close(_ siteID: String, at now: Date = Date()) {
        budgets[siteID, default: Budget()].markUsed(at: now, limits: settings.limits)
    }
    func add(_ siteID: String, screens: Double = 0, videos: Int = 0, at now: Date = Date()) {
        budgets[siteID, default: Budget()].add(screens: screens, videos: videos, at: now, limits: settings.limits)
    }
}
