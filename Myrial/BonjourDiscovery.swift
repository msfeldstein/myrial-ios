import Foundation
import Combine

struct DiscoveredServer: Identifiable, Equatable {
    let id: String
    let name: String
    let localURL: URL
    let remoteURL: URL?
}

/// Discovers Myrial servers advertising `_myrial._tcp` over Bonjour/mDNS on the local Wi-Fi network.
/// Supports optional TXT records: `scheme=http|https`, `path=/...`, and `remote=https://...`.
final class BonjourDiscovery: NSObject, ObservableObject {
    @Published private(set) var servers: [DiscoveredServer] = []
    @Published private(set) var isSearching: Bool = false

    private var browser: NetServiceBrowser?
    private var activeServices: [NetService] = []

    func start() {
        stop()
        isSearching = true
        let browser = NetServiceBrowser()
        browser.delegate = self
        self.browser = browser
        browser.searchForServices(ofType: "_myrial._tcp.", inDomain: "local.")
    }

    func stop() {
        browser?.stop()
        browser?.delegate = nil
        browser = nil
        for service in activeServices {
            service.stop()
            service.delegate = nil
        }
        activeServices.removeAll()
        isSearching = false
    }

    deinit {
        stop()
    }
}

extension BonjourDiscovery: NetServiceBrowserDelegate {
    func netServiceBrowser(
        _ browser: NetServiceBrowser,
        didFind service: NetService,
        moreComing: Bool
    ) {
        if !activeServices.contains(where: { $0.name == service.name && $0.type == service.type }) {
            service.delegate = self
            activeServices.append(service)
            service.resolve(withTimeout: 5.0)
        }
    }

    func netServiceBrowser(
        _ browser: NetServiceBrowser,
        didRemove service: NetService,
        moreComing: Bool
    ) {
        activeServices.removeAll { $0.name == service.name && $0.type == service.type }
        DispatchQueue.main.async {
            self.servers.removeAll { $0.name == service.name }
        }
    }

    func netServiceBrowserDidStopSearch(_ browser: NetServiceBrowser) {
        DispatchQueue.main.async {
            self.isSearching = false
        }
    }

    func netServiceBrowser(_ browser: NetServiceBrowser, didNotSearch errorDict: [String: NSNumber]) {
        DispatchQueue.main.async {
            self.isSearching = false
        }
    }
}

extension BonjourDiscovery: NetServiceDelegate {
    func netServiceDidResolveAddress(_ sender: NetService) {
        guard let rawHost = sender.hostName, !rawHost.isEmpty, sender.port > 0 else {
            return
        }
        let host = rawHost.hasSuffix(".") ? String(rawHost.dropLast()) : rawHost

        let txtDict: [String: Data]
        if let txtData = sender.txtRecordData() {
            txtDict = NetService.dictionary(fromTXTRecord: txtData)
        } else {
            txtDict = [:]
        }

        func txtValue(_ key: String) -> String? {
            guard let data = txtDict[key],
                  let value = String(data: data, encoding: .utf8)?
                    .trimmingCharacters(in: .whitespacesAndNewlines),
                  !value.isEmpty else {
                return nil
            }
            return value
        }

        let scheme = txtValue("scheme") ?? "http"
        let path = txtValue("path") ?? ""
        let normalizedPath = path.isEmpty || path.hasPrefix("/") ? path : "/\(path)"

        guard let localURL = URL(string: "\(scheme)://\(host):\(sender.port)\(normalizedPath)") else {
            return
        }

        let remoteURL = txtValue("remote")
            .flatMap { ServerConfig.normalized($0) }
            .flatMap { URL(string: $0) }

        let discovered = DiscoveredServer(
            id: "\(sender.name)|\(localURL.absoluteString)",
            name: sender.name,
            localURL: localURL,
            remoteURL: remoteURL
        )

        DispatchQueue.main.async {
            if let index = self.servers.firstIndex(where: { $0.name == discovered.name }) {
                self.servers[index] = discovered
            } else {
                self.servers.append(discovered)
            }
        }
    }
}

/// Probes whether a local URL is reachable quickly, so the app can automatically
/// pick the fast local Wi-Fi URL at home or fall back to the remote/Tailscale URL away from home.
enum ServerReachability {
    private final class TrustLocalDelegate: NSObject, URLSessionDelegate {
        func urlSession(
            _ session: URLSession,
            didReceive challenge: URLAuthenticationChallenge,
            completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
        ) {
            if challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
               let trust = challenge.protectionSpace.serverTrust {
                completionHandler(.useCredential, URLCredential(trust: trust))
            } else {
                completionHandler(.performDefaultHandling, nil)
            }
        }
    }

    static func isReachable(_ url: URL, timeout: TimeInterval = 1.5) async -> Bool {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = timeout
        config.timeoutIntervalForResource = timeout
        let delegate = TrustLocalDelegate()
        let session = URLSession(configuration: config, delegate: delegate, delegateQueue: nil)
        defer { session.invalidateAndCancel() }

        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData, timeoutInterval: timeout)
        request.httpMethod = "HEAD"

        do {
            let (_, response) = try await session.data(for: request)
            return response is HTTPURLResponse
        } catch {
            return false
        }
    }
}
