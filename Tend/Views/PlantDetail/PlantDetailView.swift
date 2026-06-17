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
    @State private var taskForFeedPicker: CareTask? = nil
    @State private var selectedProduct: Product? = nil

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
                    plantProductsSection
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
        .onAppear { processSkippedCycles() }
        .sheet(item: $taskForFeedPicker) { task in
            FeedPickerSheet(task: task)
        }
        .navigationDestination(item: $selectedProduct) { product in
            ProductDetailView(product: product)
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
                        VStack(alignment: .leading, spacing: 0) {
                            CareTaskRow(task: task, plant: plant) {
                                handleMarkDone(task: task)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 2)

                            taskDetailView(for: task)
                        }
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

    // MARK: - Task detail (seasonal schedule + assigned feeds)

    @ViewBuilder
    private func taskDetailView(for task: CareTask) -> some View {
        if task.taskType == .feed {
            VStack(alignment: .leading, spacing: 0) {
                if task.seasonalEnabled {
                    seasonalScheduleDetail(task)
                        .padding(.horizontal, 14)
                        .padding(.top, 2)
                        .padding(.bottom, 6)
                }
                let feeds = (plant.products ?? []).filter { $0.category == .feed && !$0.isArchived }
                if !feeds.isEmpty {
                    assignedFeedsRow(feeds)
                        .padding(.horizontal, 14)
                        .padding(.bottom, 8)
                }
            }
        }
    }

    @ViewBuilder
    private func seasonalScheduleDetail(_ task: CareTask) -> some View {
        if let sm = task.growingSeasonStartMonth, let sd = task.growingSeasonStartDay,
           let em = task.growingSeasonEndMonth, let ed = task.growingSeasonEndDay {
            VStack(alignment: .leading, spacing: 3) {
                if let gi = task.growingSeasonInterval {
                    HStack(spacing: 5) {
                        Image(systemName: "sun.max.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(Color(red: 0.85, green: 0.65, blue: 0.10))
                        Text("Every \(gi) days · \(monthDay(sm, sd)) – \(monthDay(em, ed))")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                }
                HStack(spacing: 5) {
                    Image(systemName: "moon.stars.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(Color(red: 0.50, green: 0.45, blue: 0.80))
                    if let di = task.dormantSeasonInterval {
                        Text("Every \(di) days in dormant season")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    } else {
                        Text("No feed during dormant season")
                            .font(.system(size: 12))
                            .foregroundStyle(Color.secondary.opacity(0.55))
                            .italic()
                    }
                }
            }
        }
    }

    private func assignedFeedsRow(_ feeds: [Product]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                Image(systemName: "drop.fill")
                    .font(.system(size: 10))
                    .foregroundStyle(ProductCategory.feed.color.opacity(0.6))
                ForEach(feeds) { product in
                    Button {
                        selectedProduct = product
                    } label: {
                        HStack(spacing: 3) {
                            Text(product.name)
                                .font(.system(size: 12, weight: .medium))
                            Image(systemName: "chevron.right")
                                .font(.system(size: 9, weight: .semibold))
                        }
                        .foregroundStyle(ProductCategory.feed.color)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(ProductCategory.feed.color.opacity(0.08))
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func monthDay(_ month: Int, _ day: Int) -> String {
        let symbols = Calendar.current.shortMonthSymbols
        return "\(symbols[max(0, min(month - 1, 11))]) \(day)"
    }

    // MARK: - Plant products section (pest treatments + soil amendments)

    @ViewBuilder
    private var plantProductsSection: some View {
        let nonFeedProducts = (plant.products ?? [])
            .filter { !$0.isArchived && $0.category != .feed }
            .sorted { $0.name < $1.name }
        if !nonFeedProducts.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("Products")
                    .tendSectionHeader()
                ForEach(ProductCategory.allCases.filter { $0 != .feed }) { category in
                    let products = nonFeedProducts.filter { $0.category == category }
                    if !products.isEmpty {
                        VStack(spacing: 0) {
                            Text(category.pluralName)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(category.color)
                                .textCase(.uppercase)
                                .tracking(0.5)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 14)
                                .padding(.top, 10)
                                .padding(.bottom, 2)
                            ForEach(Array(products.enumerated()), id: \.element.id) { idx, product in
                                Button {
                                    selectedProduct = product
                                } label: {
                                    HStack(spacing: 10) {
                                        ZStack {
                                            Circle()
                                                .fill(category.color.opacity(0.12))
                                                .frame(width: 28, height: 28)
                                            Image(systemName: category.sfSymbol)
                                                .font(.system(size: 12))
                                                .foregroundStyle(category.color)
                                        }
                                        Text(product.name)
                                            .font(.system(size: 14))
                                            .foregroundStyle(.primary)
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundStyle(.secondary.opacity(0.4))
                                    }
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 9)
                                }
                                .buttonStyle(.plain)
                                if idx < products.count - 1 {
                                    Divider().padding(.horizontal, 14)
                                }
                            }
                            .padding(.bottom, 6)
                        }
                        .tendCard()
                    }
                }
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
                        historyRow(event)
                        if idx < min(sortedHistory.count, 20) - 1 {
                            Divider().padding(.horizontal, 14)
                        }
                    }
                }
                .tendCard()
            }
        }
    }

    // MARK: - History row

    @ViewBuilder
    private func historyRow(_ event: CareEvent) -> some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(event.isSkipped
                          ? Color.secondary.opacity(0.10)
                          : event.taskType.color.opacity(0.15))
                    .frame(width: 32, height: 32)
                Image(systemName: event.isSkipped ? "xmark.circle" : event.taskType.sfSymbol)
                    .font(.system(size: 13))
                    .foregroundStyle(event.isSkipped ? Color.secondary : event.taskType.color)
            }

            VStack(alignment: .leading, spacing: 1) {
                Text(event.isSkipped
                     ? "\(event.taskType.displayName) — missed"
                     : event.taskType.displayName)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(event.isSkipped ? .secondary : .primary)
                if let used = productsLine(event) {
                    Text(used)
                        .font(.system(size: 12))
                        .foregroundStyle(event.taskType.color.opacity(0.85))
                }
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
        .opacity(event.isSkipped ? 0.75 : 1)
    }

    // MARK: - Actions

    private func handleMarkDone(task: CareTask) {
        let feedProducts = (plant.products ?? []).filter { $0.category == .feed && !$0.isArchived }
        if task.taskType == .feed && feedProducts.count > 1 {
            taskForFeedPicker = task
        } else if task.taskType == .feed && feedProducts.count == 1 {
            let event = task.markDone()
            event.plant = plant
            event.productsUsed = feedProducts
            context.insert(event)
            plant.careHistory = (plant.careHistory ?? []) + [event]
            NotificationService.shared.schedule(task: task, plant: plant)
        } else {
            markDone(task: task)
        }
    }

    private func markDone(task: CareTask) {
        let event = task.markDone()
        event.plant = plant
        context.insert(event)
        plant.careHistory = (plant.careHistory ?? []) + [event]
        NotificationService.shared.schedule(task: task, plant: plant)
    }

    private func productsLine(_ event: CareEvent) -> String? {
        var parts: [String] = (event.productsUsed ?? []).map(\.name)
        if let ff = event.freeFormProduct, !ff.isEmpty { parts.append(ff) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private func processSkippedCycles() {
        let now = Date()
        var changed = false
        for task in plant.careTasks ?? [] {
            guard task.isEnabled,
                  let anchor = task.anchorWeekday,
                  let nextDue = task.nextDue,
                  let skip = Scheduler.skippedCycle(
                      scheduledNextDue: nextDue,
                      intervalDays: task.intervalDays,
                      anchorWeekday: anchor,
                      asOf: now
                  )
            else { continue }

            let alreadyRecorded = (plant.careHistory ?? []).contains { e in
                e.isSkipped &&
                e.taskType == task.taskType &&
                Calendar.current.isDate(e.completedAt, inSameDayAs: skip.missedDate)
            }
            guard !alreadyRecorded else { continue }

            let dayName = Calendar.current.weekdaySymbols[(anchor - 1) % 7]
            let event = CareEvent(
                taskType: task.taskType,
                completedAt: skip.missedDate,
                note: "Missed — skipped to next \(dayName)",
                isSkipped: true
            )
            event.plant = plant
            context.insert(event)
            if plant.careHistory == nil { plant.careHistory = [] }
            plant.careHistory?.append(event)

            task.nextDue = skip.newNextDue
            changed = true
        }
        if changed { WidgetReloadService.reloadAll() }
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
