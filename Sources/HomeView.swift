import SwiftUI

struct HomeView: View {
    @ObservedObject var model: AppModel
    @State private var showsSettings = false
    @ScaledMetric private var iconSize = 30.0

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 12)], spacing: 12) {
                    ForEach(Site.builtIn) { site in
                        Button { model.open(site.id) } label: {
                            VStack(spacing: 10) {
                                Image(systemName: site.symbol)
                                    .font(.system(size: iconSize))
                                    .frame(height: iconSize * 1.3)
                                Text(site.name).font(.subheadline)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 20)
                            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding()
            }
            .navigationTitle("Quietfeed")
            .toolbar {
                Button { showsSettings = true } label: { Label("Settings", systemImage: "gearshape") }
            }
            .sheet(isPresented: $showsSettings, onDismiss: model.store.settingsChanged) {
                SettingsView(settings: model.settings)
            }
        }
    }
}
