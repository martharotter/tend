import SwiftUI

struct RescheduleSheet: View {
    let selectedPlants: [Plant]
    var activeRoom: String? = nil
    var activeIsIndoor: Bool? = nil
    var activeGroup: PlantGroup? = nil

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context

    @State private var taskType = CareTaskType.water
    @State private var useWeekday = true
    @State private var selectedWeekday = 5  // Thursday (Calendar.weekday 5)
    @State private var specificDate = Calendar.current.startOfDay(for: Date())
    @State private var showConfirm = false
    @State private var showSaveRoutine = false
    @State private var routineName = ""

    private var plantsWithTask: [Plant] {
        selectedPlants.filter { plant in
            (plant.careTasks ?? []).contains { $0.taskType == taskType && $0.isEnabled }
        }
    }

    private var plantsCannotAnchor: [Plant] {
        guard useWeekday else { return [] }
        return plantsWithTask.filter { plant in
            guard let task = (plant.careTasks ?? []).first(where: { $0.taskType == taskType && $0.isEnabled }) else { return false }
            return !Scheduler.canAnchor(intervalDays: task.intervalDays)
        }
    }

    private var plantsWillAnchor: Int {
        plantsWithTask.count - plantsCannotAnchor.count
    }

    private var targetDate: Date {
        useWeekday ? Scheduler.nextOccurrence(of: selectedWeekday) : specificDate
    }

    var body: some View {
        NavigationStack {
            Form {
                taskSection
                scheduleSection
                summarySection
                saveRoutineSection
            }
            .navigationTitle("Reschedule")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Reschedule") { showConfirm = true }
                        .fontWeight(.semibold)
                        .disabled(plantsWithTask.isEmpty)
                }
            }
            .alert("Save as Routine", isPresented: $showSaveRoutine) {
                TextField("Routine name", text: $routineName)
                Button("Save") { saveRoutine() }
                Button("Cancel", role: .cancel) { routineName = "" }
            } message: {
                Text("This will save a routine that reschedules \(taskType.displayName.lowercased()) every \(weekdayName(selectedWeekday)) with the current Collection filters.")
            }
            .alert("Confirm Reschedule", isPresented: $showConfirm) {
                Button("Cancel", role: .cancel) { }
                Button("Reschedule \(plantsWithTask.count) \(plantsWithTask.count == 1 ? "Plant" : "Plants")") {
                    applyReschedule()
                    dismiss()
                }
            } message: {
                Text(confirmationMessage)
            }
        }
    }

    // MARK: - Form sections

    private var taskSection: some View {
        Section("Task") {
            Picker("Task type", selection: $taskType) {
                ForEach(CareTaskType.allCases) { type in
                    Label(type.displayName, systemImage: type.sfSymbol).tag(type)
                }
            }
            .pickerStyle(.menu)
        }
    }

    private var scheduleSection: some View {
        Section("Schedule") {
            Picker("Mode", selection: $useWeekday) {
                Text("Specific Date").tag(false)
                Text("Day of Week").tag(true)
            }
            .pickerStyle(.segmented)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))

            if useWeekday {
                Picker("Day", selection: $selectedWeekday) {
                    ForEach(1...7, id: \.self) { day in
                        Text(weekdayName(day)).tag(day)
                    }
                }
                .pickerStyle(.menu)

                HStack {
                    Text("Next")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(targetDate.formatted(date: .long, time: .omitted))
                        .foregroundStyle(.secondary)
                }
            } else {
                DatePicker(
                    "Date",
                    selection: $specificDate,
                    in: Calendar.current.startOfDay(for: Date())...,
                    displayedComponents: .date
                )
            }
        }
    }

    @ViewBuilder
    private var summarySection: some View {
        Section("Plants Affected") {
            if plantsWithTask.isEmpty {
                Text("No selected plants have a \(taskType.displayName.lowercased()) task.")
                    .foregroundStyle(.secondary)
                    .font(.system(size: 14))
            } else {
                HStack {
                    Text("\(plantsWithTask.count) \(plantsWithTask.count == 1 ? "plant" : "plants")")
                        .fontWeight(.medium)
                    Spacer()
                    Text("will be rescheduled")
                        .foregroundStyle(.secondary)
                }

                if useWeekday {
                    if plantsWillAnchor > 0 {
                        Label(
                            "\(plantsWillAnchor) will anchor to \(weekdayName(selectedWeekday))s going forward",
                            systemImage: "pin.fill"
                        )
                        .font(.system(size: 13))
                        .foregroundStyle(Color.tendGreen)
                    }

                    if !plantsCannotAnchor.isEmpty {
                        Label(
                            "\(plantsCannotAnchor.count) \(plantsCannotAnchor.count == 1 ? "has" : "have") a non-weekly interval — moved once, won't anchor",
                            systemImage: "exclamationmark.triangle.fill"
                        )
                        .font(.system(size: 13))
                        .foregroundStyle(.orange)
                    }
                }
            }
        }
    }

    // MARK: - Logic

    private func applyReschedule() {
        for plant in plantsWithTask {
            guard let task = (plant.careTasks ?? []).first(where: { $0.taskType == taskType && $0.isEnabled }) else { continue }
            task.nextDue = targetDate
            task.anchorWeekday = useWeekday && Scheduler.canAnchor(intervalDays: task.intervalDays) ? selectedWeekday : nil
        }
        WidgetReloadService.reloadAll()
    }

    private var confirmationMessage: String {
        let count = plantsWithTask.count
        let taskName = taskType.displayName.lowercased()
        let dateStr = targetDate.formatted(date: .long, time: .omitted)
        var parts: [String] = ["Move \(taskName) for \(count) \(count == 1 ? "plant" : "plants") to \(dateStr)."]

        if useWeekday {
            if plantsWillAnchor > 0 {
                parts.append("Future \(taskName) will anchor to \(weekdayName(selectedWeekday))s.")
            }
            if !plantsCannotAnchor.isEmpty {
                let n = plantsCannotAnchor.count
                parts.append("\(n) \(n == 1 ? "plant has" : "plants have") a non-weekly interval — moved once, won't anchor.")
            }
        }

        return parts.joined(separator: "\n\n")
    }

    @ViewBuilder
    private var saveRoutineSection: some View {
        Section {
            if useWeekday {
                Button("Save as routine…") {
                    routineName = suggestedRoutineName
                    showSaveRoutine = true
                }
                .foregroundStyle(Color.tendGreen)
            } else {
                Text("Switch to Day of Week to save as a routine.")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
            }
        } footer: {
            if useWeekday {
                Text("Routines can be run later from Settings → Routines.")
                    .font(.system(size: 12))
            }
        }
    }

    private var suggestedRoutineName: String {
        let day = weekdayName(selectedWeekday)
        var parts = [day, taskType.displayName]
        if let room = activeRoom { parts.insert(room, at: 0) }
        return parts.joined(separator: " ")
    }

    private func saveRoutine() {
        let trimmed = routineName.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        let routine = Routine(name: trimmed, taskType: taskType, anchorWeekday: selectedWeekday)
        routine.filterRoom = activeRoom
        routine.filterIsIndoor = activeIsIndoor
        if let group = activeGroup {
            routine.filterGroups = [group]
        }
        context.insert(routine)
        routineName = ""
    }

    private func weekdayName(_ weekday: Int) -> String {
        Calendar.current.weekdaySymbols[(weekday - 1) % 7]
    }
}
