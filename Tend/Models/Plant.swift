import Foundation
import SwiftData

// CloudKit compatibility notes:
// - All properties are optional or have defaults (CloudKit requirement)
// - No @Attribute(.unique) constraints
// - All relationships have explicit inverses
// To enable CloudKit sync in a future version:
//   1. In TendApp.swift, change ModelConfiguration to:
//      ModelConfiguration(schema: schema, cloudKitDatabase: .automatic)
//   2. Enable CloudKit capability in the Xcode target
//   3. Set up an iCloud container in the Apple Developer portal
//   4. Note: PlantPhoto.imageData (large binary) may need to move to CloudKit Assets

@Model
final class Plant {
    var id: UUID = UUID()
    var name: String = ""
    var speciesName: String = ""
    var botanicalName: String? = nil
    var location: String = ""
    var isIndoor: Bool = true
    var acquisitionDate: Date? = nil
    var potSize: String? = nil
    var soilType: String? = nil
    var lightConditions: String? = nil
    var notes: String? = nil
    var createdAt: Date = Date()

    @Relationship(deleteRule: .cascade, inverse: \PlantPhoto.plant)
    var photos: [PlantPhoto] = []

    @Relationship(deleteRule: .cascade, inverse: \CareTask.plant)
    var careTasks: [CareTask] = []

    @Relationship(deleteRule: .cascade, inverse: \CareEvent.plant)
    var careHistory: [CareEvent] = []

    init(
        name: String = "",
        speciesName: String = "",
        botanicalName: String? = nil,
        location: String = "",
        isIndoor: Bool = true
    ) {
        self.id = UUID()
        self.name = name
        self.speciesName = speciesName
        self.botanicalName = botanicalName
        self.location = location
        self.isIndoor = isIndoor
        self.createdAt = Date()
    }
}
