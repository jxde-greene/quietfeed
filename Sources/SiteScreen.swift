import SwiftUI
import WebKit

struct SiteScreen: View {
    @ObservedObject var controller: WebController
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

struct WebViewHolder: UIViewRepresentable {
    let webView: WKWebView
    func makeUIView(context: Context) -> WKWebView { webView }
    func updateUIView(_ view: WKWebView, context: Context) {}
}
