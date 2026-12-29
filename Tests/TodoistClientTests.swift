import Foundation
import Testing
@testable import TodoBar

private final class StubProtocol: URLProtocol {
    nonisolated(unsafe) static var respond: (URLRequest) -> (Int, String) = { _ in (500, "") }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}
    override func startLoading() {
        let (status, body) = Self.respond(request)
        let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}

@Suite(.serialized)
struct TodoistClientTests {
    private let client: TodoistClient = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubProtocol.self]
        return TodoistClient(session: URLSession(configuration: configuration))
    }()

    @Test func readsEveryPage() async throws {
        StubProtocol.respond = { request in
            #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer key")
            let url = request.url!.absoluteString
            if url.contains("/api/v1/tasks/completed/by_completion_date?since=") {
                let task = #"{"id":"3","content":"t","project_id":"p","labels":[],"completed_at":"2026-12-29T09:00:00Z"}"#
                return (200, #"{"items":[\#(task)],"next_cursor":null}"#)
            }
            guard url.contains("/api/v1/tasks") else { return (200, #"{"results":[],"next_cursor":null}"#) }
            let isSecondPage = url.contains("cursor=next")
            let task = #"{"id":"\#(isSecondPage ? 2 : 1)","content":"t","project_id":"p","labels":["a"],"added_at":"2026-12-29T09:00:00.1Z","due":{"date":"2026-12-29","is_recurring":false}}"#
            return (200, #"{"results":[\#(task)],"next_cursor":\#(isSecondPage ? "null" : #""next""#)}"#)
        }
        let snapshot = try await client.fetchSnapshot(token: "key")
        #expect(snapshot.tasks.map(\.id) == ["1", "2"])
        #expect(snapshot.completedTasks.map(\.completedAt) == ["2026-12-29T09:00:00Z"])
        #expect(snapshot.tasks.first?.due?.date == "2026-12-29")
    }

    @Test(arguments: ["close", "reopen"])
    func changesTheRightTask(action: String) async throws {
        StubProtocol.respond = { request in
            #expect(request.httpMethod == "POST")
            #expect(request.url?.absoluteString == "https://api.todoist.com/api/v1/tasks/abc/\(action)")
            return (204, "")
        }
        if action == "close" {
            try await client.closeTask(id: "abc", token: "key")
        } else {
            try await client.reopenTask(id: "abc", token: "key")
        }
    }

    @Test func refusedKeyIsReported() async {
        StubProtocol.respond = { _ in (401, "") }
        await #expect(throws: TodoistError.invalidToken) { try await client.fetchSnapshot(token: "key") }
    }
}
