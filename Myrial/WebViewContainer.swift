import SwiftUI

struct WebViewContainer: UIViewControllerRepresentable {
    let url: URL
    let onRequestChangeServer: () -> Void
    let onRequestFallback: () -> Bool

    func makeUIViewController(context: Context) -> MyrialWebViewController {
        let controller = MyrialWebViewController(
            initialURL: url,
            onRequestChangeServer: onRequestChangeServer,
            onRequestFallback: onRequestFallback
        )
        return controller
    }

    func updateUIViewController(_ uiViewController: MyrialWebViewController, context: Context) {
        uiViewController.onRequestChangeServer = onRequestChangeServer
        uiViewController.onRequestFallback = onRequestFallback
        uiViewController.updateServerURLIfNeeded(url)
    }
}
