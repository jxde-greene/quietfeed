import Foundation

/// Keeps the 3 most recently used sites in memory and drops the rest.
final class WebStore {
    static let limit = 3
    private let settings: AppSettings
    private(set) var recent: [WebController] = [] // newest first

    init(settings: AppSettings) {
        self.settings = settings
    }

    func controller(for site: Site) -> WebController {
        let controller = recent.first { $0.site.id == site.id }
            ?? WebController(site: site, settings: settings)
        recent.removeAll { $0 === controller }
        recent.insert(controller, at: 0)
        recent = Array(recent.prefix(Self.limit))
        return controller
    }

    func settingsChanged() { recent.forEach { $0.settingsChanged() } }
}
