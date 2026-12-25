import SwiftUI
import WebKit

struct SiteScreen: View {
    @ObservedObject var controller: WebController
    @ObservedObject var budgets: BudgetKeeper
    let goHome: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(action: goHome) { Label("Home", systemImage: "square.grid.2x2") }
                Spacer()
                Text(controller.site.name).foregroundStyle(.secondary)
            }
            .padding(.horizontal)
            .frame(minHeight: 44)
            Divider()
            ZStack {
                WebViewHolder(webView: controller.webView)
                if controller.loadFailed { failed }
            }
        }
        .overlay {
            if budgets.isUsedUp(controller.site.id) {
                LimitView(siteName: controller.site.name, breakEnds: budgets.breakEnds(controller.site.id),
                          goHome: goHome, breakOver: controller.appear)
            }
        }
        .sheet(isPresented: Binding(get: { controller.popup != nil }, set: { if !$0 { controller.popup = nil } })) {
            if let popup = controller.popup { WebViewHolder(webView: popup) }
        }
    }

    private var failed: some View {
        VStack(spacing: 16) {
            Text("This page didn't load.").font(.headline)
            Button("Try Again", action: controller.reload).buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
    }
}

struct LimitView: View {
    let siteName: String
    let breakEnds: Date
    let goHome: () -> Void
    let breakOver: () -> Void
    private let clock = Timer.publish(every: 5, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 16) {
            Text("That's the limit").font(.largeTitle.bold())
            Text("\(siteName) opens again at \(breakEnds.formatted(date: .omitted, time: .shortened)).")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("Back to Home", action: goHome)
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .padding(.top, 8)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground).ignoresSafeArea())
        .onReceive(clock) { now in if now >= breakEnds { breakOver() } }
    }
}

struct WebViewHolder: UIViewRepresentable {
    let webView: WKWebView
    func makeUIView(context: Context) -> WKWebView { webView }
    func updateUIView(_ view: WKWebView, context: Context) {}
}
