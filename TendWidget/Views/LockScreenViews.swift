import SwiftUI
import WidgetKit

// MARK: - accessoryCircular

struct CircularAccessoryView: View {
    let count: Int

    var body: some View {
        ZStack {
            AccessoryWidgetBackground()
            if count > 0 {
                VStack(spacing: 0) {
                    Image(systemName: "leaf.fill")
                        .font(.system(size: 13, weight: .semibold))
                    Text("\(count)")
                        .font(.system(size: 13, weight: .bold))
                        .minimumScaleFactor(0.6)
                }
                .widgetAccentable()
            } else {
                Image(systemName: "leaf.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .widgetAccentable()
            }
        }
    }
}

// MARK: - accessoryRectangular

struct RectangularAccessoryView: View {
    let items: [DueItem]

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: "leaf.fill")
                .font(.system(size: 12))
                .widgetAccentable()
            Text(summaryText)
                .font(.system(size: 13, weight: .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }

    private var summaryText: String {
        guard !items.isEmpty else { return "All caught up" }
        let n = items.count
        let grouped = Dictionary(grouping: items, by: { $0.taskType })
        let dominant = grouped.max(by: { $0.value.count < $1.value.count })

        if grouped.count == 1, let taskType = dominant?.key {
            return "\(n) plant\(n == 1 ? "" : "s") need \(taskType.displayName.lowercased())"
        }
        if let (taskType, entries) = dominant, entries.count > n / 2 {
            return "\(n) tasks — mostly \(taskType.displayName.lowercased())"
        }
        return "\(n) tasks due today"
    }
}

// MARK: - accessoryInline

struct InlineAccessoryView: View {
    let items: [DueItem]

    var body: some View {
        Label(inlineText, systemImage: "leaf.fill")
    }

    private var inlineText: String {
        guard !items.isEmpty else { return "All caught up" }
        let n = items.count
        let grouped = Dictionary(grouping: items, by: { $0.taskType })
        let dominant = grouped.max(by: { $0.value.count < $1.value.count })

        if grouped.count == 1, let taskType = dominant?.key {
            return "\(n) need \(taskType.displayName.lowercased())"
        }
        if let (taskType, entries) = dominant, entries.count > n / 2 {
            return "\(n) need \(taskType.displayName.lowercased())"
        }
        return "\(n) tasks due today"
    }
}
