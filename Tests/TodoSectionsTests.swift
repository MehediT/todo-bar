import Foundation
import Testing
@testable import TodoBar

private let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
    return calendar
}()
private let now = parseTimestamp("2026-12-29T10:00:00Z")!

private func task(_ id: String, project: String = "inbox", added: String, due: String? = nil) -> TodoistTask {
    TodoistTask(id: id, content: id, projectId: project, labels: ["Maison", "inconnue"], addedAt: added,
                due: due.map { TodoistTask.Due(date: $0) })
}

private func sections(_ tasks: [TodoistTask]) -> [TodoSection] {
    let projects = [
        TodoistProject(id: "inbox", name: "Inbox", inboxProject: true),
        TodoistProject(id: "work", name: "Travail", inboxProject: nil),
    ]
    let snapshot = TodoistSnapshot(tasks: tasks, completedTasks: [], projects: projects, labels: [TodoistLabel(name: "Maison", color: "blue")])
    return makeSections(from: snapshot, now: now, calendar: calendar)
}

@Test func todayComesFirstThenInboxThenOtherProjects() {
    let result = sections([
        task("other", project: "work", added: "2026-12-29T09:00:00Z"),
        task("inbox", added: "2026-12-28T09:00:00Z"),
        task("today", project: "work", added: "2026-12-01T09:00:00Z", due: "2026-12-29"),
        task("overdue", added: "2026-12-02T09:00:00Z", due: "2026-12-20"),
        task("future", added: "2026-12-03T09:00:00Z", due: "2026-12-30"),
    ])
    #expect(result.map(\.kind) == [.today, .inbox, .other])
    #expect(result.map { $0.todos.map(\.id) } == [["overdue", "today"], ["inbox", "future"], ["other"]])
}

@Test func newestIsFirstEvenWithinTheSameSecond() {
    let result = sections([
        task("old", added: "2026-12-29T09:00:00Z"),
        task("newest", added: "2026-12-29T09:00:00.900000Z"),
        task("middle", added: "2026-12-29T09:00:00.100000Z"),
    ])
    #expect(result.first?.todos.map(\.id) == ["newest", "middle", "old"])
}

@Test func labelsKeepTheirColorAndUnknownOnesAreCharcoal() {
    let todo = sections([task("a", project: "work", added: "2026-12-29T09:00:00Z")]).first?.todos.first
    #expect(todo?.labels.map(\.color) == ["blue", "charcoal"])
    #expect(todo?.projectName == "Travail")
}

@Test(arguments: [
    ("2026-12-29", nil),
    ("2026-12-29T14:30:00", "14:30"),
    ("2026-12-29T13:30:00.000000Z", "14:30"),
    ("2026-12-28", "Hier"),
    ("2026-12-30T08:05:00", "Demain 08:05"),
    // 23:30 UTC is already the next day in Paris.
    ("2026-12-29T23:30:00Z", "Demain 00:30"),
    ("2026-12-20", "20 déc."),
    ("2027-01-05", "5 janv. 2027"),
] as [(String, String?)])
func dueDateIsReadable(raw: String, expected: String?) {
    #expect(TaskDate(raw, calendar: calendar)?.text(now: now, calendar: calendar) == expected)
}

@Test func lastCompletedIsFirst() {
    func done(_ id: String, _ completedAt: String) -> TodoistTask {
        TodoistTask(id: id, content: id, projectId: "p", labels: [], addedAt: nil, due: nil, completedAt: completedAt)
    }
    let snapshot = TodoistSnapshot(
        tasks: [],
        completedTasks: [
            done("yesterday", "2026-12-28T20:00:00Z"),
            done("latest", "2026-12-29T09:30:00.5Z"),
            done("before", "2026-12-29T09:30:00.1Z"),
        ],
        projects: [],
        labels: []
    )
    let todos = makeCompletedTodos(from: snapshot, calendar: calendar)
    #expect(todos.map(\.id) == ["latest", "before", "yesterday"])
    #expect(todos.map { $0.completedAt?.text(now: now, calendar: calendar) } == ["10:30", "10:30", "Hier 21:00"])
}
