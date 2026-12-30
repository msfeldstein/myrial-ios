import SwiftUI

struct SetupURLView: View {
    @State private var urlText: String
    @State private var errorMessage: String?

    let canCancel: Bool
    let onSave: (URL) -> Void
    let onCancel: (() -> Void)?

    init(
        initialURL: String,
        canCancel: Bool,
        onSave: @escaping (URL) -> Void,
        onCancel: (() -> Void)?
    ) {
        _urlText = State(initialValue: initialURL)
        self.canCancel = canCancel
        self.onSave = onSave
        self.onCancel = onCancel
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Spacer()

                VStack(spacing: 12) {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(Color(red: 33/255, green: 177/255, blue: 169/255))
                        .frame(width: 76, height: 76)
                        .overlay {
                            HStack(spacing: 10) {
                                Capsule()
                                    .fill(Color(red: 12/255, green: 19/255, blue: 29/255))
                                    .frame(width: 9, height: 18)
                                Capsule()
                                    .fill(Color(red: 12/255, green: 19/255, blue: 29/255))
                                    .frame(width: 9, height: 18)
                            }
                            .offset(x: 8, y: -6)
                        }
                        .rotationEffect(.degrees(-6))

                    Text("Myrial")
                        .font(.title.bold())

                    Text("Enter the address you use to open Myrial.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                VStack(alignment: .leading, spacing: 8) {
                    TextField("https://myrial.example.com", text: $urlText)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                        .keyboardType(.URL)
                        .submitLabel(.go)
                        .onSubmit { submit() }
                        .padding(14)
                        .background(.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))

                    if let errorMessage {
                        Text(errorMessage)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    } else {
                        Text("Tip: Triple-finger double-tap anywhere later (or open iPhone Settings → Myrial) to change this URL.")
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
                .disabled(urlText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                Spacer()
                Spacer()
            }
            .padding(24)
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
        if let validURL = ServerConfig.saveURLString(urlText) {
            errorMessage = nil
            onSave(validURL)
        } else {
            errorMessage = "Please enter a valid http:// or https:// address."
        }
    }
}
