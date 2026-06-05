import SwiftUI

struct PlantCardView: View {
    let plant: Plant

    private var primaryPhoto: UIImage? {
        guard let data = (plant.photos ?? []).min(by: { $0.sortOrder < $1.sortOrder })?.imageData else { return nil }
        return UIImage(data: data)
    }

    private var dueTasks: [CareTask] {
        (plant.careTasks ?? []).filter { $0.isDueOrOverdue && $0.isEnabled }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Photo
            ZStack(alignment: .topTrailing) {
                if let img = primaryPhoto {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFill()
                        .frame(height: 140)
                        .clipped()
                } else {
                    Rectangle()
                        .fill(Color.tendBackground)
                        .frame(height: 140)
                        .overlay {
                            Image(systemName: "leaf.fill")
                                .font(.system(size: 36))
                                .foregroundStyle(Color.tendGreenLight.opacity(0.6))
                        }
                }

                // Overdue badge
                if !dueTasks.isEmpty {
                    Text("\(dueTasks.count)")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(dueTasks.contains(where: { $0.isOverdue }) ? Color.red : Color(red: 0.85, green: 0.55, blue: 0.15))
                        .clipShape(Capsule())
                        .padding(8)
                }
            }

            // Plant info
            VStack(alignment: .leading, spacing: 4) {
                Text(plant.name)
                    .font(.system(size: 15, weight: .semibold))
                    .lineLimit(1)

                Text(plant.speciesName)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                HStack(spacing: 4) {
                    Image(systemName: plant.isIndoor ? "house.fill" : "sun.max.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(Color.tendGreen)
                    Text(plant.location.isEmpty ? (plant.isIndoor ? "Indoor" : "Outdoor") : plant.location)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .padding(10)
        }
        .tendCard()
    }
}
