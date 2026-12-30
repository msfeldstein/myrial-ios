import SwiftUI

enum ServerConfig {
    static let storageKey = "myrial_server_url"

    static var bakedDefaultURL: String {
        let raw = (Bundle.main.object(forInfoDictionaryKey: "MyrialDefaultURL") as? String) ?? ""
        return normalized(raw) ?? ""
    }

    static func loadURL() -> URL? {
        let saved = UserDefaults.standard.string(forKey: storageKey) ?? ""
        if let norm = normalized(saved), let url = URL(string: norm) {
            return url
        }
        if !bakedDefaultURL.isEmpty, let url = URL(string: bakedDefaultURL) {
            return url
        }
        return nil
    }

    static func saveURLString(_ raw: String) -> URL? {
        guard let norm = normalized(raw), let url = URL(string: norm) else {
            return nil
        }
        UserDefaults.standard.set(norm, forKey: storageKey)
        return url
    }

    static func normalized(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.hasPrefix("$(") else { return nil }
        if trimmed.lowercased().hasPrefix("http://") || trimmed.lowercased().hasPrefix("https://") {
            return trimmed
        }
        return "https://\(trimmed)"
    }
}

@main
struct MyrialApp: App {
    @State private var serverURL: URL? = ServerConfig.loadURL()
    @State private var showingSettings = false

    var body: some Scene {
        WindowGroup {
            Group {
                if let url = serverURL {
                    WebViewContainer(
                        url: url,
                        onRequestChangeServer: { showingSettings = true }
                    )
                    // Fill behind notch & home indicator, but let SwiftUI shrink cleanly above the keyboard
                    .ignoresSafeArea(.container, edges: .all)
                    .sheet(isPresented: $showingSettings) {
                        SetupURLView(
                            initialURL: url.absoluteString,
                            canCancel: true,
                            onSave: { newURL in
                                serverURL = newURL
                                showingSettings = false
                            },
                            onCancel: { showingSettings = false }
                        )
                    }
                } else {
                    SetupURLView(
                        initialURL: "",
                        canCancel: false,
                        onSave: { newURL in
                            serverURL = newURL
                        },
                        onCancel: nil
                    )
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)) { _ in
                if let updated = ServerConfig.loadURL(), updated != serverURL {
                    serverURL = updated
                }
            }
        }
    }
}
