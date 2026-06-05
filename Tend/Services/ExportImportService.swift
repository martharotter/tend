import Foundation
import SwiftData

// MARK: - Backup structs (Codable, independent of SwiftData models)

struct TendBackup: Codable {
    var version: Int = 1
    var exportedAt: Date = Date()
    var plants: [PlantBackup]
}

struct PlantBackup: Codable {
    var id: UUID
    var name: String
    var speciesName: String
    var botanicalName: String?
    var location: String
    var isIndoor: Bool
    var acquisitionDate: Date?
    var potSize: String?
    var soilType: String?
    var lightConditions: String?
    var notes: String?
    var createdAt: Date
    var photos: [PhotoBackup]
    var careTasks: [CareTaskBackup]
    var careHistory: [CareEventBackup]
}

struct PhotoBackup: Codable {
    var sortOrder: Int
    var imageData: Data
}

struct CareTaskBackup: Codable {
    var id: UUID
    var taskTypeRaw: String
    var intervalDays: Int
    var lastCompleted: Date?
    var nextDue: Date?
    var isEnabled: Bool
}

struct CareEventBackup: Codable {
    var id: UUID
    var taskTypeRaw: String
    var completedAt: Date
    var note: String?
}

// MARK: - Service

struct ExportImportService {

    // Writes a JSON backup of all plants to a temp file and returns the URL.
    static func exportURL(from context: ModelContext) throws -> URL {
        let plants = try context.fetch(FetchDescriptor<Plant>())

        let backupPlants: [PlantBackup] = plants.map { p in
            PlantBackup(
                id: p.id,
                name: p.name,
                speciesName: p.speciesName,
                botanicalName: p.botanicalName,
                location: p.location,
                isIndoor: p.isIndoor,
                acquisitionDate: p.acquisitionDate,
                potSize: p.potSize,
                soilType: p.soilType,
                lightConditions: p.lightConditions,
                notes: p.notes,
                createdAt: p.createdAt,
                photos: (p.photos ?? []).sorted { $0.sortOrder < $1.sortOrder }.map {
                    PhotoBackup(sortOrder: $0.sortOrder, imageData: $0.imageData)
                },
                careTasks: (p.careTasks ?? []).map {
                    CareTaskBackup(id: $0.id, taskTypeRaw: $0.taskTypeRaw,
                                   intervalDays: $0.intervalDays, lastCompleted: $0.lastCompleted,
                                   nextDue: $0.nextDue, isEnabled: $0.isEnabled)
                },
                careHistory: (p.careHistory ?? []).map {
                    CareEventBackup(id: $0.id, taskTypeRaw: $0.taskTypeRaw,
                                    completedAt: $0.completedAt, note: $0.note)
                }
            )
        }

        let backup = TendBackup(plants: backupPlants)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(backup)

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let filename = "tend-backup-\(formatter.string(from: Date())).json"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
        try data.write(to: url, options: .atomic)
        return url
    }

    // Reads a backup file and inserts plants that don't already exist (matched by UUID).
    // Returns the count of imported and skipped plants.
    @discardableResult
    static func importBackup(from url: URL, into context: ModelContext) throws -> (imported: Int, skipped: Int) {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }

        let data = try Data(contentsOf: url)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let backup = try decoder.decode(TendBackup.self, from: data)

        let existingIDs = Set(try context.fetch(FetchDescriptor<Plant>()).map { $0.id })

        var imported = 0
        var skipped = 0

        for b in backup.plants {
            guard !existingIDs.contains(b.id) else {
                skipped += 1
                continue
            }

            let plant = Plant(name: b.name, speciesName: b.speciesName,
                              botanicalName: b.botanicalName, location: b.location,
                              isIndoor: b.isIndoor)
            plant.id = b.id
            plant.acquisitionDate = b.acquisitionDate
            plant.potSize = b.potSize
            plant.soilType = b.soilType
            plant.lightConditions = b.lightConditions
            plant.notes = b.notes
            plant.createdAt = b.createdAt
            context.insert(plant)

            for p in b.photos {
                let photo = PlantPhoto(imageData: p.imageData, sortOrder: p.sortOrder)
                photo.plant = plant
                context.insert(photo)
                plant.photos = (plant.photos ?? []) + [photo]
            }

            for t in b.careTasks {
                let task = CareTask(taskType: CareTaskType(rawValue: t.taskTypeRaw) ?? .water,
                                    intervalDays: t.intervalDays)
                task.id = t.id
                task.lastCompleted = t.lastCompleted
                task.nextDue = t.nextDue
                task.isEnabled = t.isEnabled
                task.plant = plant
                context.insert(task)
                plant.careTasks = (plant.careTasks ?? []) + [task]
            }

            for e in b.careHistory {
                let event = CareEvent(taskType: CareTaskType(rawValue: e.taskTypeRaw) ?? .water,
                                      completedAt: e.completedAt, note: e.note)
                event.id = e.id
                event.plant = plant
                context.insert(event)
                plant.careHistory = (plant.careHistory ?? []) + [event]
            }

            imported += 1
        }

        return (imported, skipped)
    }
}
