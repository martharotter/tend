import SwiftUI
import SwiftData

struct CollectionView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Plant.createdAt) private var plants: [Plant]
    @Query(sort: \PlantGroup.name) private var allGroups: [PlantGroup]

    @State private var searchText = ""
    @State private var filterIndoor: Bool? = nil
    @State private var filterRoom: String? = nil
    @State private var filterTaskType: CareTaskType? = nil
    @State private var filterGroup: PlantGroup? = nil
    @State private var showAddPlant = false
    @State private var selectedPlant: Plant?
    @State private var isSelectMode = false
    @State private var selectedIDs: Set<UUID> = []
    @State private var showReschedule = false

    private var availableRooms: [String] {
        Array(Set(plants.map { $0.location }.filter { !$0.isEmpty })).sorted()
    }

    private var filteredPlants: [Plant] {
        plants.filter { plant in
            let matchesSearch = searchText.isEmpty ||
                plant.name.localizedCaseInsensitiveContains(searchText) ||
                plant.speciesName.localizedCaseInsensitiveContains(searchText) ||
                plant.location.localizedCaseInsensitiveContains(searchText)
            let matchesEnvironment = filterIndoor == nil || plant.isIndoor == filterIndoor
            let matchesRoom = filterRoom == nil || plant.location == filterRoom
            let matchesTask = filterTaskType == nil ||
                (plant.careTasks ?? []).contains { $0.taskType == filterTaskType! && $0.isEnabled }
            let matchesGroup: Bool
            if let fg = filterGroup {
                let ids = Set((plant.groups ?? []).map(\.id))
                matchesGroup = ids.contains(fg.id)
            } else {
                matchesGroup = true
            }
            return matchesSearch && matchesEnvironment && matchesRoom && matchesTask && matchesGroup
        }
    }

    private var selectedPlants: [Plant] {
        filteredPlants.filter { selectedIDs.contains($0.id) }
    }

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
    ]

    var body: some View {
        NavigationStack {
            Group {
                if plants.isEmpty {
                    emptyStateView
                } else {
                    plantGrid
                }
            }
            .background(Color.tendBackground)
            .navigationTitle(isSelectMode ? "\(selectedIDs.count) Selected" : "Plants")
            .searchable(text: $searchText, prompt: "Search plants")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if isSelectMode {
                        Button("Done") { exitSelectMode() }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    if isSelectMode {
                        HStack(spacing: 12) {
                            if !selectedIDs.isEmpty {
                                Button("Reschedule…") { showReschedule = true }
                                    .foregroundStyle(Color.tendGreen)
                                    .fontWeight(.semibold)
                            }
                            Button("Select All") {
                                withAnimation(.easeInOut(duration: 0.15)) {
                                    selectedIDs = Set(filteredPlants.map(\.id))
                                }
                            }
                        }
                    } else {
                        HStack(spacing: 12) {
                            Button("Select") { isSelectMode = true }
                                .foregroundStyle(Color.secondary)
                            Button {
                                showAddPlant = true
                            } label: {
                                Image(systemName: "plus.circle.fill")
                                    .font(.system(size: 22))
                                    .foregroundStyle(Color.tendGreen)
                            }
                        }
                    }
                }
            }
            .sheet(isPresented: $showAddPlant) {
                AddEditPlantView()
            }
            .sheet(isPresented: $showReschedule) {
                RescheduleSheet(
                    selectedPlants: selectedPlants,
                    activeRoom: filterRoom,
                    activeIsIndoor: filterIndoor,
                    activeGroup: filterGroup
                )
            }
            .navigationDestination(item: $selectedPlant) { plant in
                PlantDetailView(plant: plant)
            }
        }
    }

    // MARK: - Grid

    private var plantGrid: some View {
        ScrollView {
            filterChipsRow
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(filteredPlants) { plant in
                    plantCell(for: plant)
                }
            }
            .padding(16)
        }
    }

    @ViewBuilder
    private func plantCell(for plant: Plant) -> some View {
        let isSelected = selectedIDs.contains(plant.id)
        ZStack(alignment: .topLeading) {
            PlantCardView(plant: plant)
                .opacity(isSelectMode && !isSelected ? 0.65 : 1.0)

            if isSelectMode {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(isSelected ? Color.tendGreen : .white)
                    .shadow(color: .black.opacity(0.35), radius: 2, x: 0, y: 1)
                    .padding(6)
            }
        }
        .animation(.easeInOut(duration: 0.15), value: isSelectMode)
        .animation(.easeInOut(duration: 0.1), value: isSelected)
        .contentShape(Rectangle())
        .onTapGesture {
            if isSelectMode {
                toggleSelection(plant)
            } else {
                selectedPlant = plant
            }
        }
        .onLongPressGesture(minimumDuration: 0.4) {
            if !isSelectMode {
                withAnimation(.spring(response: 0.3)) {
                    isSelectMode = true
                }
            }
            toggleSelection(plant)
        }
    }

    // MARK: - Filter chips

    private var filterChipsRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                FilterChip("Indoor", systemImage: "house.fill", isActive: filterIndoor == true) {
                    filterIndoor = filterIndoor == true ? nil : true
                }
                FilterChip("Outdoor", systemImage: "sun.max.fill", isActive: filterIndoor == false) {
                    filterIndoor = filterIndoor == false ? nil : false
                }

                if !availableRooms.isEmpty {
                    chipDivider
                    ForEach(availableRooms, id: \.self) { room in
                        FilterChip(room, systemImage: "mappin", isActive: filterRoom == room) {
                            filterRoom = filterRoom == room ? nil : room
                        }
                    }
                }

                chipDivider
                ForEach(CareTaskType.allCases) { type in
                    FilterChip(type.displayName, systemImage: type.sfSymbol, isActive: filterTaskType == type) {
                        filterTaskType = filterTaskType == type ? nil : type
                    }
                }

                if !allGroups.isEmpty {
                    chipDivider
                    ForEach(allGroups) { group in
                        let label = [(group.emoji ?? ""), group.name]
                            .filter { !$0.isEmpty }.joined(separator: " ")
                        FilterChip(label, systemImage: "folder.fill", isActive: filterGroup?.id == group.id) {
                            filterGroup = filterGroup?.id == group.id ? nil : group
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
    }

    private var chipDivider: some View {
        Color.secondary.opacity(0.25)
            .frame(width: 1, height: 18)
            .padding(.horizontal, 2)
    }

    // MARK: - Empty state

    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Image(systemName: "leaf.fill")
                .font(.system(size: 60))
                .foregroundStyle(Color.tendGreenLight.opacity(0.5))
            Text("No plants yet")
                .font(.system(size: 20, weight: .semibold))
            Text("Add your first plant to start tracking care.")
                .font(.system(size: 15))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
            Button {
                showAddPlant = true
            } label: {
                Label("Add Plant", systemImage: "plus")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .background(Color.tendGreen)
                    .clipShape(Capsule())
            }
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Helpers

    private func toggleSelection(_ plant: Plant) {
        withAnimation(.easeInOut(duration: 0.1)) {
            if selectedIDs.contains(plant.id) {
                selectedIDs.remove(plant.id)
            } else {
                selectedIDs.insert(plant.id)
            }
        }
    }

    private func exitSelectMode() {
        withAnimation {
            isSelectMode = false
            selectedIDs = []
        }
    }
}

// MARK: - FilterChip

private struct FilterChip: View {
    let title: String
    let systemImage: String
    let isActive: Bool
    let action: () -> Void

    init(_ title: String, systemImage: String, isActive: Bool, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.isActive = isActive
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.system(size: 12, weight: .medium))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(isActive ? Color.tendGreen : Color.white)
                .foregroundStyle(isActive ? .white : Color.secondary)
                .clipShape(Capsule())
                .shadow(color: .black.opacity(0.06), radius: 2, x: 0, y: 1)
        }
        .buttonStyle(.plain)
        .animation(.easeInOut(duration: 0.15), value: isActive)
    }
}
