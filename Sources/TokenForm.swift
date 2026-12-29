import SwiftUI

struct TokenForm: View {
    private static let settingsURL = URL(string: "https://app.todoist.com/app/settings/integrations/developer")!

    let store: TodoStore
    @State private var token = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Connecter Todoist").font(.headline)
            Text("Colle ta clé API. Elle reste dans le Trousseau de ce Mac.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            SecureField("Clé API", text: $token)
                .textFieldStyle(.roundedBorder)
                .onSubmit(connect)
            if let message = store.errorMessage {
                Text(message)
                    .font(.callout)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Link("Trouver ma clé", destination: Self.settingsURL)
                Spacer()
                Button("Quitter") { NSApp.terminate(nil) }
                Button(store.isLoading ? "Connexion..." : "Connecter", action: connect)
                    .buttonStyle(.borderedProminent)
                    .disabled(token.isEmpty || store.isLoading)
            }
        }
        .padding(14)
    }

    private func connect() {
        Task {
            await store.connect(with: token)
            if store.isConnected { token = "" }
        }
    }
}
