import Foundation
import SwiftData

struct DueItem: Identifiable {
    let id: UUID
    let plantName: String
    let taskType: CareTaskType
    let nextDue: Date
    let thumbnailData: Data?
    let heroThumbnailData: Data?
}

struct DueItemsLoader {
    static func load(from context: ModelContext) throws -> [DueItem] {
        let endOfToday = Calendar.current.date(
            bySettingHour: 23, minute: 59, second: 59, of: Date()
        ) ?? Date()

        let tasks = try context.fetch(FetchDescriptor<CareTask>())

        return tasks
            .filter { $0.isEnabled && $0.plant != nil && ($0.nextDue ?? .distantFuture) <= endOfToday }
            .sorted { a, b in
                let aDate = a.nextDue ?? .distantFuture
                let bDate = b.nextDue ?? .distantFuture
                if aDate != bDate { return aDate < bDate }
                return (a.plant?.name ?? "") < (b.plant?.name ?? "")
            }
            .map { task in
                let plant = task.plant!
                let primaryPhoto = (plant.photos ?? []).min(by: { $0.sortOrder < $1.sortOrder })
                let cache = ThumbnailCache.shared
                return DueItem(
                    id: plant.id,
                    plantName: plant.name,
                    taskType: task.taskType,
                    nextDue: task.nextDue!,
                    thumbnailData: cache.thumbnail(
                        photoID: primaryPhoto?.id,
                        imageData: primaryPhoto?.imageData,
                        size: .small
                    ),
                    heroThumbnailData: cache.thumbnail(
                        photoID: primaryPhoto?.id,
                        imageData: primaryPhoto?.imageData,
                        size: .hero
                    )
                )
            }
    }
}
