import Foundation
import Observation

@MainActor
@Observable
final class TodoStore {
    private(set) var snapshot: TodoistSnapshot?
    private(set) var pendingIDs: Set<String> = []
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
        pendingIDs = []
        errorMessage = nil
        isLoading = false
        isConnected = false
    }

    func refresh() async {
        guard let token else { return }
        // Only the last refresh counts: an older answer could undo a change made since.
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
        await change(id, failure: "To-do non validé.") { [service] in
            try await service.closeTask(id: id, token: $0)
        }
    }

    func reopen(_ id: String) async {
        await change(id, failure: "To-do non décoché.") { [service] in
            try await service.reopenTask(id: id, token: $0)
        }
    }

    private func change(
        _ id: String,
        failure: String,
        request: (_ token: String) async throws -> Void
    ) async {
        guard let token, pendingIDs.insert(id).inserted else { return }
        defer { pendingIDs.remove(id) }

        do {
            try await request(token)
        } catch {
            errorMessage = "\(failure) \(message(for: error))"
            return
        }
        snapshot?.tasks.removeAll { $0.id == id }
        snapshot?.completedTasks.removeAll { $0.id == id }
        // The refresh puts it in the other list. A recurring to-do comes back with its next date.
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
