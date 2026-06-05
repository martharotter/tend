import Foundation
import UserNotifications

@MainActor
final class NotificationService: NSObject {
    static let shared = NotificationService()

    private override init() {
        super.init()
    }

    func requestPermissionIfNeeded() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional:
            return true
        case .notDetermined:
            let granted = (try? await center.requestAuthorization(options: [.alert, .badge, .sound])) ?? false
            return granted
        default:
            return false
        }
    }

    func schedule(task: CareTask, plant: Plant) {
        guard let due = task.nextDue else { return }

        let id = notificationID(plantID: plant.id, taskType: task.taskType)
        cancel(id: id)

        let content = UNMutableNotificationContent()
        content.title = "Time to \(task.taskType.displayName.lowercased()) \(plant.name)"
        content.body = "\(plant.name) needs \(task.taskType.displayName.lowercased()) today."
        content.sound = .default

        var components = Calendar.current.dateComponents([.year, .month, .day], from: due)
        components.hour = 9
        components.minute = 0

        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }

    func cancel(task: CareTask, plant: Plant) {
        cancel(id: notificationID(plantID: plant.id, taskType: task.taskType))
    }

    func cancelAll(for plant: Plant) {
        let ids = CareTaskType.allCases.map { notificationID(plantID: plant.id, taskType: $0) }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
    }

    func rescheduleAll(plant: Plant) {
        for task in (plant.careTasks ?? []) where task.isEnabled {
            schedule(task: task, plant: plant)
        }
    }

    private func cancel(id: String) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
    }

    private func notificationID(plantID: UUID, taskType: CareTaskType) -> String {
        "tend.\(plantID.uuidString).\(taskType.rawValue)"
    }
}
