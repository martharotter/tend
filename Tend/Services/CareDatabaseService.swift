import Foundation

struct PlantCareDefaults {
    let commonName: String
    let botanicalName: String?
    let environment: String
    let light: String?
    let difficulty: Int
    let care: [String: Int?]
    let notes: String?
}

final class CareDatabaseService: @unchecked Sendable {
    nonisolated(unsafe) static let shared = CareDatabaseService()

    private(set) var plants: [PlantCareDefaults] = []

    private init() {
        load()
    }

    private func load() {
        guard let url = Bundle.main.url(forResource: "plant_care_database", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let plantsArray = json["plants"] as? [[String: Any]]
        else { return }

        plants = plantsArray.compactMap { parse($0) }
    }

    private func parse(_ dict: [String: Any]) -> PlantCareDefaults? {
        guard let name = dict["commonName"] as? String else { return nil }

        var care: [String: Int?] = [:]
        if let careDict = dict["care"] as? [String: Any] {
            for (task, value) in careDict {
                if let taskDetail = value as? [String: Any] {
                    if let interval = taskDetail["default"] {
                        care[task] = interval is NSNull ? nil : (interval as? Int)
                    }
                }
            }
        }

        return PlantCareDefaults(
            commonName: name,
            botanicalName: dict["botanicalName"] as? String,
            environment: dict["environment"] as? String ?? "indoor",
            light: dict["light"] as? String,
            difficulty: dict["difficulty"] as? Int ?? 1,
            care: care,
            notes: dict["notes"] as? String
        )
    }

    func defaults(for speciesName: String) -> PlantCareDefaults? {
        let query = speciesName.trimmingCharacters(in: .whitespaces).lowercased()
        return plants.first { $0.commonName.lowercased().contains(query) || query.contains($0.commonName.lowercased()) }
    }

    func makeTasks(for speciesName: String) -> [CareTask] {
        guard let entry = defaults(for: speciesName) else { return [] }
        return CareTaskType.allCases.compactMap { type in
            guard let intervalOpt = entry.care[type.rawValue],
                  let interval = intervalOpt else { return nil }
            return CareTask(taskType: type, intervalDays: interval)
        }
    }

    var allSpeciesNames: [String] {
        plants.map { $0.commonName }
    }
}
