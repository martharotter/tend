import Foundation
import SwiftData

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
