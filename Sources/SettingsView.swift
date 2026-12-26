import SwiftUI

struct SettingsView: View {
    @ObservedObject var settings: AppSettings
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Home feeds") {
                    Toggle("Hide home feeds", isOn: $settings.hideHomeFeeds)
                    ForEach(Site.builtIn.filter(\.hasHomeFeed)) { site in
                        Picker(site.name, selection: override(for: site.id)) {
                            Text("Same as above").tag(Bool?.none)
                            Text("Hide").tag(Bool?.some(true))
                            Text("Show").tag(Bool?.some(false))
                        }
                    }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
    }

    private func override(for id: String) -> Binding<Bool?> {
        Binding(get: { settings.hideHomeOverrides[id] }, set: { settings.hideHomeOverrides[id] = $0 })
    }
}
