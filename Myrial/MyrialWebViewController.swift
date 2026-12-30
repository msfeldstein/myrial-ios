import UIKit
import WebKit
import SafariServices
import ObjectiveC.runtime

/// WKWebView subclass that suppresses iOS WebKit's keyboard form accessory bar
/// (the previous/next arrows and checkmark pill above the keyboard).
final class NoAccessoryWebView: WKWebView {
    override var inputAccessoryView: UIView? {
        return nil
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        stripContentViewInputAccessory()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        stripContentViewInputAccessory()
    }

    func stripContentViewInputAccessory() {
        for subview in scrollView.subviews {
            let className = String(describing: type(of: subview))
            if className.hasPrefix("WKContent") {
                subview.suppressWebKitInputAccessory()
            }
        }
    }
}

private extension UIView {
    func suppressWebKitInputAccessory() {
        // Also clear iPad shortcut bar items if present
        inputAssistantItem.leadingBarButtonGroups = []
        inputAssistantItem.trailingBarButtonGroups = []

        let targetClass: AnyClass = type(of: self)
        let className = String(describing: targetClass)
        let suffix = "_MyrialNoAccessory"
        guard !className.hasSuffix(suffix) else { return }

        let newClassName = className + suffix
        if let existingClass = NSClassFromString(newClassName) {
            object_setClass(self, existingClass)
            return
        }

        guard let newClass = objc_allocateClassPair(targetClass, newClassName, 0) else {
            return
        }

        let nilAccessoryBlock: @convention(block) (AnyObject) -> UIView? = { _ in
            return nil
        }
        let imp = imp_implementationWithBlock(nilAccessoryBlock as Any)
        class_addMethod(
            newClass,
            #selector(getter: UIResponder.inputAccessoryView),
            imp,
            "@@:"
        )

        objc_registerClassPair(newClass)
        object_setClass(self, newClass)
    }
}

final class MyrialWebViewController: UIViewController {
    private var serverURL: URL
    var onRequestChangeServer: () -> Void
    var onRequestFallback: () -> Bool
    private var didAttemptAutoFallback = false

    private var webView: NoAccessoryWebView!
    private var downloadDestinations: [ObjectIdentifier: URL] = [:]

    private lazy var errorOverlay: UIView = buildErrorOverlay()
    private var errorLabel: UILabel?

    private static let adaptiveBackground = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 12/255, green: 19/255, blue: 29/255, alpha: 1)
            : UIColor.systemBackground
    }

    init(
        initialURL: URL,
        onRequestChangeServer: @escaping () -> Void,
        onRequestFallback: @escaping () -> Bool
    ) {
        self.serverURL = initialURL
        self.onRequestChangeServer = onRequestChangeServer
        self.onRequestFallback = onRequestFallback
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Self.adaptiveBackground

        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.allowsInlineMediaPlayback = true
        config.allowsAirPlayForMediaPlayback = true
        config.allowsPictureInPictureMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.defaultWebpagePreferences.allowsContentJavaScript = true

        let webView = NoAccessoryWebView(frame: view.bounds, configuration: config)
        webView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = false
        webView.isOpaque = false
        webView.backgroundColor = Self.adaptiveBackground
        webView.scrollView.backgroundColor = Self.adaptiveBackground
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.scrollView.bounces = false
        if #available(iOS 16.4, *) {
            webView.isInspectable = true
        }

        self.webView = webView
        view.addSubview(webView)
        webView.stripContentViewInputAccessory()

        // Triple-finger double-tap lets the user change the Myrial URL anytime
        let changeServerGesture = UITapGestureRecognizer(target: self, action: #selector(handleChangeServerGesture))
        changeServerGesture.numberOfTouchesRequired = 3
        changeServerGesture.numberOfTapsRequired = 2
        webView.addGestureRecognizer(changeServerGesture)

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(keyboardWillShow),
            name: UIResponder.keyboardWillShowNotification,
            object: nil
        )

        loadServer()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func keyboardWillShow() {
        webView.stripContentViewInputAccessory()
    }

    func updateServerURLIfNeeded(_ newURL: URL) {
        guard newURL != serverURL else { return }
        serverURL = newURL
        loadServer()
    }

    private func loadServer() {
        hideError()
        let request = URLRequest(url: serverURL, cachePolicy: .useProtocolCachePolicy, timeoutInterval: 15)
        webView.load(request)
    }

    @objc private func handleChangeServerGesture() {
        onRequestChangeServer()
    }

    @objc private func retryTapped() {
        loadServer()
    }

    @objc private func changeServerTapped() {
        onRequestChangeServer()
    }

    private func showError(_ message: String) {
        errorLabel?.text = message
        if errorOverlay.superview == nil {
            errorOverlay.frame = view.bounds
            errorOverlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            view.addSubview(errorOverlay)
        }
        errorOverlay.isHidden = false
    }

    private func hideError() {
        errorOverlay.isHidden = true
    }

    private func buildErrorOverlay() -> UIView {
        let container = UIView()
        container.backgroundColor = Self.adaptiveBackground

        let title = UILabel()
        title.text = "Can't reach Myrial"
        title.font = .preferredFont(forTextStyle: .title2)
        title.textAlignment = .center

        let detail = UILabel()
        detail.font = .preferredFont(forTextStyle: .subheadline)
        detail.textColor = .secondaryLabel
        detail.numberOfLines = 0
        detail.textAlignment = .center
        self.errorLabel = detail

        let retryButton = UIButton(type: .system)
        var retryConfig = UIButton.Configuration.filled()
        retryConfig.title = "Retry"
        retryConfig.baseBackgroundColor = UIColor(red: 33/255, green: 177/255, blue: 169/255, alpha: 1)
        retryConfig.cornerStyle = .medium
        retryButton.configuration = retryConfig
        retryButton.addTarget(self, action: #selector(retryTapped), for: .touchUpInside)

        let changeButton = UIButton(type: .system)
        changeButton.setTitle("Change Server URL", for: .normal)
        changeButton.addTarget(self, action: #selector(changeServerTapped), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [title, detail, retryButton, changeButton])
        stack.axis = .vertical
        stack.spacing = 14
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false

        container.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            stack.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 32),
            stack.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -32),
            retryButton.widthAnchor.constraint(equalToConstant: 180)
        ])

        return container
    }

    private func isSameHost(_ url: URL) -> Bool {
        guard let targetHost = url.host?.lowercased(),
              let serverHost = serverURL.host?.lowercased() else {
            return false
        }
        return targetHost == serverHost
    }

    private func isPrivateOrLocalHost(_ host: String) -> Bool {
        let lower = host.lowercased()
        if lower == "localhost" || lower.hasSuffix(".local") || lower.hasSuffix(".ts.net") {
            return true
        }
        let parts = lower.split(separator: ".").compactMap { Int($0) }
        guard parts.count == 4 else { return false }
        if parts[0] == 10 || parts[0] == 127 { return true }
        if parts[0] == 192 && parts[1] == 168 { return true }
        if parts[0] == 172 && (16...31).contains(parts[1]) { return true }
        if parts[0] == 100 && (64...127).contains(parts[1]) { return true }
        return false
    }

    private func openExternally(_ url: URL) {
        let scheme = url.scheme?.lowercased() ?? ""
        if scheme == "http" || scheme == "https" {
            let safari = SFSafariViewController(url: url)
            present(safari, animated: true)
        } else {
            UIApplication.shared.open(url)
        }
    }
}

// MARK: - WKNavigationDelegate

extension MyrialWebViewController: WKNavigationDelegate {
    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        if navigationAction.shouldPerformDownload {
            decisionHandler(.download)
            return
        }

        guard let url = navigationAction.request.url else {
            decisionHandler(.allow)
            return
        }

        let scheme = url.scheme?.lowercased() ?? ""
        if scheme != "http" && scheme != "https" && scheme != "about" && scheme != "blob" && scheme != "data" {
            UIApplication.shared.open(url)
            decisionHandler(.cancel)
            return
        }

        // Open external links tapped by the user in Safari sheet instead of leaving Myrial
        if navigationAction.navigationType == .linkActivated,
           (scheme == "http" || scheme == "https"),
           !isSameHost(url) {
            openExternally(url)
            decisionHandler(.cancel)
            return
        }

        decisionHandler(.allow)
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationResponse: WKNavigationResponse,
        decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void
    ) {
        if navigationResponse.canShowMIMEType {
            decisionHandler(.allow)
        } else {
            decisionHandler(.download)
        }
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        download.delegate = self
    }

    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        download.delegate = self
    }

    func webView(
        _ webView: WKWebView,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        if challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
           let trust = challenge.protectionSpace.serverTrust,
           isPrivateOrLocalHost(challenge.protectionSpace.host) {
            completionHandler(.useCredential, URLCredential(trust: trust))
            return
        }
        completionHandler(.performDefaultHandling, nil)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        didAttemptAutoFallback = false
        hideError()
        self.webView.stripContentViewInputAccessory()
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        let nsError = error as NSError
        guard nsError.code != NSURLErrorCancelled else { return }
        if !didAttemptAutoFallback {
            didAttemptAutoFallback = true
            if onRequestFallback() {
                return
            }
        }
        showError("\(serverURL.absoluteString)\n\n\(error.localizedDescription)")
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        let nsError = error as NSError
        guard nsError.code != NSURLErrorCancelled else { return }
        showError(error.localizedDescription)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        webView.reload()
    }
}

// MARK: - WKUIDelegate

extension MyrialWebViewController: WKUIDelegate {
    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        if let url = navigationAction.request.url {
            if isSameHost(url) {
                webView.load(navigationAction.request)
            } else {
                openExternally(url)
            }
        }
        return nil
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptAlertPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping () -> Void
    ) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler() })
        present(alert, animated: true)
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptConfirmPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping (Bool) -> Void
    ) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(false) })
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler(true) })
        present(alert, animated: true)
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptTextInputPanelWithPrompt prompt: String,
        defaultText: String?,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping (String?) -> Void
    ) {
        let alert = UIAlertController(title: nil, message: prompt, preferredStyle: .alert)
        alert.addTextField { $0.text = defaultText }
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(nil) })
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in
            completionHandler(alert.textFields?.first?.text)
        })
        present(alert, animated: true)
    }

    func webView(
        _ webView: WKWebView,
        requestMediaCapturePermissionFor origin: WKSecurityOrigin,
        initiatedByFrame frame: WKFrameInfo,
        type: WKMediaCaptureType,
        decisionHandler: @escaping (WKPermissionDecision) -> Void
    ) {
        if origin.host.lowercased() == serverURL.host?.lowercased() {
            decisionHandler(.grant)
        } else {
            decisionHandler(.prompt)
        }
    }
}

// MARK: - WKDownloadDelegate

extension MyrialWebViewController: WKDownloadDelegate {
    func download(
        _ download: WKDownload,
        decideDestinationUsing response: URLResponse,
        suggestedFilename: String,
        completionHandler: @escaping (URL?) -> Void
    ) {
        let safeName = suggestedFilename.isEmpty ? "download" : suggestedFilename
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let dest = folder.appendingPathComponent(safeName)
            downloadDestinations[ObjectIdentifier(download)] = dest
            completionHandler(dest)
        } catch {
            completionHandler(nil)
        }
    }

    func downloadDidFinish(_ download: WKDownload) {
        guard let dest = downloadDestinations.removeValue(forKey: ObjectIdentifier(download)) else {
            return
        }
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            let sheet = UIActivityViewController(activityItems: [dest], applicationActivities: nil)
            if let popover = sheet.popoverPresentationController {
                popover.sourceView = self.view
                popover.sourceRect = CGRect(x: self.view.bounds.midX, y: self.view.bounds.midY, width: 1, height: 1)
            }
            self.present(sheet, animated: true)
        }
    }

    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        downloadDestinations.removeValue(forKey: ObjectIdentifier(download))
    }
}
