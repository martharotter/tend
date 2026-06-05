import SwiftUI
import SwiftData

struct PlantDetailView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Bindable var plant: Plant

    @State private var showEdit = false
    @State private var showDeleteAlert = false
    @State private var aiStatus: AIStatus = .idle
    @State private var aiError: String?
    @State private var photoIndex = 0

    enum AIStatus { case idle, loading, done, error }

    private var sortedPhotos: [PlantPhoto] {
        (plant.photos ?? []).sorted { $0.sortOrder < $1.sortOrder }
    }

    private var sortedTasks: [CareTask] {
        (plant.careTasks ?? [])
            .filter { $0.isEnabled }
            .sorted { $0.taskType.sortOrder < $1.taskType.sortOrder }
    }

    private var sortedHistory: [CareEvent] {
        (plant.careHistory ?? []).sorted { $0.completedAt > $1.completedAt }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                photoHeader
                    .frame(height: 280)

                VStack(alignment: .leading, spacing: 20) {
                    plantInfoSection
                    careTasksSection
                    aiSection
                    historySection
                }
                .padding(16)
                .padding(.bottom, 32)
            }
        }
        .background(Color.tendBackground)
        .navigationTitle(plant.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Edit Plant") { showEdit = true }
                    Divider()
                    Button("Delete Plant", role: .destructive) { showDeleteAlert = true }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .sheet(isPresented: $showEdit) {
            AddEditPlantView(plant: plant)
        }
        .alert("Delete \(plant.name)?", isPresented: $showDeleteAlert) {
            Button("Delete", role: .destructive) {
                NotificationService.shared.cancelAll(for: plant)
                context.delete(plant)
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This will permanently delete the plant and all its care history.")
        }
    }

    // MARK: - Photo header

    private var photoHeader: some View {
        ZStack(alignment: .bottom) {
            if sortedPhotos.isEmpty {
                Rectangle()
                    .fill(Color.tendBackground)
                    .overlay {
                        VStack(spacing: 8) {
                            Image(systemName: "camera.fill")
                                .font(.system(size: 44))
                                .foregroundStyle(Color.tendGreenLight.opacity(0.5))
                            Text("No photos yet")
                                .font(.system(size: 14))
                                .foregroundStyle(.secondary)
                        }
                    }
            } else {
                TabView(selection: $photoIndex) {
                    ForEach(Array(sortedPhotos.enumerated()), id: \.element.id) { idx, photo in
                        if let img = UIImage(data: photo.imageData) {
                            Image(uiImage: img)
                                .resizable()
                                .scaledToFill()
                                .tag(idx)
                        }
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: sortedPhotos.count > 1 ? .always : .never))
                .clipped()
            }

            // Environment badge
            HStack {
                Spacer()
                Label(plant.isIndoor ? "Indoor" : "Outdoor", systemImage: plant.isIndoor ? "house.fill" : "sun.max.fill")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.black.opacity(0.45))
                    .clipShape(Capsule())
                    .padding(12)
            }
        }
    }

    // MARK: - Info section

    private var plantInfoSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(plant.name)
                    .font(.system(size: 26, weight: .bold))
                Text(plant.speciesName)
                    .font(.system(size: 16))
                    .foregroundStyle(.secondary)
                if let botanical = plant.botanicalName {
                    Text(botanical)
                        .font(.system(size: 13))
                        .italic()
                        .foregroundStyle(.secondary)
                }
            }

            HStack(spacing: 16) {
                if !plant.location.isEmpty {
                    Label(plant.location, systemImage: "mappin.circle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(Color.tendEarth)
                }
                if let light = plant.lightConditions {
                    Label(light, systemImage: "sun.max.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(Color(red: 0.85, green: 0.65, blue: 0.10))
                }
            }

            if let notes = plant.notes, !notes.isEmpty {
                Text(notes)
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(14)
        .tendCard()
    }

    // MARK: - Care tasks

    private var careTasksSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Care Schedule")
                .tendSectionHeader()

            if sortedTasks.isEmpty {
                Text("No care tasks set up. Edit the plant to add tasks.")
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
                    .padding()
                    .frame(maxWidth: .infinity)
                    .tendCard()
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(sortedTasks.enumerated()), id: \.element.id) { idx, task in
                        CareTaskRow(task: task, plant: plant) {
                            markDone(task: task)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 2)
                        if idx < sortedTasks.count - 1 {
                            Divider().padding(.horizontal, 14)
                        }
                    }
                }
                .padding(.vertical, 6)
                .tendCard()
            }
        }
    }

    // MARK: - AI enrichment

    private var aiSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("AI Care Lookup")
                .tendSectionHeader()

            VStack(alignment: .leading, spacing: 8) {
                Text("Get personalised care intervals from Claude based on \(plant.speciesName).")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)

                if let error = aiError {
                    Text(error)
                        .font(.system(size: 13))
                        .foregroundStyle(.red)
                }

                Button {
                    fetchAI()
                } label: {
                    HStack(spacing: 8) {
                        if aiStatus == .loading {
                            ProgressView()
                                .progressViewStyle(.circular)
                                .scaleEffect(0.8)
                        } else {
                            Image(systemName: "sparkles")
                        }
                        Text(aiStatus == .loading ? "Looking up care needs…" : "Identify care needs")
                            .font(.system(size: 14, weight: .medium))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(aiStatus == .loading ? Color.secondary : Color.tendGreen)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                .disabled(aiStatus == .loading)
            }
            .padding(14)
            .tendCard()
        }
    }

    // MARK: - History

    private var historySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Care History")
                .tendSectionHeader()

            if sortedHistory.isEmpty {
                Text("No care events recorded yet.")
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
                    .padding()
                    .frame(maxWidth: .infinity)
                    .tendCard()
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(sortedHistory.prefix(20).enumerated()), id: \.element.id) { idx, event in
                        HStack(spacing: 12) {
                            ZStack {
                                Circle()
                                    .fill(event.taskType.color.opacity(0.15))
                                    .frame(width: 32, height: 32)
                                Image(systemName: event.taskType.sfSymbol)
                                    .font(.system(size: 13))
                                    .foregroundStyle(event.taskType.color)
                            }

                            VStack(alignment: .leading, spacing: 1) {
                                Text(event.taskType.displayName)
                                    .font(.system(size: 14, weight: .medium))
                                if let note = event.note {
                                    Text(note)
                                        .font(.system(size: 12))
                                        .foregroundStyle(.secondary)
                                }
                            }

                            Spacer()

                            Text(event.completedAt.relativeDescription())
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)

                        if idx < min(sortedHistory.count, 20) - 1 {
                            Divider().padding(.horizontal, 14)
                        }
                    }
                }
                .tendCard()
            }
        }
    }

    // MARK: - Actions

    private func markDone(task: CareTask) {
        let event = task.markDone()
        event.plant = plant
        context.insert(event)
        plant.careHistory = (plant.careHistory ?? []) + [event]
        NotificationService.shared.schedule(task: task, plant: plant)
    }

    private func fetchAI() {
        guard !plant.speciesName.isEmpty else {
            aiError = "Add a species name first."
            return
        }
        aiStatus = .loading
        aiError = nil

        Task {
            do {
                let result = try await AnthropicService.shared.fetchCareRecommendations(for: plant.speciesName)
                applyAIResult(result)
                aiStatus = .done
            } catch {
                aiError = error.localizedDescription
                aiStatus = .error
            }
        }
    }

    private func applyAIResult(_ result: AICareResult) {
        let intervalMap: [CareTaskType: Int?] = [
            .water: result.intervals.water,
            .feed: result.intervals.feed,
            .prune: result.intervals.prune,
            .repot: result.intervals.repot,
            .rotate: result.intervals.rotate,
            .mist: result.intervals.mist,
        ]

        for (type, interval) in intervalMap {
            if let days = interval {
                if let existing = (plant.careTasks ?? []).first(where: { $0.taskType == type }) {
                    existing.intervalDays = days
                } else {
                    let task = CareTask(taskType: type, intervalDays: days)
                    task.plant = plant
                    context.insert(task)
                    plant.careTasks = (plant.careTasks ?? []) + [task]
                }
            }
        }

        if let light = result.lightConditions, plant.lightConditions == nil {
            plant.lightConditions = light
        }
        if let notes = result.careNotes {
            plant.notes = [plant.notes, notes].compactMap { $0 }.joined(separator: "\n\n")
        }
    }
}
