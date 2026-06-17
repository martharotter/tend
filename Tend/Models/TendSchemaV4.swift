import Foundation
import SwiftData

// Copy of TendSchemaV3 with:
//   - CareTask.anchorWeekday: Int? = nil  (weekday anchor, 1=Sun … 7=Sat)
//   - CareTask.markDone updated to call Scheduler.nextDue
//   - CareEvent.isSkipped: Bool = false
//   - Plant.groups: [PlantGroup]? = nil (many-to-many)
//   - New PlantGroup model
//   - New Routine model
// All additions are additive → lightweight migration from V3.
// When adding a new version, copy this enum to TendSchemaV5, modify it there,
// and leave this file untouched. See "How to change the schema" in CLAUDE.md.

enum TendSchemaV4: VersionedSchema {
    static let versionIdentifier = Schema.Version(4, 0, 0)

    static var models: [any PersistentModel.Type] {
        [Plant.self, PlantPhoto.self, CareTask.self, CareEvent.self, PlantGroup.self, Routine.self]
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

        @Relationship(inverse: \PlantGroup.plants)
        var groups: [PlantGroup]? = nil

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
        // Calendar.weekday convention: 1=Sunday … 7=Saturday.
        // nil = interval mode. Set only when intervalDays % 7 == 0.
        var anchorWeekday: Int? = nil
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
            nextDue = Scheduler.nextDue(
                completedAt: now,
                intervalDays: intervalDays,
                anchorWeekday: anchorWeekday
            )
            return CareEvent(taskType: taskType, completedAt: now, note: note)
        }

        init(taskType: CareTaskType, intervalDays: Int, anchorWeekday: Int? = nil) {
            self.id = UUID()
            self.taskTypeRaw = taskType.rawValue
            self.intervalDays = intervalDays
            self.anchorWeekday = anchorWeekday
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
        // true when this event records a missed cycle rather than a completion
        var isSkipped: Bool = false
        var createdAt: Date = Date()

        var plant: Plant?

        var taskType: CareTaskType {
            get { CareTaskType(rawValue: taskTypeRaw) ?? .water }
            set { taskTypeRaw = newValue.rawValue }
        }

        init(taskType: CareTaskType, completedAt: Date = Date(), note: String? = nil, isSkipped: Bool = false) {
            self.id = UUID()
            self.taskTypeRaw = taskType.rawValue
            self.completedAt = completedAt
            self.note = note
            self.isSkipped = isSkipped
            self.createdAt = Date()
        }
    }

    // MARK: - PlantGroup

    @Model
    final class PlantGroup {
        var id: UUID = UUID()
        var name: String = ""
        var colorHex: String? = nil
        var emoji: String? = nil
        var createdAt: Date = Date()

        var plants: [Plant]? = nil
        var routines: [Routine]? = nil

        init(name: String, colorHex: String? = nil, emoji: String? = nil) {
            self.id = UUID()
            self.name = name
            self.colorHex = colorHex
            self.emoji = emoji
            self.createdAt = Date()
        }
    }

    // MARK: - Routine

    @Model
    final class Routine {
        var id: UUID = UUID()
        var name: String = ""
        var taskTypeRaw: String = CareTaskType.water.rawValue
        // Calendar.weekday convention: 1=Sunday … 7=Saturday.
        var anchorWeekday: Int = 2
        var filterRoom: String? = nil
        // nil = no filter, true = indoor only, false = outdoor only
        var filterIsIndoor: Bool? = nil
        var lastRunAt: Date? = nil
        var createdAt: Date = Date()

        @Relationship(inverse: \PlantGroup.routines)
        var filterGroups: [PlantGroup]? = nil

        var taskType: CareTaskType {
            get { CareTaskType(rawValue: taskTypeRaw) ?? .water }
            set { taskTypeRaw = newValue.rawValue }
        }

        // TODO: v2 — add automatic scheduling via BackgroundTasks so a Routine
        // can run on a cron-like schedule without requiring user interaction.

        init(name: String, taskType: CareTaskType, anchorWeekday: Int) {
            self.id = UUID()
            self.name = name
            self.taskTypeRaw = taskType.rawValue
            self.anchorWeekday = anchorWeekday
            self.createdAt = Date()
        }
    }
}
