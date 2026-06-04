import SwiftUI
import WidgetKit
import SwiftData

// TODO: Add per-plant filtering in a future version.
// Replace StaticConfiguration with IntentConfiguration using an AppIntent
// that exposes an isIndoor: Bool parameter (or a location string) for
// indoor / outdoor filtering.

struct TendWidgetEntry: TimelineEntry {
    let date: Date
    let items: [DueItem]
}

// MARK: - Timeline provider

struct TendTodayProvider: TimelineProvider {
    func placeholder(in context: Context) -> TendWidgetEntry {
        TendWidgetEntry(date: .now, items: PreviewSampleData.dueItems)
    }

    func getSnapshot(in context: Context, completion: @escaping (TendWidgetEntry) -> Void) {
        let items = (try? loadItems()) ?? []
        completion(TendWidgetEntry(date: .now, items: items))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TendWidgetEntry>) -> Void) {
        do {
            let container = makeSharedModelContainer()
            let ctx = ModelContext(container)
            let items = try DueItemsLoader.load(from: ctx)
            let refresh = nextRefreshDate(context: ctx)
            completion(Timeline(entries: [TendWidgetEntry(date: .now, items: items)], policy: .after(refresh)))
        } catch {
            let fallback = Date.now.addingTimeInterval(3600)
            completion(Timeline(entries: [TendWidgetEntry(date: .now, items: [])], policy: .after(fallback)))
        }
    }

    private func loadItems() throws -> [DueItem] {
        let container = makeSharedModelContainer()
        return try DueItemsLoader.load(from: ModelContext(container))
    }

    // Refresh at the earlier of: start of tomorrow, or any task becoming due in the next 24 h.
    private func nextRefreshDate(context ctx: ModelContext) -> Date {
        let cal = Calendar.current
        let tomorrow = cal.startOfDay(for: cal.date(byAdding: .day, value: 1, to: .now)!)
        let next24h = Date.now.addingTimeInterval(86400)

        guard let tasks = try? ctx.fetch(FetchDescriptor<CareTask>()) else { return tomorrow }

        let nextUpcoming = tasks
            .compactMap { $0.nextDue }
            .filter { $0 > .now && $0 <= next24h }
            .min()

        return min(nextUpcoming ?? tomorrow, tomorrow)
    }
}

// MARK: - Entry view dispatcher

struct TendWidgetEntryView: View {
    let entry: TendWidgetEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .systemSmall:
            SmallWidgetView(items: entry.items)
        case .systemMedium:
            MediumWidgetView(items: entry.items)
        case .systemLarge:
            LargeWidgetView(items: entry.items)
        case .accessoryCircular:
            CircularAccessoryView(count: entry.items.count)
        case .accessoryRectangular:
            RectangularAccessoryView(items: entry.items)
        case .accessoryInline:
            InlineAccessoryView(items: entry.items)
        default:
            MediumWidgetView(items: entry.items)
        }
    }
}

// MARK: - Widget definition

struct TendTodayWidget: Widget {
    let kind = "TendTodayWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: TendTodayProvider()) { entry in
            TendWidgetEntryView(entry: entry)
                .widgetURL(URL(string: "tend://dashboard"))
        }
        .configurationDisplayName("Tend Today")
        .description("See what plants need care today.")
        .supportedFamilies([
            .systemSmall, .systemMedium, .systemLarge,
            .accessoryCircular, .accessoryRectangular, .accessoryInline,
        ])
    }
}

// MARK: - Previews (a = several items, b = one item, c = all caught up)

#Preview("Small — a", as: .systemSmall) {
    TendTodayWidget()
} timeline: {
    TendWidgetEntry(date: .now, items: PreviewSampleData.dueItems)
}
#Preview("Small — b", as: .systemSmall) {
    TendTodayWidget()
} timeline: {
    TendWidgetEntry(date: .now, items: PreviewSampleData.singleItem)
}
#Preview("Small — c", as: .systemSmall) {
    TendTodayWidget()
} timeline: {
    TendWidgetEntry(date: .now, items: PreviewSampleData.empty)
}

#Preview("Medium — a", as: .systemMedium) {
    TendTodayWidget()
} timeline: {
    TendWidgetEntry(date: .now, items: PreviewSampleData.dueItems)
}
#Preview("Medium — b", as: .systemMedium) {
    TendTodayWidget()
} timeline: {
    TendWidgetEntry(date: .now, items: PreviewSampleData.singleItem)
}
#Preview("Medium — c", as: .systemMedium) {
    TendTodayWidget()
} timeline: {
    TendWidgetEntry(date: .now, items: PreviewSampleData.empty)
}

#Preview("Large — a", as: .systemLarge) {
    TendTodayWidget()
} timeline: {
    TendWidgetEntry(date: .now, items: PreviewSampleData.dueItems)
}
#Preview("Large — b", as: .systemLarge) {
    TendTodayWidget()
} timeline: {
    TendWidgetEntry(date: .now, items: PreviewSampleData.singleItem)
}
#Preview("Large — c", as: .systemLarge) {
    TendTodayWidget()
} timeline: {
    TendWidgetEntry(date: .now, items: PreviewSampleData.empty)
}

#Preview("Circular — a", as: .accessoryCircular) {
    TendTodayWidget()
} timeline: {
    TendWidgetEntry(date: .now, items: PreviewSampleData.dueItems)
}
#Preview("Circular — c", as: .accessoryCircular) {
    TendTodayWidget()
} timeline: {
    TendWidgetEntry(date: .now, items: PreviewSampleData.empty)
}

#Preview("Rectangular — a", as: .accessoryRectangular) {
    TendTodayWidget()
} timeline: {
    TendWidgetEntry(date: .now, items: PreviewSampleData.dueItems)
}
#Preview("Rectangular — c", as: .accessoryRectangular) {
    TendTodayWidget()
} timeline: {
    TendWidgetEntry(date: .now, items: PreviewSampleData.empty)
}

#Preview("Inline — a", as: .accessoryInline) {
    TendTodayWidget()
} timeline: {
    TendWidgetEntry(date: .now, items: PreviewSampleData.dueItems)
}
#Preview("Inline — c", as: .accessoryInline) {
    TendTodayWidget()
} timeline: {
    TendWidgetEntry(date: .now, items: PreviewSampleData.empty)
}
