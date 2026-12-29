import Foundation

struct TodoistTask: Decodable, Sendable {
    struct Due: Decodable, Sendable {
        let date: String
    }

    let id: String
    let content: String
    let projectId: String
    let labels: [String]
    let addedAt: String?
    let due: Due?
    var completedAt: String?
}

struct TodoistProject: Decodable, Sendable {
    let id: String
    let name: String
    let inboxProject: Bool?
}

struct TodoistLabel: Decodable, Sendable {
    let name: String
    let color: String
}

struct TodoistSnapshot: Sendable {
    var tasks: [TodoistTask]
    var completedTasks: [TodoistTask]
    let projects: [TodoistProject]
    let labels: [TodoistLabel]
}
