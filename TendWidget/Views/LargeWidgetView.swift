import SwiftUI
import UIKit
import WidgetKit

struct LargeWidgetView: View {
    let items: [DueItem]

    private let maxItems = 6
    private var display: [DueItem] { Array(items.prefix(maxItems)) }
    private var remaining: Int { max(0, items.count - maxItems) }

    var body: some View {
        Group {
            if items.isEmpty {
                allCaughtUpContent
            } else {
                dueContent
            }
        }
        .containerBackground(Color.tendBackground, for: .widget)
    }

    private var dueContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            let n = items.count
            Text("\(n) task\(n == 1 ? "" : "s") due today")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Color.tendGreen)
                .padding(.bottom, 8)

            Divider().padding(.bottom, 6)

            ForEach(Array(display.enumerated()), id: \.element.id) { idx, item in
                LargeTaskRow(item: item)
                if idx < display.count - 1 {
                    Divider().padding(.vertical, 5)
                }
            }

            if remaining > 0 {
                Divider().padding(.top, 5)
                Text("+\(remaining) more")
                    .font(.system(size: 12))
                    .foregroundStyle(Color.tendGreen.opacity(0.7))
                    .padding(.top, 6)
            }

            Spacer()
        }
        .padding(14)
    }

    private var allCaughtUpContent: some View {
        VStack(spacing: 14) {
            Image(systemName: "leaf.fill")
                .font(.system(size: 48))
                .foregroundStyle(Color.tendGreenLight)
            Text("All caught up — nothing due today 🌱")
                .font(.system(size: 15))
                .foregroundStyle(Color.tendGreen)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct LargeTaskRow: View {
    let item: DueItem

    private var daysOverdue: Int {
        let today = Calendar.current.startOfDay(for: .now)
        let itemDay = Calendar.current.startOfDay(for: item.nextDue)
        return Calendar.current.dateComponents([.day], from: itemDay, to: today).day ?? 0
    }

    private var overdueLabel: String {
        switch daysOverdue {
        case ..<1: return "Today"
        case 1:    return "1 day late"
        default:   return "\(daysOverdue) days late"
        }
    }

    private var overdueColor: Color {
        daysOverdue > 0 ? .red : Color(red: 0.85, green: 0.55, blue: 0.15)
    }

    var body: some View {
        HStack(spacing: 10) {
            Group {
                if let data = item.thumbnailData, let img = UIImage(data: data) {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFill()
                } else {
                    Color(red: 0.87, green: 0.92, blue: 0.83)
                        .overlay {
                            Image(systemName: "leaf.fill")
                                .font(.system(size: 13))
                                .foregroundStyle(Color.tendGreenLight)
                        }
                }
            }
            .frame(width: 36, height: 36)
            .clipShape(Circle())

            VStack(alignment: .leading, spacing: 1) {
                Text(item.plantName)
                    .font(.system(size: 14, weight: .semibold))
                    .lineLimit(1)
                HStack(spacing: 4) {
                    Image(systemName: item.taskType.sfSymbol)
                        .font(.system(size: 11))
                        .foregroundStyle(item.taskType.color)
                    Text(item.taskType.displayName)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            Text(overdueLabel)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(overdueColor)
        }
    }
}
