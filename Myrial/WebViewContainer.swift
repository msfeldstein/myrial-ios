import SwiftUI

struct WebViewContainer: UIViewControllerRepresentable {
    let url: URL
    let onRequestChangeServer: () -> Void

    func makeUIViewController(context: Context) -> MyrialWebViewController {
        let controller = MyrialWebViewController(
            initialURL: url,
            onRequestChangeServer: onRequestChangeServer
        )
        return controller
    }

    func updateUIViewController(_ uiViewController: MyrialWebViewController, context: Context) {
        uiViewController.onRequestChangeServer = onRequestChangeServer
        uiViewController.updateServerURLIfNeeded(url)
    }
}
