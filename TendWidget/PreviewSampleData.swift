import Foundation

enum PreviewSampleData {
    static let dueItems: [DueItem] = [
        DueItem(id: UUID(), plantName: "Monty",      taskType: .water,  nextDue: .now - 2 * 86400, thumbnailData: nil, heroThumbnailData: nil),
        DueItem(id: UUID(), plantName: "Snakey",     taskType: .feed,   nextDue: .now - 1 * 86400, thumbnailData: nil, heroThumbnailData: nil),
        DueItem(id: UUID(), plantName: "Fern Gully", taskType: .mist,   nextDue: .now,             thumbnailData: nil, heroThumbnailData: nil),
        DueItem(id: UUID(), plantName: "The Big Red",taskType: .prune,  nextDue: .now,             thumbnailData: nil, heroThumbnailData: nil),
        DueItem(id: UUID(), plantName: "Tomatoes",   taskType: .rotate, nextDue: .now - 86400,     thumbnailData: nil, heroThumbnailData: nil),
    ]

    static let singleItem: [DueItem] = [
        DueItem(id: UUID(), plantName: "Monty", taskType: .water, nextDue: .now - 3 * 86400, thumbnailData: nil, heroThumbnailData: nil),
    ]

    static let empty: [DueItem] = []
}
