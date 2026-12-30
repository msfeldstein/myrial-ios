import SwiftUI
import Combine

enum ServerConfig {
    static let localKey = "myrial_server_url"
    static let remoteKey = "myrial_remote_url"

    static var bakedLocalURL: String {
        let raw = (Bundle.main.object(forInfoDictionaryKey: "MyrialDefaultURL") as? String) ?? ""
        return normalized(raw) ?? ""
    }

    static var bakedRemoteURL: String {
        let raw = (Bundle.main.object(forInfoDictionaryKey: "MyrialRemoteURL") as? String) ?? ""
        return normalized(raw) ?? ""
    }

    static func loadLocalURL() -> URL? {
        let saved = UserDefaults.standard.string(forKey: localKey) ?? ""
        if let norm = normalized(saved), let url = URL(string: norm) {
            return url
        }
        if !bakedLocalURL.isEmpty, let url = URL(string: bakedLocalURL) {
            return url
        }
        return nil
    }

    static func loadRemoteURL() -> URL? {
        let saved = UserDefaults.standard.string(forKey: remoteKey) ?? ""
        if let norm = normalized(saved), let url = URL(string: norm) {
            return url
        }
        if !bakedRemoteURL.isEmpty, let url = URL(string: bakedRemoteURL) {
            return url
        }
        return nil
    }

    static func save(localRaw: String, remoteRaw: String) -> (local: URL?, remote: URL?) {
        let normLocal = normalized(localRaw)
        let normRemote = normalized(remoteRaw)
        UserDefaults.standard.set(normLocal ?? "", forKey: localKey)
        UserDefaults.standard.set(normRemote ?? "", forKey: remoteKey)
        return (
            normLocal.flatMap { URL(string: $0) },
            normRemote.flatMap { URL(string: $0) }
        )
    }

    static func saveDiscovered(_ server: DiscoveredServer) {
        UserDefaults.standard.set(server.localURL.absoluteString, forKey: localKey)
        if let remote = server.remoteURL {
            UserDefaults.standard.set(remote.absoluteString, forKey: remoteKey)
        }
    }

    static func normalized(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.hasPrefix("$(") else { return nil }
        if trimmed.lowercased().hasPrefix("http://") || trimmed.lowercased().hasPrefix("https://") {
            return trimmed
        }
        return "http://\(trimmed)"
    }
}

@MainActor
final class ServerRouter: ObservableObject {
    @Published var activeURL: URL?
    @Published var isProbing: Bool = false

    let discovery = BonjourDiscovery()
    private var cancellable: AnyCancellable?
    private var hasAutoConnectedFromBonjour = false

    init() {
        cancellable = discovery.$servers.sink { [weak self] servers in
            guard let self else { return }
            guard self.activeURL == nil, !self.hasAutoConnectedFromBonjour, let first = servers.first else {
                return
            }
            self.hasAutoConnectedFromBonjour = true
            ServerConfig.saveDiscovered(first)
            self.activeURL = first.localURL
            self.discovery.stop()
        }
    }

    func resolveConnection() {
        let local = ServerConfig.loadLocalURL()
        let remote = ServerConfig.loadRemoteURL()

        switch (local, remote) {
        case (let local?, let remote?):
            isProbing = true
            Task {
                let reachable = await ServerReachability.isReachable(local, timeout: 1.5)
                self.activeURL = reachable ? local : remote
                self.isProbing = false
            }
        case (let local?, nil):
            activeURL = local
            isProbing = false
        case (nil, let remote?):
            activeURL = remote
            isProbing = false
        case (nil, nil):
            activeURL = nil
            isProbing = false
            discovery.start()
        }
    }

    func applySaved(local: URL?, remote: URL?) {
        hasAutoConnectedFromBonjour = true
        discovery.stop()
        if let local, let remote {
            isProbing = true
            Task {
                let reachable = await ServerReachability.isReachable(local, timeout: 1.5)
                self.activeURL = reachable ? local : remote
                self.isProbing = false
            }
        } else {
            activeURL = local ?? remote
            isProbing = false
        }
    }

    func selectDiscovered(_ server: DiscoveredServer) {
        hasAutoConnectedFromBonjour = true
        ServerConfig.saveDiscovered(server)
        discovery.stop()
        activeURL = server.localURL
    }

    func switchFallbackIfPossible() -> Bool {
        let local = ServerConfig.loadLocalURL()
        let remote = ServerConfig.loadRemoteURL()
        if activeURL == local, let remote, remote != activeURL {
            activeURL = remote
            return true
        } else if activeURL == remote, let local, local != activeURL {
            activeURL = local
            return true
        }
        return false
    }
}

@main
struct MyrialApp: App {
    @StateObject private var router = ServerRouter()
    @State private var showingSettings = false

    var body: some Scene {
        WindowGroup {
            Group {
                if router.isProbing {
                    ZStack {
                        Color("LaunchBackground").ignoresSafeArea()
                        ProgressView()
                            .tint(Color(red: 33/255, green: 177/255, blue: 169/255))
                    }
                } else if let url = router.activeURL {
                    WebViewContainer(
                        url: url,
                        onRequestChangeServer: { showingSettings = true },
                        onRequestFallback: { router.switchFallbackIfPossible() }
                    )
                    // Fill behind notch & home indicator, but let SwiftUI shrink cleanly above the keyboard
                    .ignoresSafeArea(.container, edges: .all)
                    .sheet(isPresented: $showingSettings) {
                        SetupURLView(
                            initialLocalURL: ServerConfig.loadLocalURL()?.absoluteString ?? "",
                            initialRemoteURL: ServerConfig.loadRemoteURL()?.absoluteString ?? "",
                            canCancel: true,
                            onSave: { local, remote in
                                router.applySaved(local: local, remote: remote)
                                showingSettings = false
                            },
                            onSelectDiscovered: { server in
                                router.selectDiscovered(server)
                                showingSettings = false
                            },
                            onCancel: { showingSettings = false }
                        )
                    }
                } else {
                    SetupURLView(
                        initialLocalURL: "",
                        initialRemoteURL: "",
                        canCancel: false,
                        onSave: { local, remote in
                            router.applySaved(local: local, remote: remote)
                        },
                        onSelectDiscovered: { server in
                            router.selectDiscovered(server)
                        },
                        onCancel: nil
                    )
                }
            }
            .onAppear {
                router.resolveConnection()
            }
            .onReceive(NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)) { _ in
                if !showingSettings {
                    let local = ServerConfig.loadLocalURL()
                    let remote = ServerConfig.loadRemoteURL()
                    if router.activeURL != local && router.activeURL != remote {
                        router.resolveConnection()
                    }
                }
            }
        }
    }
}
