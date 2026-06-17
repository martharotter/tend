import Foundation
import SwiftData

// Copy of TendSchemaV4 with:
//   - New Product model
//   - Plant.products: [Product]? = nil  (many-to-many, Product holds inverse)
//   - CareTask: seasonalEnabled + four growing/dormant season fields
//   - CareEvent: productsUsed relationship + freeFormProduct
// All additions are additive → lightweight migration from V4.
// When adding a new version, copy this enum to TendSchemaV6, modify it there,
// and leave this file untouched. See "How to change the schema" in CLAUDE.md.

enum TendSchemaV5: VersionedSchema {
    static let versionIdentifier = Schema.Version(5, 0, 0)

    static var models: [any PersistentModel.Type] {
        [Plant.self, PlantPhoto.self, CareTask.self, CareEvent.self,
         PlantGroup.self, Routine.self, Product.self]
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

        // Products assigned to this plant; plain on Plant, @Relationship on Product
        var products: [Product]? = nil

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
        var anchorWeekday: Int? = nil
        var lastCompleted: Date? = nil
        var nextDue: Date? = nil
        var isEnabled: Bool = true
        var createdAt: Date = Date()

        // Seasonal feeding mode — only meaningful on .feed tasks.
        // anchorWeekday is ignored when seasonalEnabled = true.
        var seasonalEnabled: Bool = false
        var growingSeasonInterval: Int? = nil  // days; nil = skip growing season
        var dormantSeasonInterval: Int? = nil  // days; nil = skip dormant season
        // Season boundary stored as month + day (year is ignored).
        var growingSeasonStartMonth: Int? = nil
        var growingSeasonStartDay: Int? = nil
        var growingSeasonEndMonth: Int? = nil
        var growingSeasonEndDay: Int? = nil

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
            let seasonal: SeasonalConfig? = {
                guard seasonalEnabled,
                      let sm = growingSeasonStartMonth, let sd = growingSeasonStartDay,
                      let em = growingSeasonEndMonth,   let ed = growingSeasonEndDay
                else { return nil }
                return SeasonalConfig(
                    growingInterval: growingSeasonInterval,
                    dormantInterval: dormantSeasonInterval,
                    startMonth: sm, startDay: sd,
                    endMonth: em, endDay: ed
                )
            }()
            nextDue = Scheduler.nextDue(
                completedAt: now,
                intervalDays: intervalDays,
                anchorWeekday: seasonal != nil ? nil : anchorWeekday,
                seasonal: seasonal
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
        var isSkipped: Bool = false
        var createdAt: Date = Date()
        // One-off / free-text product name (not a Product row)
        var freeFormProduct: String? = nil

        var plant: Plant?

        // Products recorded as used during this event.
        // Plain on Product, @Relationship annotated here.
        @Relationship(inverse: \Product.careEvents)
        var productsUsed: [Product]? = nil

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
        var anchorWeekday: Int = 2
        var filterRoom: String? = nil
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

    // MARK: - Product

    @Model
    final class Product {
        var id: UUID = UUID()
        var name: String = ""
        var categoryRaw: String = ProductCategory.feed.rawValue
        var formRaw: String? = nil
        var dilutionNotes: String? = nil
        var dosageNotes: String? = nil
        var purchasedFrom: String? = nil
        var notes: String? = nil
        var photoData: Data? = nil
        var addedAt: Date = Date()
        var isArchived: Bool = false

        // Inverse of Plant.products (plain on Plant, annotated here)
        @Relationship(inverse: \Plant.products)
        var plants: [Plant]? = nil

        // Inverse of CareEvent.productsUsed (plain here, @Relationship on CareEvent)
        var careEvents: [CareEvent]? = nil

        var category: ProductCategory {
            get { ProductCategory(rawValue: categoryRaw) ?? .feed }
            set { categoryRaw = newValue.rawValue }
        }

        var form: ProductForm? {
            get { formRaw.flatMap { ProductForm(rawValue: $0) } }
            set { formRaw = newValue?.rawValue }
        }

        init(name: String, category: ProductCategory) {
            self.id = UUID()
            self.name = name
            self.categoryRaw = category.rawValue
            self.addedAt = Date()
        }
    }
}
