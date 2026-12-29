import Foundation

struct Todo: Identifiable, Equatable {
    struct Label: Equatable {
        let name: String
        let color: String
    }

    let id: String
    let title: String
    let labels: [Label]
    let due: DueDate?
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
    let projects = Dictionary(snapshot.projects.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    let colors = Dictionary(snapshot.labels.map { ($0.name, $0.color) }, uniquingKeysWith: { first, _ in first })

    let entries = snapshot.tasks.map { task -> (kind: TodoSection.Kind, todo: Todo) in
        let project = projects[task.projectId]
        let isInbox = project?.inboxProject == true
        let due = task.due.flatMap { DueDate($0.date, calendar: calendar) }
        let isForToday = due.map { $0.dayOffset(from: now, calendar: calendar) <= 0 } ?? false
        let todo = Todo(
            id: task.id,
            title: task.content,
            labels: task.labels.map { Todo.Label(name: $0, color: colors[$0] ?? "charcoal") },
            due: due,
            projectName: isInbox ? nil : project?.name,
            createdAt: task.addedAt.flatMap(parseTimestamp) ?? .distantPast
        )
        return (isForToday ? .today : isInbox ? .inbox : .other, todo)
    }

    return TodoSection.Kind.allCases.compactMap { kind in
        let todos = entries.filter { $0.kind == kind }.map(\.todo).sorted { $0.createdAt > $1.createdAt }
        return todos.isEmpty ? nil : TodoSection(kind: kind, todos: todos)
    }
}
