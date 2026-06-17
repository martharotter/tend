import SwiftUI
import SwiftData

struct CareTaskRow: View {
    let task: CareTask
    let plant: Plant
    let onMarkDone: () -> Void

    private var statusColor: Color {
        guard let due = task.nextDue else { return .secondary }
        if task.isOverdue { return .red }
        if task.isDueToday { return Color(red: 0.85, green: 0.55, blue: 0.15) }
        return Color.tendGreen
    }

    private var dueText: String {
        guard let due = task.nextDue else { return "Not scheduled" }
        return due.dueDescription()
    }

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(task.taskType.color.opacity(0.15))
                    .frame(width: 38, height: 38)
                Image(systemName: task.taskType.sfSymbol)
                    .font(.system(size: 16))
                    .foregroundStyle(task.taskType.color)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(task.taskType.displayName)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Color.primary)
                HStack(spacing: 4) {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 6, height: 6)
                    Text(dueText)
                        .font(.system(size: 13))
                        .foregroundStyle(statusColor)
                }
            }

            Spacer()

            Group {
                if task.seasonalEnabled && task.taskType == .feed {
                    Text("Seasonal")
                } else if let anchor = task.anchorWeekday, Scheduler.canAnchor(intervalDays: task.intervalDays) {
                    Text("Every \(Calendar.current.shortWeekdaySymbols[(anchor - 1) % 7])")
                } else {
                    Text("Every \(task.intervalDays)d")
                }
            }
            .font(.system(size: 12))
            .foregroundStyle(.secondary)

            Button(action: onMarkDone) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 26))
                    .foregroundStyle(task.isDueOrOverdue ? Color.tendGreen : Color.secondary.opacity(0.5))
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 4)
    }
}

struct DashboardTaskRow: View {
    let task: CareTask
    let onMarkDone: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            // Plant photo thumbnail
            if let photo = (task.plant?.photos ?? []).min(by: { $0.sortOrder < $1.sortOrder }),
               let image = UIImage(data: photo.imageData) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 44, height: 44)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            } else {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.tendBackground)
                    .frame(width: 44, height: 44)
                    .overlay {
                        Image(systemName: "leaf.fill")
                            .foregroundStyle(Color.tendGreenLight)
                    }
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(task.plant?.name ?? "")
                    .font(.system(size: 15, weight: .semibold))
                HStack(spacing: 5) {
                    Image(systemName: task.taskType.sfSymbol)
                        .font(.system(size: 11))
                        .foregroundStyle(task.taskType.color)
                    Text(task.taskType.displayName)
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                    if let days = task.daysUntilDue {
                        Text("·")
                            .foregroundStyle(.secondary)
                        Text(days < 0 ? "\(-days)d overdue" : (days == 0 ? "today" : "in \(days)d"))
                            .font(.system(size: 13))
                            .foregroundStyle(task.isOverdue ? .red : Color(red: 0.85, green: 0.55, blue: 0.15))
                    }
                }
            }

            Spacer()

            Button(action: onMarkDone) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 28))
                    .foregroundStyle(Color.tendGreen)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .shadow(color: .black.opacity(0.06), radius: 4, x: 0, y: 2)
    }
}
