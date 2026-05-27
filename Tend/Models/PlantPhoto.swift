import Foundation
import SwiftData

@Model
final class PlantPhoto {
    var id: UUID = UUID()
    var imageData: Data = Data()
    var sortOrder: Int = 0
    var createdAt: Date = Date()

    var plant: Plant?

    init(imageData: Data, sortOrder: Int = 0) {
        self.id = UUID()
        self.imageData = imageData
        self.sortOrder = sortOrder
        self.createdAt = Date()
    }
}
