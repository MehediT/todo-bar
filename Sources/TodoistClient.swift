import Foundation

enum TodoistError: Error, Equatable {
    case invalidToken
    case unreachable
    case unexpectedStatus(Int)
    case unreadableResponse

    var message: String {
        switch self {
        case .invalidToken: "Todoist refuse la clé API."
        case .unreachable: "Todoist est injoignable. Vérifie ta connexion."
        case .unexpectedStatus(let status): "Todoist a répondu par une erreur (\(status))."
        case .unreadableResponse: "La réponse de Todoist est illisible."
        }
    }
}

protocol TodoistService: Sendable {
    func fetchSnapshot(token: String) async throws -> TodoistSnapshot
    func closeTask(id: String, token: String) async throws
    func reopenTask(id: String, token: String) async throws
}

struct TodoistClient: TodoistService {
    private struct Page<Item: Decodable>: Decodable {
        // Completed tasks come under "items", every other list under "results".
        let results: [Item]?
        let items: [Item]?
        let nextCursor: String?
    }

    private static let baseURL = URL(string: "https://api.todoist.com/api/v1")!
    private static let pageSize = "200"
    private static let timeout: TimeInterval = 10
    private static let day: TimeInterval = 24 * 60 * 60
    /// Todoist refuses a range of more than 3 months.
    private static let completedHistory = 84 * day

    let session: URLSession

    /// Ephemeral, so that no to-do is written to a cache on disk.
    init(session: URLSession = URLSession(configuration: .ephemeral)) {
        self.session = session
    }

    func fetchSnapshot(token: String) async throws -> TodoistSnapshot {
        async let tasks: [TodoistTask] = fetchAll("tasks", token: token)
        async let completed: [TodoistTask] = fetchAll(
            "tasks/completed/by_completion_date", query: completedRange(), token: token
        )
        async let projects: [TodoistProject] = fetchAll("projects", token: token)
        async let labels: [TodoistLabel] = fetchAll("labels", token: token)
        return try await TodoistSnapshot(
            tasks: tasks, completedTasks: completed, projects: projects, labels: labels
        )
    }

    func closeTask(id: String, token: String) async throws {
        let url = Self.baseURL.appending(components: "tasks", id, "close")
        _ = try await send(url, method: "POST", token: token)
    }

    func reopenTask(id: String, token: String) async throws {
        let url = Self.baseURL.appending(components: "tasks", id, "reopen")
        _ = try await send(url, method: "POST", token: token)
    }

    private func completedRange() -> [URLQueryItem] {
        // Ends tomorrow, so that a clock running late does not hide the latest to-dos.
        let end = Date.now.addingTimeInterval(Self.day)
        let start = Date.now.addingTimeInterval(-Self.completedHistory)
        return [
            URLQueryItem(name: "since", value: start.formatted(.iso8601)),
            URLQueryItem(name: "until", value: end.formatted(.iso8601)),
        ]
    }

    private func fetchAll<Item: Decodable>(
        _ resource: String,
        query filters: [URLQueryItem] = [],
        token: String
    ) async throws -> [Item] {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        var items: [Item] = []
        var cursor: String?

        repeat {
            var query = filters + [URLQueryItem(name: "limit", value: Self.pageSize)]
            if let cursor { query.append(URLQueryItem(name: "cursor", value: cursor)) }
            let url = Self.baseURL.appending(path: resource).appending(queryItems: query)
            let data = try await send(url, method: "GET", token: token)
            guard let page = try? decoder.decode(Page<Item>.self, from: data),
                  let pageItems = page.results ?? page.items else {
                throw TodoistError.unreadableResponse
            }
            items += pageItems
            cursor = page.nextCursor
        } while cursor != nil

        return items
    }

    private func send(_ url: URL, method: String, token: String) async throws -> Data {
        var request = URLRequest(url: url, timeoutInterval: Self.timeout)
        request.httpMethod = method
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch is URLError {
            throw TodoistError.unreachable
        }

        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        switch status {
        case 200..<300: return data
        case 401, 403: throw TodoistError.invalidToken
        default: throw TodoistError.unexpectedStatus(status)
        }
    }
}
