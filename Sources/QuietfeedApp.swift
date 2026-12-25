import SwiftUI

/// The objects the whole app shares.
final class AppModel: ObservableObject {
    let settings: AppSettings
    let budgets: BudgetKeeper
    let store: WebStore
    /// The site on screen, or nil for the Home grid.
    @Published private(set) var current: WebController?

    init() {
        settings = AppSettings()
        budgets = BudgetKeeper(settings: settings)
        store = WebStore(settings: settings, budgets: budgets)
    }

    func open(_ siteID: String) {
        guard current?.site.id != siteID, let site = Site.builtIn.first(where: { $0.id == siteID }) else { return }
        current?.disappear()
        let next = store.controller(for: site)
        next.appear()
        current = next
    }

    func goHome() {
        current?.disappear()
        current = nil
    }
}

@main
struct QuietfeedApp: App {
    @StateObject private var model = AppModel()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            Group {
                if let controller = model.current {
                    SiteScreen(controller: controller, budgets: model.budgets, goHome: model.goHome)
                        .id(controller.site.id)
                } else {
                    HomeView(model: model)
                }
            }
            .onOpenURL { url in
                if let id = Site.id(fromLink: url) { model.open(id) }
            }
            .onChange(of: phase) { phase in
                if phase == .active { model.current?.appear() }
                if phase == .background { model.current?.disappear() }
            }
        }
    }
}
