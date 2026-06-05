import Foundation
import SwiftData

struct SampleDataService {
    static func insertSampleData(into context: ModelContext) {
        let db = CareDatabaseService.shared
        let now = Date()
        func daysAgo(_ n: Int) -> Date { Calendar.current.date(byAdding: .day, value: -n, to: now)! }

        let samples: [(name: String, species: String, botanical: String?, location: String, indoor: Bool)] = [
            ("Monty", "Monstera", "Monstera deliciosa", "Living Room", true),
            ("Snakey", "Snake Plant", "Dracaena trifasciata", "Bedroom", true),
            ("Fern Gully", "Boston Fern", "Nephrolepis exaltata", "Bathroom", true),
            ("The Big Red", "Rose", "Rosa", "Front Garden", false),
            ("Tomatoes", "Tomato", "Solanum lycopersicum", "Back Garden", false),
            ("Mr. Zen", "Japanese Maple", "Acer palmatum", "Back Garden", false),
        ]

        for s in samples {
            let plant = Plant(name: s.name, speciesName: s.species, botanicalName: s.botanical, location: s.location, isIndoor: s.indoor)
            plant.acquisitionDate = daysAgo(Int.random(in: 60...400))

            // Create care tasks from the database, then backdate completions to create overdue items
            let tasks = db.makeTasks(for: s.species)
            for task in tasks {
                // Randomly make some tasks overdue for a realistic dashboard
                let lastDone: Date
                switch task.taskType {
                case .water:
                    lastDone = daysAgo(task.intervalDays + Int.random(in: 0...3))
                case .feed:
                    lastDone = daysAgo(task.intervalDays - Int.random(in: 0...5))
                default:
                    lastDone = daysAgo(Int.random(in: 0...(task.intervalDays)))
                }
                task.lastCompleted = lastDone
                task.nextDue = Calendar.current.date(byAdding: .day, value: task.intervalDays, to: lastDone)

                // History events
                var historyDate = lastDone
                for _ in 0..<Int.random(in: 1...4) {
                    let event = CareEvent(taskType: task.taskType, completedAt: historyDate)
                    event.plant = plant
                    plant.careHistory = (plant.careHistory ?? []) + [event]
                    context.insert(event)
                    historyDate = Calendar.current.date(byAdding: .day, value: -task.intervalDays, to: historyDate) ?? historyDate
                }

                task.plant = plant
                plant.careTasks = (plant.careTasks ?? []) + [task]
                context.insert(task)
            }

            context.insert(plant)
        }
    }

    static func deleteAllPlants(from context: ModelContext) {
        let descriptor = FetchDescriptor<Plant>()
        if let plants = try? context.fetch(descriptor) {
            for plant in plants { context.delete(plant) }
        }
    }
}
