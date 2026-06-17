import SwiftUI
import SwiftData

struct DashboardView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Plant.createdAt) private var plants: [Plant]
    @Query private var allTasks: [CareTask]

    @State private var selectedPlant: Plant?
    @State private var showAddPlant = false
    @State private var justCompleted: UUID?
    @State private var taskForFeedPicker: CareTask? = nil

    private var dueTasks: [CareTask] {
        allTasks
            .filter { $0.isDueOrOverdue && $0.isEnabled && $0.plant != nil }
            .sorted {
                let a = $0.daysUntilDue ?? 0
                let b = $1.daysUntilDue ?? 0
                return a < b
            }
    }

    private var overdueCount: Int {
        dueTasks.filter { $0.isOverdue }.count
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5..<12:  return "Good morning"
        case 12..<17: return "Good afternoon"
        default:      return "Good evening"
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // Header
                    VStack(alignment: .leading, spacing: 4) {
                        Text(greeting)
                            .font(.system(size: 28, weight: .bold))
                        if overdueCount > 0 {
                            Text("\(overdueCount) plant\(overdueCount == 1 ? "" : "s") need\(overdueCount == 1 ? "s" : "") attention")
                                .font(.system(size: 15))
                                .foregroundStyle(.red)
                        } else if dueTasks.isEmpty {
                            Text("All plants are happy today")
                                .font(.system(size: 15))
                                .foregroundStyle(Color.tendGreen)
                        } else {
                            Text("\(dueTasks.count) task\(dueTasks.count == 1 ? "" : "s") due today")
                                .font(.system(size: 15))
                                .foregroundStyle(Color(red: 0.85, green: 0.55, blue: 0.15))
                        }
                    }
                    .padding(.horizontal)
                    .padding(.top, 8)

                    // Due/overdue tasks
                    if dueTasks.isEmpty {
                        emptyTodayView
                    } else {
                        tasksSection
                    }

                    // Plant collection preview
                    if !plants.isEmpty {
                        plantsSection
                    }
                }
                .padding(.bottom, 24)
            }
            .background(Color.tendBackground)
            .navigationTitle("Tend")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showAddPlant = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 22))
                            .foregroundStyle(Color.tendGreen)
                    }
                }
            }
            .sheet(isPresented: $showAddPlant) {
                AddEditPlantView()
            }
            .navigationDestination(item: $selectedPlant) { plant in
                PlantDetailView(plant: plant)
            }
            .sheet(item: $taskForFeedPicker) { task in
                FeedPickerSheet(task: task) {
                    justCompleted = task.id
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { justCompleted = nil }
                }
            }
        }
    }

    private var emptyTodayView: some View {
        VStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 48))
                .foregroundStyle(Color.tendGreen)
            Text(plants.isEmpty ? "Add your first plant to get started" : "Nothing due — your plants are thriving")
                .font(.system(size: 15))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }

    private var tasksSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Needs Attention")
                .tendSectionHeader()
                .padding(.horizontal)

            VStack(spacing: 8) {
                ForEach(dueTasks) { task in
                    DashboardTaskRow(task: task) {
                        markDone(task: task)
                    }
                    .onTapGesture {
                        selectedPlant = task.plant
                    }
                    .opacity(justCompleted == task.id ? 0 : 1)
                    .animation(.easeOut(duration: 0.3), value: justCompleted)
                }
            }
            .padding(.horizontal)
        }
    }

    private var plantsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Your Plants")
                    .tendSectionHeader()
                Spacer()
                Text("\(plants.count) plant\(plants.count == 1 ? "" : "s")")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(plants) { plant in
                        PlantCardView(plant: plant)
                            .frame(width: 150)
                            .onTapGesture { selectedPlant = plant }
                    }
                }
                .padding(.horizontal)
            }
        }
    }

    private func markDone(task: CareTask) {
        guard let plant = task.plant else { return }
        let feedProducts = (plant.products ?? []).filter { $0.category == .feed && !$0.isArchived }
        if task.taskType == .feed && feedProducts.count > 1 {
            taskForFeedPicker = task
            return
        }
        let event = task.markDone()
        event.plant = plant
        if task.taskType == .feed && feedProducts.count == 1 {
            event.productsUsed = feedProducts
        }
        context.insert(event)
        plant.careHistory = (plant.careHistory ?? []) + [event]
        NotificationService.shared.schedule(task: task, plant: plant)
        WidgetReloadService.reloadAll()
        justCompleted = task.id
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { justCompleted = nil }
    }
}
