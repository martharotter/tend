import SwiftUI
import SwiftData

// MARK: - RunConfirmation

private struct RunConfirmation: Identifiable {
    let id = UUID()
    let routine: Routine
    let matchingPlants: [Plant]
}

// MARK: - RoutinesView

struct RoutinesView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Routine.name) private var routines: [Routine]
    @Query private var allPlants: [Plant]

    @State private var showAddSheet = false
    @State private var editingRoutine: Routine?
    @State private var runConfirmation: RunConfirmation?
    @State private var showRunAlert = false

    var body: some View {
        List {
            if routines.isEmpty {
                ContentUnavailableView(
                    "No Routines",
                    systemImage: "clock.arrow.2.circlepath",
                    description: Text("Tap + to create a routine, or use \"Save as routine…\" in the Reschedule sheet.")
                )
                .listRowBackground(Color.clear)
            } else {
                ForEach(routines) { routine in
                    RoutineRow(routine: routine) { prepareRun(routine) }
                        .swipeActions(edge: .leading, allowsFullSwipe: false) {
                            Button("Edit") { editingRoutine = routine }
                                .tint(Color.tendGreen)
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button("Delete", role: .destructive) { context.delete(routine) }
                        }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.tendBackground)
        .navigationTitle("Routines")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showAddSheet = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $showAddSheet) {
            RoutineEditSheet(routine: nil)
        }
        .sheet(item: $editingRoutine) { routine in
            RoutineEditSheet(routine: routine)
        }
        .alert("Run Routine?", isPresented: $showRunAlert) {
            Button("Cancel", role: .cancel) { runConfirmation = nil }
            Button("Run") {
                if let conf = runConfirmation { applyRoutine(conf) }
                runConfirmation = nil
            }
        } message: {
            if let conf = runConfirmation { Text(runMessage(for: conf)) }
        }
    }

    // MARK: - Helpers

    private func prepareRun(_ routine: Routine) {
        runConfirmation = RunConfirmation(
            routine: routine,
            matchingPlants: matchingPlants(for: routine)
        )
        showRunAlert = true
    }

    private func matchingPlants(for routine: Routine) -> [Plant] {
        allPlants.filter { plant in
            let hasTask = (plant.careTasks ?? []).contains { $0.taskType == routine.taskType && $0.isEnabled }
            let matchesRoom = routine.filterRoom == nil || plant.location == routine.filterRoom
            let matchesEnv = routine.filterIsIndoor == nil || plant.isIndoor == routine.filterIsIndoor!
            let routineGroups = routine.filterGroups ?? []
            let matchesGroup: Bool
            if routineGroups.isEmpty {
                matchesGroup = true
            } else {
                let plantGroupIDs = Set((plant.groups ?? []).map(\.id))
                matchesGroup = routineGroups.contains { plantGroupIDs.contains($0.id) }
            }
            return hasTask && matchesRoom && matchesEnv && matchesGroup
        }
    }

    private func applyRoutine(_ conf: RunConfirmation) {
        let targetDate = Scheduler.nextOccurrence(of: conf.routine.anchorWeekday)
        for plant in conf.matchingPlants {
            guard let task = (plant.careTasks ?? []).first(where: {
                $0.taskType == conf.routine.taskType && $0.isEnabled
            }) else { continue }
            task.nextDue = targetDate
            task.anchorWeekday = Scheduler.canAnchor(intervalDays: task.intervalDays)
                ? conf.routine.anchorWeekday : nil
        }
        conf.routine.lastRunAt = Date()
        WidgetReloadService.reloadAll()
    }

    private func runMessage(for conf: RunConfirmation) -> String {
        let count = conf.matchingPlants.count
        let taskName = conf.routine.taskType.displayName.lowercased()
        let weekday = Calendar.current.weekdaySymbols[(conf.routine.anchorWeekday - 1) % 7]
        let date = Scheduler.nextOccurrence(of: conf.routine.anchorWeekday)
        let dateStr = date.formatted(date: .long, time: .omitted)
        if count == 0 {
            return "No plants match this routine's filters right now."
        }
        return "Reschedule \(taskName) for \(count) \(count == 1 ? "plant" : "plants") to \(dateStr) (\(weekday))?"
    }
}

// MARK: - RoutineRow

private struct RoutineRow: View {
    let routine: Routine
    let onRun: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: routine.taskType.sfSymbol)
                .foregroundStyle(routine.taskType.color)
                .frame(width: 26)
                .font(.system(size: 18))

            VStack(alignment: .leading, spacing: 3) {
                Text(routine.name)
                    .font(.system(size: 15, weight: .semibold))
                Text(summaryLine)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                if let last = routine.lastRunAt {
                    Text("Last run \(last.relativeDescription())")
                        .font(.system(size: 11))
                        .foregroundStyle(Color.secondary.opacity(0.65))
                }
            }

            Spacer()

            Button(action: onRun) {
                Image(systemName: "play.circle.fill")
                    .font(.system(size: 30))
                    .foregroundStyle(Color.tendGreen)
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 4)
    }

    private var summaryLine: String {
        let weekday = Calendar.current.shortWeekdaySymbols[(routine.anchorWeekday - 1) % 7]
        var parts = ["Every \(weekday)", routine.taskType.displayName]
        if let room = routine.filterRoom { parts.append(room) }
        if let indoor = routine.filterIsIndoor { parts.append(indoor ? "Indoor" : "Outdoor") }
        let groups = routine.filterGroups ?? []
        if !groups.isEmpty { parts.append(groups.map(\.name).joined(separator: ", ")) }
        return parts.joined(separator: " · ")
    }
}

// MARK: - RoutineEditSheet

struct RoutineEditSheet: View {
    let routine: Routine?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \PlantGroup.name) private var allGroups: [PlantGroup]
    @Query private var allPlants: [Plant]

    @State private var name = ""
    @State private var taskType = CareTaskType.water
    @State private var anchorWeekday = 5
    @State private var filterRoom: String? = nil
    @State private var filterEnvIndex = 0   // 0=All, 1=Indoor, 2=Outdoor
    @State private var filterGroupIDs: Set<UUID> = []

    private var isCreating: Bool { routine == nil }

    private var availableRooms: [String] {
        Array(Set(allPlants.map { $0.location }.filter { !$0.isEmpty })).sorted()
    }

    private var filterIsIndoor: Bool? {
        switch filterEnvIndex {
        case 1: return true
        case 2: return false
        default: return nil
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                nameSection
                scheduleSection
                filtersSection
            }
            .scrollContentBackground(.hidden)
            .background(Color.tendBackground)
            .navigationTitle(isCreating ? "New Routine" : "Edit Routine")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") { save() }
                        .fontWeight(.semibold)
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear { populateForEdit() }
        }
    }

    // MARK: - Sections

    private var nameSection: some View {
        Section("Routine") {
            LabeledContent("Name") {
                TextField("e.g. Thursday Watering", text: $name)
                    .multilineTextAlignment(.trailing)
            }
        }
    }

    private var scheduleSection: some View {
        Section("Task & Schedule") {
            Picker("Task", selection: $taskType) {
                ForEach(CareTaskType.allCases) { type in
                    Label(type.displayName, systemImage: type.sfSymbol).tag(type)
                }
            }
            .pickerStyle(.menu)

            Picker("Anchor day", selection: $anchorWeekday) {
                ForEach(1...7, id: \.self) { day in
                    Text(Calendar.current.weekdaySymbols[(day - 1) % 7]).tag(day)
                }
            }
            .pickerStyle(.menu)
        }
    }

    @ViewBuilder
    private var filtersSection: some View {
        Section {
            Picker("Environment", selection: $filterEnvIndex) {
                Text("All").tag(0)
                Text("Indoor").tag(1)
                Text("Outdoor").tag(2)
            }
            .pickerStyle(.segmented)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))

            if !availableRooms.isEmpty {
                Picker("Room", selection: $filterRoom) {
                    Text("Any room").tag(String?.none)
                    ForEach(availableRooms, id: \.self) { room in
                        Text(room).tag(String?.some(room))
                    }
                }
                .pickerStyle(.menu)
            }

            if !allGroups.isEmpty {
                ForEach(allGroups) { group in
                    let isMember = filterGroupIDs.contains(group.id)
                    HStack {
                        Text([(group.emoji ?? ""), group.name].filter { !$0.isEmpty }.joined(separator: " "))
                        Spacer()
                        if isMember {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(Color.tendGreen)
                        } else {
                            Image(systemName: "circle")
                                .foregroundStyle(.secondary.opacity(0.4))
                        }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        if isMember { filterGroupIDs.remove(group.id) }
                        else { filterGroupIDs.insert(group.id) }
                    }
                }
            }
        } header: {
            Text("Filters")
        } footer: {
            Text("Routines apply to all plants matching these criteria that have the selected task enabled.")
                .font(.system(size: 12))
        }
    }

    // MARK: - Logic

    private func populateForEdit() {
        guard let r = routine else { return }
        name = r.name
        taskType = r.taskType
        anchorWeekday = r.anchorWeekday
        filterRoom = r.filterRoom
        filterEnvIndex = r.filterIsIndoor == nil ? 0 : (r.filterIsIndoor! ? 1 : 2)
        filterGroupIDs = Set((r.filterGroups ?? []).map(\.id))
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }

        let target: Routine
        if let existing = routine {
            target = existing
        } else {
            target = Routine(name: trimmed, taskType: taskType, anchorWeekday: anchorWeekday)
            context.insert(target)
        }

        target.name = trimmed
        target.taskType = taskType
        target.anchorWeekday = anchorWeekday
        target.filterRoom = filterRoom
        target.filterIsIndoor = filterIsIndoor
        target.filterGroups = allGroups.filter { filterGroupIDs.contains($0.id) }

        dismiss()
    }
}
