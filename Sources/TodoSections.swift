import Foundation

struct Todo: Identifiable, Equatable {
    struct Label: Equatable {
        let name: String
        let color: String
    }

    let id: String
    let title: String
    let labels: [Label]
    let due: TaskDate?
    let completedAt: TaskDate?
    let projectName: String?
    let createdAt: Date
}

struct TodoSection: Identifiable, Equatable {
    enum Kind: CaseIterable {
        case today, inbox, other

        var title: String {
            switch self {
            case .today: "Aujourd'hui"
            case .inbox: "Boîte de réception"
            case .other: "Autres projets"
            }
        }
    }

    let kind: Kind
    let todos: [Todo]
    var id: Kind { kind }
}

/// Today (with overdue to-dos) first, then the inbox, then the rest. Newest first in each section.
func makeSections(from snapshot: TodoistSnapshot, now: Date, calendar: Calendar) -> [TodoSection] {
    let builder = TodoBuilder(snapshot: snapshot, calendar: calendar)
    let entries = snapshot.tasks.map { task -> (kind: TodoSection.Kind, todo: Todo) in
        let todo = builder.todo(from: task)
        let isForToday = todo.due.map { $0.dayOffset(from: now, calendar: calendar) <= 0 } ?? false
        return (isForToday ? .today : builder.isInInbox(task) ? .inbox : .other, todo)
    }

    return TodoSection.Kind.allCases.compactMap { kind in
        let todos = entries.filter { $0.kind == kind }.map(\.todo).sorted { $0.createdAt > $1.createdAt }
        return todos.isEmpty ? nil : TodoSection(kind: kind, todos: todos)
    }
}

/// Last completed first.
func makeCompletedTodos(from snapshot: TodoistSnapshot, calendar: Calendar) -> [Todo] {
    let builder = TodoBuilder(snapshot: snapshot, calendar: calendar)
    return snapshot.completedTasks.map(builder.todo).sorted {
        ($0.completedAt?.date ?? .distantPast) > ($1.completedAt?.date ?? .distantPast)
    }
}

private struct TodoBuilder {
    private let projects: [String: TodoistProject]
    private let colors: [String: String]
    private let calendar: Calendar

    init(snapshot: TodoistSnapshot, calendar: Calendar) {
        projects = Dictionary(snapshot.projects.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        colors = Dictionary(snapshot.labels.map { ($0.name, $0.color) }, uniquingKeysWith: { first, _ in first })
        self.calendar = calendar
    }

    func isInInbox(_ task: TodoistTask) -> Bool {
        projects[task.projectId]?.inboxProject == true
    }

    func todo(from task: TodoistTask) -> Todo {
        Todo(
            id: task.id,
            title: task.content,
            labels: task.labels.map { Todo.Label(name: $0, color: colors[$0] ?? "charcoal") },
            due: task.due.flatMap { TaskDate($0.date, calendar: calendar) },
            completedAt: task.completedAt.flatMap(parseTimestamp).map(TaskDate.init(completedAt:)),
            projectName: isInInbox(task) ? nil : projects[task.projectId]?.name,
            createdAt: task.addedAt.flatMap(parseTimestamp) ?? .distantPast
        )
    }
}
