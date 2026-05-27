import Foundation
import SwiftData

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
