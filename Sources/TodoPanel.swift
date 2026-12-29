import SwiftUI

struct TodoPanel: View {
    private static let width: CGFloat = 340

    let store: TodoStore

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if store.isConnected {
                PanelHeader(store: store)
                Divider()
                if let message = store.errorMessage { ErrorBanner(message: message) }
                TodoList(store: store)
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

    var body: some View {
        HStack(spacing: 10) {
            Text("To-dos").font(.headline)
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
    @State private var contentHeight: CGFloat = 0

    var body: some View {
        if let snapshot = store.snapshot {
            let now = Date.now
            let sections = makeSections(from: snapshot, now: now, calendar: .current)
            if sections.isEmpty {
                placeholder("Rien à faire.")
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(sections) { TodoSectionView(section: $0, now: now, store: store) }
                    }
                    .padding(.vertical, 12)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
                }
                // A scroll view has no natural height, so the panel follows its content up to a limit.
                .frame(height: min(contentHeight, Self.maxHeight))
            }
        } else if store.isLoading {
            placeholder("Chargement...")
        }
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
    let now: Date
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

            ForEach(section.todos) { todo in
                TodoRow(todo: todo, now: now, isCompleting: store.completingIDs.contains(todo.id)) {
                    Task { await store.complete(todo.id) }
                }
            }
        }
        .padding(.horizontal, 14)
    }
}
