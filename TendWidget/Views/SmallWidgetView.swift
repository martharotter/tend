import SwiftUI
import UIKit
import WidgetKit

struct SmallWidgetView: View {
    let items: [DueItem]

    private var hero: DueItem? { items.first }
    private var remaining: Int { max(0, items.count - 1) }

    var body: some View {
        Group {
            if let hero {
                heroOverlay(hero)
            } else {
                allCaughtUpContent
            }
        }
        .containerBackground(for: .widget) {
            heroBackground
        }
    }

    // Full-bleed background: photo + bottom scrim, or colour fallback
    @ViewBuilder
    private var heroBackground: some View {
        if let hero, let data = hero.heroThumbnailData, let img = UIImage(data: data) {
            ZStack(alignment: .bottom) {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
                LinearGradient(
                    colors: [.black.opacity(0.58), .black.opacity(0.0)],
                    startPoint: .bottom,
                    endPoint: .center
                )
            }
        } else if hero != nil {
            LinearGradient(
                colors: [Color.tendMoss, Color(red: 0.22, green: 0.38, blue: 0.20)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .overlay {
                Image(systemName: "leaf.fill")
                    .font(.system(size: 48))
                    .foregroundStyle(.white.opacity(0.18))
            }
        } else {
            Color.tendBackground
        }
    }

    // Content rendered above the full-bleed background
    @ViewBuilder
    private func heroOverlay(_ hero: DueItem) -> some View {
        VStack {
            Spacer()
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 3) {
                    Image(systemName: hero.taskType.sfSymbol)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                    Text(hero.plantName)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }

                Spacer()

                if remaining > 0 {
                    Text("+\(remaining)")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(.black.opacity(0.32))
                        .clipShape(Capsule())
                }
            }
        }
    }

    private var allCaughtUpContent: some View {
        VStack(spacing: 8) {
            Image(systemName: "leaf.fill")
                .font(.system(size: 34))
                .foregroundStyle(Color.tendGreenLight)
            Text("All caught up")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Color.tendGreen)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
