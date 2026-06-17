import SwiftUI
import SwiftData
import PhotosUI

struct CareTaskConfig: Identifiable {
    let type: CareTaskType
    var isEnabled: Bool
    var intervalDays: Int
    var id: String { type.rawValue }
}

struct AddEditPlantView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Product.name) private var allProducts: [Product]

    var plant: Plant? = nil

    // Form state
    @State private var name = ""
    @State private var speciesName = ""
    @State private var botanicalName = ""
    @State private var location = ""
    @State private var isIndoor = true
    @State private var acquisitionDate: Date = Date()
    @State private var hasAcquisitionDate = false
    @State private var potSize = ""
    @State private var soilType = ""
    @State private var lightConditions = ""
    @State private var notes = ""
    @State private var taskConfigs: [CareTaskConfig] = CareTaskType.allCases.map {
        CareTaskConfig(type: $0, isEnabled: false, intervalDays: 7)
    }

    // Photos
    @State private var photoImages: [UIImage] = []
    @State private var selectedItems: [PhotosPickerItem] = []
    @State private var showCamera = false

    // Suggestions
    @State private var dbMatch: PlantCareDefaults? = nil
    @State private var showDefaultsPrompt = false
    @State private var handledSpecies: String? = nil

    // Products
    @State private var selectedProductIDs: Set<UUID> = []
    @State private var showProductPicker: ProductCategory? = nil

    // AI
    @State private var aiStatus: AIStatus = .idle
    @State private var aiError: String?

    enum AIStatus { case idle, loading, done, error }

    private var isEditing: Bool { plant != nil }

    private var title: String { isEditing ? "Edit Plant" : "Add Plant" }

    var body: some View {
        NavigationStack {
            Form {
                photoSection
                identitySection
                locationSection
                acquisitionSection
                careSection
                productsSection
                aiSection
                notesSection
            }
            .scrollContentBackground(.hidden)
            .background(Color.tendBackground)
            .navigationTitle(title)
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
            .onChange(of: speciesName) { _, new in
                guard new.trimmingCharacters(in: .whitespaces).count >= 3 else {
                    dbMatch = nil
                    return
                }
                let match = CareDatabaseService.shared.defaults(for: new)
                dbMatch = match
                if let match, !isEditing, match.commonName != handledSpecies {
                    showDefaultsPrompt = true
                }
            }
            .onChange(of: selectedItems) { _, items in
                loadPhotos(from: items)
            }
            .onAppear { populateForEdit() }
            .sheet(isPresented: $showCamera) {
                CameraPickerView { image in
                    if let img = image {
                        photoImages.append(img)
                    }
                }
            }
            .sheet(item: $showProductPicker) { category in
                ProductPickerSheet(category: category, selectedIDs: $selectedProductIDs)
            }
            .alert("Apply defaults for \(dbMatch?.commonName ?? speciesName)?", isPresented: $showDefaultsPrompt) {
                Button("Apply") {
                    if let name = dbMatch?.commonName {
                        speciesName = name
                        handledSpecies = name
                    }
                    applyDBDefaults()
                }
                Button("Skip", role: .cancel) {
                    handledSpecies = dbMatch?.commonName
                }
            } message: {
                Text("Tend has care data for this plant. Apply suggested intervals?")
            }
        }
    }

    // MARK: - Sections

    private var productsSection: some View {
        Section {
            ForEach(ProductCategory.allCases) { category in
                productCategoryRow(for: category)
            }
        } header: {
            Text("Products")
        } footer: {
            Text("Assign feeds, pest treatments, and amendments to this plant.")
                .font(.system(size: 12))
        }
    }

    private func productCategoryRow(for category: ProductCategory) -> some View {
        let assigned = allProducts.filter { selectedProductIDs.contains($0.id) && $0.category == category }
        return Button {
            showProductPicker = category
        } label: {
            HStack(spacing: 10) {
                Image(systemName: category.sfSymbol)
                    .foregroundStyle(category.color)
                    .frame(width: 20)
                VStack(alignment: .leading, spacing: 2) {
                    Text(category.displayName)
                        .font(.system(size: 15))
                        .foregroundStyle(.primary)
                    if assigned.isEmpty {
                        Text("None assigned")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    } else {
                        Text(assigned.map(\.name).joined(separator: ", "))
                            .font(.system(size: 12))
                            .foregroundStyle(category.color)
                            .lineLimit(2)
                    }
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.secondary.opacity(0.5))
            }
        }
        .buttonStyle(.plain)
    }

    private var photoSection: some View {
        Section("Photos") {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(Array(photoImages.enumerated()), id: \.offset) { idx, img in
                        ZStack(alignment: .topTrailing) {
                            Image(uiImage: img)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 80, height: 80)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                            Button {
                                photoImages.remove(at: idx)
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 18))
                                    .foregroundStyle(.white)
                                    .background(Color.black.opacity(0.5), in: Circle())
                            }
                            .offset(x: 4, y: -4)
                        }
                    }

                    // Add from library
                    PhotosPicker(selection: $selectedItems, maxSelectionCount: 10, matching: .images) {
                        RoundedRectangle(cornerRadius: 10)
                            .fill(Color.tendBackground)
                            .frame(width: 80, height: 80)
                            .overlay {
                                Image(systemName: "photo.on.rectangle")
                                    .font(.system(size: 22))
                                    .foregroundStyle(Color.tendGreen)
                            }
                            .overlay(RoundedRectangle(cornerRadius: 10)
                                .strokeBorder(Color.tendGreen.opacity(0.3), lineWidth: 1.5))
                    }
                    .buttonStyle(.plain)

                    // Add from camera
                    Button {
                        showCamera = true
                    } label: {
                        RoundedRectangle(cornerRadius: 10)
                            .fill(Color.tendBackground)
                            .frame(width: 80, height: 80)
                            .overlay {
                                Image(systemName: "camera.fill")
                                    .font(.system(size: 22))
                                    .foregroundStyle(Color.tendGreen)
                            }
                            .overlay(RoundedRectangle(cornerRadius: 10)
                                .strokeBorder(Color.tendGreen.opacity(0.3), lineWidth: 1.5))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.vertical, 4)
            }
        }
    }

    private var identitySection: some View {
        Section("Plant") {
            LabeledContent("Nickname") {
                TextField("e.g. Monty", text: $name)
                    .multilineTextAlignment(.trailing)
            }
            LabeledContent("Species") {
                TextField("e.g. Monstera", text: $speciesName)
                    .multilineTextAlignment(.trailing)
                    .autocorrectionDisabled()
            }
            LabeledContent("Botanical name") {
                TextField("Optional", text: $botanicalName)
                    .multilineTextAlignment(.trailing)
                    .autocorrectionDisabled()
                    .italic()
            }
        }
    }

    private var locationSection: some View {
        Section("Location") {
            Toggle(isOn: $isIndoor) {
                Label(isIndoor ? "Indoor" : "Outdoor", systemImage: isIndoor ? "house.fill" : "sun.max.fill")
            }
            .tint(Color.tendGreen)

            LabeledContent(isIndoor ? "Room" : "Garden area") {
                TextField(isIndoor ? "e.g. Living Room" : "e.g. Back Garden", text: $location)
                    .multilineTextAlignment(.trailing)
            }

            LabeledContent("Light") {
                TextField("e.g. Bright indirect", text: $lightConditions)
                    .multilineTextAlignment(.trailing)
            }
        }
    }

    private var acquisitionSection: some View {
        Section("Details") {
            Toggle("Acquisition date", isOn: $hasAcquisitionDate)
                .tint(Color.tendGreen)
            if hasAcquisitionDate {
                DatePicker("Date", selection: $acquisitionDate, displayedComponents: .date)
                    .tint(Color.tendGreen)
            }
            LabeledContent("Pot size") {
                TextField("e.g. 15cm", text: $potSize)
                    .multilineTextAlignment(.trailing)
            }
            LabeledContent("Soil type") {
                TextField("e.g. Peat-free compost", text: $soilType)
                    .multilineTextAlignment(.trailing)
            }
        }
    }

    private var careSection: some View {
        Section {
            ForEach($taskConfigs) { $config in
                VStack(spacing: 0) {
                    Toggle(isOn: $config.isEnabled) {
                        Label(config.type.displayName, systemImage: config.type.sfSymbol)
                            .foregroundStyle(config.isEnabled ? config.type.color : .secondary)
                    }
                    .tint(config.type.color)

                    if config.isEnabled {
                        Divider()
                        HStack {
                            Text("Every")
                                .foregroundStyle(.secondary)
                            Spacer()
                            Stepper("\(config.intervalDays) day\(config.intervalDays == 1 ? "" : "s")",
                                    value: $config.intervalDays, in: 1...365)
                                .fixedSize()
                        }
                        .padding(.vertical, 6)
                    }
                }
            }
        } header: {
            Text("Care Tasks")
        } footer: {
            if dbMatch != nil {
                Button("Apply defaults for \(dbMatch!.commonName)") { applyDBDefaults() }
                    .font(.system(size: 13))
                    .foregroundStyle(Color.tendGreen)
            }
        }
    }

    private var aiSection: some View {
        Section("AI Care Lookup") {
            VStack(alignment: .leading, spacing: 8) {
                Text("Optionally use Claude to suggest care intervals for this species. Requires an Anthropic API key in Secrets.plist.")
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
                        Text(aiStatus == .loading ? "Looking up…" : "Identify care needs")
                    }
                    .foregroundStyle(aiStatus == .loading ? Color.secondary : Color.tendGreen)
                    .frame(maxWidth: .infinity)
                }
                .disabled(aiStatus == .loading || speciesName.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(.vertical, 4)
        }
    }

    private var notesSection: some View {
        Section("Notes") {
            TextEditor(text: $notes)
                .frame(minHeight: 80)
        }
    }

    // MARK: - Helpers

    private func loadPhotos(from items: [PhotosPickerItem]) {
        Task {
            for item in items {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    photoImages.append(image)
                }
            }
            selectedItems = []
        }
    }

    private func populateForEdit() {
        guard let p = plant else { return }
        name = p.name
        speciesName = p.speciesName
        botanicalName = p.botanicalName ?? ""
        location = p.location
        isIndoor = p.isIndoor
        lightConditions = p.lightConditions ?? ""
        potSize = p.potSize ?? ""
        soilType = p.soilType ?? ""
        notes = p.notes ?? ""
        if let date = p.acquisitionDate {
            acquisitionDate = date
            hasAcquisitionDate = true
        }
        photoImages = (p.photos ?? [])
            .sorted { $0.sortOrder < $1.sortOrder }
            .compactMap { UIImage(data: $0.imageData) }

        for task in (p.careTasks ?? []) where task.isEnabled {
            if let idx = taskConfigs.firstIndex(where: { $0.type == task.taskType }) {
                taskConfigs[idx].isEnabled = true
                taskConfigs[idx].intervalDays = task.intervalDays
            }
        }

        selectedProductIDs = Set((p.products ?? []).map(\.id))
    }

    private func applyDBDefaults() {
        guard let match = dbMatch else { return }
        if lightConditions.isEmpty, let light = match.light {
            lightConditions = light
        }
        for idx in taskConfigs.indices {
            let type = taskConfigs[idx].type
            if let optInterval = match.care[type.rawValue], let interval = optInterval {
                taskConfigs[idx].isEnabled = true
                taskConfigs[idx].intervalDays = interval
            }
        }
        if notes.isEmpty, let matchNotes = match.notes {
            notes = matchNotes
        }
    }

    private func fetchAI() {
        guard !speciesName.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        aiStatus = .loading
        aiError = nil
        Task {
            do {
                let result = try await AnthropicService.shared.fetchCareRecommendations(for: speciesName)
                applyAIResult(result)
                aiStatus = .done
            } catch {
                aiError = error.localizedDescription
                aiStatus = .error
            }
        }
    }

    private func applyAIResult(_ result: AICareResult) {
        let map: [CareTaskType: Int?] = [
            .water: result.intervals.water,
            .feed: result.intervals.feed,
            .prune: result.intervals.prune,
            .repot: result.intervals.repot,
            .rotate: result.intervals.rotate,
            .mist: result.intervals.mist,
        ]
        for idx in taskConfigs.indices {
            let type = taskConfigs[idx].type
            if let optDays = map[type], let days = optDays {
                taskConfigs[idx].isEnabled = true
                taskConfigs[idx].intervalDays = days
            }
        }
        if lightConditions.isEmpty, let light = result.lightConditions { lightConditions = light }
        if let aiNotes = result.careNotes, notes.isEmpty { notes = aiNotes }
    }

    private func save() {
        let target: Plant
        if let existing = plant {
            target = existing
        } else {
            target = Plant()
            context.insert(target)
        }

        target.name = name.trimmingCharacters(in: .whitespaces)
        target.speciesName = speciesName.trimmingCharacters(in: .whitespaces)
        target.botanicalName = botanicalName.isEmpty ? nil : botanicalName
        target.location = location
        target.isIndoor = isIndoor
        target.lightConditions = lightConditions.isEmpty ? nil : lightConditions
        target.potSize = potSize.isEmpty ? nil : potSize
        target.soilType = soilType.isEmpty ? nil : soilType
        target.notes = notes.isEmpty ? nil : notes
        target.acquisitionDate = hasAcquisitionDate ? acquisitionDate : nil

        // Sync photos
        let existing_photos = target.photos ?? []
        for photo in existing_photos { context.delete(photo) }
        target.photos = []
        for (idx, img) in photoImages.enumerated() {
            if let data = img.jpegDataCompressed {
                let photo = PlantPhoto(imageData: data, sortOrder: idx)
                photo.plant = target
                context.insert(photo)
                target.photos?.append(photo)
            }
        }

        // Sync care tasks
        let existingTasks = target.careTasks ?? []
        for t in existingTasks { context.delete(t) }
        target.careTasks = []
        let now = Date()
        for config in taskConfigs where config.isEnabled {
            let task = CareTask(taskType: config.type, intervalDays: config.intervalDays)
            task.nextDue = Calendar.current.date(byAdding: .day, value: config.intervalDays, to: now)
            task.plant = target
            context.insert(task)
            target.careTasks?.append(task)
            NotificationService.shared.schedule(task: task, plant: target)
        }

        // Sync product assignments
        target.products = allProducts.filter { selectedProductIDs.contains($0.id) }

        WidgetReloadService.reloadAll()
        dismiss()
    }
}
