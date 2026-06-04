import SwiftUI
import UIKit
import WidgetKit

struct MediumWidgetView: View {
    let items: [DueItem]

    private let maxCards = 3
    private var display: [DueItem] { Array(items.prefix(maxCards)) }
    private var remaining: Int { max(0, items.count - maxCards) }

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
        VStack(alignment: .leading, spacing: 10) {
            Text(headerText)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Color.tendGreen)
                .textCase(.uppercase)
                .tracking(0.5)

            HStack(alignment: .top, spacing: 10) {
                ForEach(display) { item in
                    MediumPlantCard(item: item)
                }

                if remaining > 0 {
                    VStack(spacing: 4) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 11)
                                .fill(Color.tendGreenLight.opacity(0.18))
                                .frame(width: 62, height: 62)
                            Text("+\(remaining)")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundStyle(Color.tendGreen)
                        }
                        Text("more")
                            .font(.system(size: 10))
                            .foregroundStyle(Color.tendGreen.opacity(0.75))
                    }
                }

                Spacer()
            }
        }
        .padding(14)
    }

    private var headerText: String {
        let n = items.count
        return "\(n) task\(n == 1 ? "" : "s") due today"
    }

    private var allCaughtUpContent: some View {
        VStack(spacing: 8) {
            Image(systemName: "leaf.fill")
                .font(.system(size: 26))
                .foregroundStyle(Color.tendGreenLight)
            Text("All caught up — nothing due today 🌱")
                .font(.system(size: 12))
                .foregroundStyle(Color.tendGreen)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct MediumPlantCard: View {
    let item: DueItem

    var body: some View {
        VStack(spacing: 5) {
            ZStack(alignment: .bottomTrailing) {
                Group {
                    if let data = item.thumbnailData, let img = UIImage(data: data) {
                        Image(uiImage: img)
                            .resizable()
                            .scaledToFill()
                    } else {
                        Color(red: 0.87, green: 0.92, blue: 0.83)
                            .overlay {
                                Image(systemName: "leaf.fill")
                                    .font(.system(size: 22))
                                    .foregroundStyle(Color.tendGreenLight.opacity(0.8))
                            }
                    }
                }
                .frame(width: 62, height: 62)
                .clipShape(RoundedRectangle(cornerRadius: 11))

                Image(systemName: item.taskType.sfSymbol)
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(4)
                    .background(item.taskType.color)
                    .clipShape(Circle())
                    .padding(3)
            }

            Text(item.plantName)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .frame(maxWidth: 70)
        }
    }
}
