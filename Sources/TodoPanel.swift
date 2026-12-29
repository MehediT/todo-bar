import SwiftUI

enum TodoFilter {
    case active, completed
}

struct TodoPanel: View {
    private static let width: CGFloat = 340

    let store: TodoStore
    @State var filter = TodoFilter.active

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if store.isConnected {
                PanelHeader(store: store, filter: $filter)
                Divider()
                if let message = store.errorMessage { ErrorBanner(message: message) }
                TodoList(store: store, filter: filter)
            } else {
                TokenForm(store: store)
            }
        }
        .frame(width: Self.width)
        .environment(\.locale, Locale(identifier: "fr_FR"))
    }
}

private struct PanelHeader: View {
    let store: TodoStore
    @Binding var filter: TodoFilter

    var body: some View {
        HStack(spacing: 10) {
            Picker("Afficher", selection: $filter) {
                Text("À faire").tag(TodoFilter.active)
                Text("Faits").tag(TodoFilter.completed)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
            Spacer()
            if store.isLoading { ProgressView().controlSize(.small) }
            Button("Actualiser", systemImage: "arrow.clockwise") {
                Task { await store.refresh() }
            }
            .disabled(store.isLoading)
            Menu("Options", systemImage: "ellipsis") {
                Button("Oublier la clé API", action: store.disconnect)
                Button("Quitter") { NSApp.terminate(nil) }
            }
            .menuStyle(.button)
            .menuIndicator(.hidden)
            .fixedSize()
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}

struct ErrorBanner: View {
    let message: String

    var body: some View {
        Label(message, systemImage: "exclamationmark.triangle.fill")
            .font(.callout)
            .foregroundStyle(.red)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
    }
}

private struct TodoList: View {
    private static let maxHeight: CGFloat = 520

    let store: TodoStore
    let filter: TodoFilter
    @State private var contentHeight: CGFloat = 0

    var body: some View {
        if let snapshot = store.snapshot {
            switch filter {
            case .active: activeList(makeSections(from: snapshot, now: .now, calendar: .current))
            case .completed: completedList(makeCompletedTodos(from: snapshot, calendar: .current))
            }
        } else if store.isLoading {
            placeholder("Chargement...")
        }
    }

    @ViewBuilder
    private func activeList(_ sections: [TodoSection]) -> some View {
        if sections.isEmpty {
            placeholder("Rien à faire.")
        } else {
            scroll {
                ForEach(sections) { TodoSectionView(section: $0, store: store) }
            }
        }
    }

    @ViewBuilder
    private func completedList(_ todos: [Todo]) -> some View {
        if todos.isEmpty {
            placeholder("Rien de fait ces 12 dernières semaines.")
        } else {
            scroll {
                TodoRows(todos: todos, store: store).padding(.horizontal, 14)
            }
        }
    }

    private func scroll(@ViewBuilder content: () -> some View) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14, content: content)
                .padding(.vertical, 12)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        }
        // A scroll view has no natural height, so the panel follows its content up to a limit.
        .frame(height: min(contentHeight, Self.maxHeight))
    }

    private func placeholder(_ text: String) -> some View {
        Text(text)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 28)
    }
}

private struct TodoSectionView: View {
    let section: TodoSection
    let store: TodoStore

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(section.kind.title)
                Spacer()
                Text("\(section.todos.count)").monospacedDigit()
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.bottom, 2)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)

            TodoRows(todos: section.todos, store: store)
        }
        .padding(.horizontal, 14)
    }
}

private struct TodoRows: View {
    let todos: [Todo]
    let store: TodoStore

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(todos) { todo in
                TodoRow(todo: todo, now: .now, isPending: store.pendingIDs.contains(todo.id)) {
                    Task { await toggle(todo) }
                }
            }
        }
    }

    private func toggle(_ todo: Todo) async {
        if todo.completedAt == nil {
            await store.complete(todo.id)
        } else {
            await store.reopen(todo.id)
        }
    }
}
