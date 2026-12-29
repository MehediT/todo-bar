import Foundation
import Synchronization
import Testing
@testable import TodoBar

final class MemoryTokenStore: TokenStore {
    private let token: Mutex<String?>
    init(_ token: String?) { self.token = Mutex(token) }
    func read() -> String? { token.withLock { $0 } }
    func save(_ new: String) { token.withLock { $0 = new } }
    func delete() { token.withLock { $0 = nil } }
}

final class FakeTodoist: TodoistService {
    private let snapshot: Mutex<TodoistSnapshot>
    private let failure: TodoistError?

    init(_ snapshot: TodoistSnapshot, failure: TodoistError? = nil) {
        self.snapshot = Mutex(snapshot)
        self.failure = failure
    }

    func fetchSnapshot(token: String) throws -> TodoistSnapshot {
        guard token == "good" else { throw TodoistError.invalidToken }
        return snapshot.withLock { $0 }
    }

    func closeTask(id: String, token: String) throws {
        if let failure { throw failure }
        snapshot.withLock { Self.move(id, from: \.tasks, to: \.completedTasks, in: &$0) }
    }

    func reopenTask(id: String, token: String) throws {
        if let failure { throw failure }
        snapshot.withLock { Self.move(id, from: \.completedTasks, to: \.tasks, in: &$0) }
    }

    private static func move(
        _ id: String,
        from source: WritableKeyPath<TodoistSnapshot, [TodoistTask]>,
        to destination: WritableKeyPath<TodoistSnapshot, [TodoistTask]>,
        in snapshot: inout TodoistSnapshot
    ) {
        guard let index = snapshot[keyPath: source].firstIndex(where: { $0.id == id }) else { return }
        let task = snapshot[keyPath: source].remove(at: index)
        snapshot[keyPath: destination].append(task)
    }
}

private let twoTasks = TodoistSnapshot(
    tasks: ["a", "b"].map { TodoistTask(id: $0, content: $0, projectId: "p", labels: [], addedAt: nil, due: nil) },
    completedTasks: [],
    projects: [],
    labels: []
)

@MainActor
struct TodoStoreTests {
    @Test func todoMovesBetweenBothLists() async {
        let store = TodoStore(service: FakeTodoist(twoTasks), tokenStore: MemoryTokenStore("good"))
        await store.refresh()
        await store.complete("a")
        #expect(store.snapshot?.tasks.map(\.id) == ["b"])
        #expect(store.snapshot?.completedTasks.map(\.id) == ["a"])
        await store.reopen("a")
        #expect(store.snapshot?.tasks.map(\.id) == ["b", "a"])
        #expect(store.snapshot?.completedTasks.isEmpty == true)
        #expect(store.pendingIDs.isEmpty)
    }

    @Test func todoStaysWhenTodoistFails() async {
        let service = FakeTodoist(twoTasks, failure: .unreachable)
        let store = TodoStore(service: service, tokenStore: MemoryTokenStore("good"))
        await store.refresh()
        await store.complete("a")
        #expect(store.snapshot?.tasks.count == 2)
        #expect(store.pendingIDs.isEmpty)
        #expect(store.errorMessage != nil)
    }

    @Test func onlyAWorkingKeyIsSaved() async {
        let tokens = MemoryTokenStore(nil)
        let store = TodoStore(service: FakeTodoist(twoTasks), tokenStore: tokens)
        await store.connect(with: "bad")
        #expect(!store.isConnected && tokens.read() == nil)
        await store.connect(with: " good\n")
        #expect(store.isConnected && tokens.read() == "good")
        store.disconnect()
        #expect(!store.isConnected && tokens.read() == nil && store.snapshot == nil)
    }
}
