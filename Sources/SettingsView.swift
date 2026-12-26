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
                Section {
                    Stepper(settings.scrollLimit == 0 ? "Scroll limit: off" : "Scroll limit: \(settings.scrollLimit) screens",
                            value: $settings.scrollLimit, in: 0...100)
                    Stepper("Swipe-video limit: \(settings.videoLimit)", value: $settings.videoLimit, in: 1...50)
                    Stepper("Break: \(settings.breakMinutes) minutes", value: $settings.breakMinutes, in: 5...240, step: 5)
                } header: {
                    Text("Limits")
                } footer: {
                    Text("Limits apply to each site separately. They start over after a break from that site.")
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
