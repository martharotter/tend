import Foundation
import SwiftData

// Copy of TendSchemaV2 with one change: Plant's three relationship arrays are
// now optional ([T]? = nil) instead of non-optional ([T] = []).
// CloudKit requires all relationships to be optional.
// When adding a new version, copy this enum to TendSchemaV4, modify it there,
// and leave this file untouched. See "How to change the schema" in CLAUDE.md.

enum TendSchemaV3: VersionedSchema {
    static let versionIdentifier = Schema.Version(3, 0, 0)

    static var models: [any PersistentModel.Type] {
        [Plant.self, PlantPhoto.self, CareTask.self, CareEvent.self]
    }

    // MARK: - Plant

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
        var isFavorite: Bool = false
        var createdAt: Date = Date()

        @Relationship(deleteRule: .cascade, inverse: \PlantPhoto.plant)
        var photos: [PlantPhoto]? = nil

        @Relationship(deleteRule: .cascade, inverse: \CareTask.plant)
        var careTasks: [CareTask]? = nil

        @Relationship(deleteRule: .cascade, inverse: \CareEvent.plant)
        var careHistory: [CareEvent]? = nil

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

    // MARK: - PlantPhoto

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

    // MARK: - CareTask

    @Model
    final class CareTask {
        var id: UUID = UUID()
        var taskTypeRaw: String = CareTaskType.water.rawValue
        var intervalDays: Int = 7
        var lastCompleted: Date? = nil
        var nextDue: Date? = nil
        var isEnabled: Bool = true
        var createdAt: Date = Date()

        var plant: Plant?

        var taskType: CareTaskType {
            get { CareTaskType(rawValue: taskTypeRaw) ?? .water }
            set { taskTypeRaw = newValue.rawValue }
        }

        var isOverdue: Bool {
            guard let due = nextDue else { return false }
            return due < Calendar.current.startOfDay(for: Date())
        }

        var isDueToday: Bool {
            guard let due = nextDue else { return false }
            let today = Calendar.current.startOfDay(for: Date())
            let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: today)!
            return due >= today && due < tomorrow
        }

        var isDueOrOverdue: Bool { isOverdue || isDueToday }

        var daysUntilDue: Int? {
            guard let due = nextDue else { return nil }
            let today = Calendar.current.startOfDay(for: Date())
            return Calendar.current.dateComponents([.day], from: today, to: due).day
        }

        func markDone(note: String? = nil) -> CareEvent {
            let now = Date()
            lastCompleted = now
            nextDue = Calendar.current.date(byAdding: .day, value: intervalDays, to: now)
            let event = CareEvent(taskType: taskType, completedAt: now, note: note)
            return event
        }

        init(taskType: CareTaskType, intervalDays: Int) {
            self.id = UUID()
            self.taskTypeRaw = taskType.rawValue
            self.intervalDays = intervalDays
            self.createdAt = Date()
        }
    }

    // MARK: - CareEvent

    @Model
    final class CareEvent {
        var id: UUID = UUID()
        var taskTypeRaw: String = CareTaskType.water.rawValue
        var completedAt: Date = Date()
        var note: String? = nil
        var createdAt: Date = Date()

        var plant: Plant?

        var taskType: CareTaskType {
            get { CareTaskType(rawValue: taskTypeRaw) ?? .water }
            set { taskTypeRaw = newValue.rawValue }
        }

        init(taskType: CareTaskType, completedAt: Date = Date(), note: String? = nil) {
            self.id = UUID()
            self.taskTypeRaw = taskType.rawValue
            self.completedAt = completedAt
            self.note = note
            self.createdAt = Date()
        }
    }
}
