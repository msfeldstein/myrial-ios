import SwiftUI

struct SetupURLView: View {
    @StateObject private var discovery = BonjourDiscovery()
    @State private var localURLText: String
    @State private var remoteURLText: String
    @State private var errorMessage: String?

    let canCancel: Bool
    let onSave: (URL?, URL?) -> Void
    let onSelectDiscovered: (DiscoveredServer) -> Void
    let onCancel: (() -> Void)?

    init(
        initialLocalURL: String,
        initialRemoteURL: String,
        canCancel: Bool,
        onSave: @escaping (URL?, URL?) -> Void,
        onSelectDiscovered: @escaping (DiscoveredServer) -> Void,
        onCancel: (() -> Void)?
    ) {
        _localURLText = State(initialValue: initialLocalURL)
        _remoteURLText = State(initialValue: initialRemoteURL)
        self.canCancel = canCancel
        self.onSave = onSave
        self.onSelectDiscovered = onSelectDiscovered
        self.onCancel = onCancel
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    VStack(spacing: 10) {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .fill(Color(red: 33/255, green: 177/255, blue: 169/255))
                            .frame(width: 68, height: 68)
                            .overlay {
                                HStack(spacing: 9) {
                                    Capsule()
                                        .fill(Color(red: 12/255, green: 19/255, blue: 29/255))
                                        .frame(width: 8, height: 16)
                                    Capsule()
                                        .fill(Color(red: 12/255, green: 19/255, blue: 29/255))
                                        .frame(width: 8, height: 16)
                                }
                                .offset(x: 7, y: -5)
                            }
                            .rotationEffect(.degrees(-6))

                        Text("Myrial")
                            .font(.title.bold())
                    }
                    .padding(.top, 12)

                    // Live Bonjour discovery section
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Nearby on Wi-Fi")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Spacer()
                            if discovery.isSearching {
                                ProgressView()
                                    .controlSize(.small)
                            }
                        }

                        if discovery.servers.isEmpty {
                            HStack(spacing: 10) {
                                Image(systemName: "bonjour")
                                    .foregroundStyle(.secondary)
                                Text("Searching for _myrial._tcp via Bonjour…")
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .background(.secondary.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
                        } else {
                            ForEach(discovery.servers) { server in
                                Button {
                                    onSelectDiscovered(server)
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(server.name)
                                                .font(.headline)
                                                .foregroundStyle(.primary)
                                            Text(server.localURL.absoluteString)
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                            if let remote = server.remoteURL {
                                                Text("Remote: \(remote.absoluteString)")
                                                    .font(.caption2)
                                                    .foregroundStyle(.secondary)
                                            }
                                        }
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .font(.footnote.weight(.semibold))
                                            .foregroundStyle(.secondary)
                                    }
                                    .padding(14)
                                    .background(
                                        Color(red: 33/255, green: 177/255, blue: 169/255).opacity(0.14),
                                        in: RoundedRectangle(cornerRadius: 12)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    // Manual Local + Remote URL fields
                    VStack(alignment: .leading, spacing: 14) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Local Wi-Fi URL")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.secondary)
                            TextField("http://myrial.local:8103", text: $localURLText)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled(true)
                                .keyboardType(.URL)
                                .submitLabel(.next)
                                .padding(13)
                                .background(.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Remote / Tailscale URL (optional)")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.secondary)
                            TextField("https://myrial.tailnet.ts.net:9103", text: $remoteURLText)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled(true)
                                .keyboardType(.URL)
                                .submitLabel(.go)
                                .onSubmit { submit() }
                                .padding(13)
                                .background(.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                        }

                        if let errorMessage {
                            Text(errorMessage)
                                .font(.footnote)
                                .foregroundStyle(.red)
                        } else {
                            Text("When both are set, Myrial uses Local on home Wi-Fi and switches to Remote automatically when you're away. Triple-finger double-tap anytime to edit.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    Button(action: submit) {
                        Text("Connect")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color(red: 33/255, green: 177/255, blue: 169/255))
                    .disabled(
                        localURLText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
                        remoteURLText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    )
                }
                .padding(24)
            }
            .onAppear { discovery.start() }
            .onDisappear { discovery.stop() }
            .toolbar {
                if canCancel, let onCancel {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel", action: onCancel)
                    }
                }
            }
        }
    }

    private func submit() {
        let saved = ServerConfig.save(localRaw: localURLText, remoteRaw: remoteURLText)
        if saved.local != nil || saved.remote != nil {
            errorMessage = nil
            onSave(saved.local, saved.remote)
        } else {
            errorMessage = "Please enter at least one valid http:// or https:// address."
        }
    }
}
