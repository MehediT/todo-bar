import Foundation
import Observation

@MainActor
@Observable
final class TodoStore {
    private(set) var snapshot: TodoistSnapshot?
    private(set) var completingIDs: Set<String> = []
    private(set) var errorMessage: String?
    private(set) var isLoading = false
    private(set) var isConnected = false

    private let service: any TodoistService
    private let tokenStore: any TokenStore
    private var token: String?
    private var latestRefresh = 0

    init(service: any TodoistService, tokenStore: any TokenStore) {
        self.service = service
        self.tokenStore = tokenStore
        do {
            token = try tokenStore.read()
            isConnected = token != nil
        } catch {
            errorMessage = "Le Trousseau refuse l'accès à la clé API."
        }
    }

    /// Checks the key with Todoist before saving it.
    func connect(with candidate: String) async {
        let candidate = candidate.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !candidate.isEmpty, !isLoading else { return }
        isLoading = true
        defer { isLoading = false }

        do {
            let fetched = try await service.fetchSnapshot(token: candidate)
            try tokenStore.save(candidate)
            token = candidate
            snapshot = fetched
            isConnected = true
            errorMessage = nil
        } catch {
            errorMessage = message(for: error)
        }
    }

    func disconnect() {
        do {
            try tokenStore.delete()
        } catch {
            errorMessage = message(for: error)
            return
        }
        latestRefresh += 1
        token = nil
        snapshot = nil
        completingIDs = []
        errorMessage = nil
        isLoading = false
        isConnected = false
    }

    func refresh() async {
        guard let token else { return }
        // Only the last refresh counts: an older answer could bring back a to-do completed since.
        latestRefresh += 1
        let refreshID = latestRefresh
        isLoading = true

        do {
            let fetched = try await service.fetchSnapshot(token: token)
            guard refreshID == latestRefresh else { return }
            snapshot = fetched
            errorMessage = nil
        } catch {
            guard refreshID == latestRefresh else { return }
            errorMessage = message(for: error)
        }
        isLoading = false
    }

    func complete(_ id: String) async {
        guard let token, completingIDs.insert(id).inserted else { return }

        do {
            try await service.closeTask(id: id, token: token)
        } catch {
            completingIDs.remove(id)
            errorMessage = "To-do non validé. \(message(for: error))"
            return
        }
        snapshot?.tasks.removeAll { $0.id == id }
        completingIDs.remove(id)
        // A recurring to-do comes back with its next date.
        await refresh()
    }

    private func message(for error: any Error) -> String {
        switch error {
        case let error as TodoistError: error.message
        case is KeychainError: "Le Trousseau refuse l'accès à la clé API."
        default: "Erreur inattendue."
        }
    }
}
