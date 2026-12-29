import SwiftUI

struct TodoRow: View {
    let todo: Todo
    let now: Date
    let isPending: Bool
    let onToggle: () -> Void

    @State private var isHoveringCheckbox = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Button(action: onToggle) {
                Image(systemName: checkboxSymbol)
                    .font(.system(size: 16))
                    .foregroundStyle(isChecked || isHoveringCheckbox ? Color.accentColor : .secondary)
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(isPending)
            .onHover { isHoveringCheckbox = $0 }
            .accessibilityLabel("\(isCompleted ? "Décocher" : "Valider") \(String(title.characters))")

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .strikethrough(isChecked)
                    .foregroundStyle(isChecked ? .secondary : .primary)
                    .fixedSize(horizontal: false, vertical: true)
                if hasDetails { details }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 3)
    }

    private var isCompleted: Bool { todo.completedAt != nil }

    /// Shows the new state at once, while Todoist records it.
    private var isChecked: Bool { isCompleted != isPending }

    private var checkboxSymbol: String {
        if isChecked { return "checkmark.circle.fill" }
        return isHoveringCheckbox ? "checkmark.circle" : "circle"
    }

    private var title: AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        return (try? AttributedString(markdown: todo.title, options: options)) ?? AttributedString(todo.title)
    }

    private var dateText: String? {
        (todo.completedAt ?? todo.due)?.text(now: now, calendar: .current)
    }

    private var isOverdue: Bool {
        !isCompleted && (todo.due?.dayOffset(from: now, calendar: .current) ?? 0) < 0
    }

    private var hasDetails: Bool {
        dateText != nil || todo.projectName != nil || !todo.labels.isEmpty
    }

    private var details: some View {
        FlowLayout(spacing: 6) {
            if let dateText {
                Label(dateText, systemImage: isCompleted ? "checkmark" : "calendar")
                    .foregroundStyle(isOverdue ? Color.red : .secondary)
            }
            if let projectName = todo.projectName {
                Label(projectName, systemImage: "number").foregroundStyle(.secondary)
            }
            ForEach(todo.labels, id: \.name) { LabelChip(label: $0) }
        }
        .font(.caption)
        .labelStyle(CompactLabelStyle())
    }
}

private struct LabelChip: View {
    let label: Todo.Label

    var body: some View {
        let color = Color(todoist: label.color)
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(label.name).lineLimit(1)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 2)
        .background(color.opacity(0.18), in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Étiquette \(label.name)")
    }
}

private struct CompactLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 3) {
            configuration.icon.imageScale(.small)
            configuration.title.lineLimit(1)
        }
        .padding(.vertical, 2)
    }
}

extension Color {
    /// Palette from the Todoist API reference. Unknown names must show charcoal.
    private static let todoistPalette: [String: UInt32] = [
        "berry_red": 0xB8255F, "red": 0xDC4C3E, "orange": 0xC77100, "yellow": 0xB29104,
        "olive_green": 0x949C31, "lime_green": 0x65A33A, "green": 0x369307, "mint_green": 0x42A393,
        "teal": 0x148FAD, "sky_blue": 0x319DC0, "light_blue": 0x6988A4, "blue": 0x4180FF,
        "grape": 0x692EC2, "violet": 0xCA3FEE, "lavender": 0xA4698C, "magenta": 0xE05095,
        "salmon": 0xC9766F, "charcoal": 0x808080, "grey": 0x999999, "taupe": 0x8F7A69,
    ]
    private static let charcoal: UInt32 = 0x808080

    init(todoist name: String) {
        let hex = Self.todoistPalette[name] ?? Self.charcoal
        func channel(_ shift: UInt32) -> Double { Double((hex >> shift) & 0xFF) / 255 }
        self.init(red: channel(16), green: channel(8), blue: channel(0))
    }
}
