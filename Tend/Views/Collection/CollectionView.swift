import SwiftUI
import SwiftData

struct CollectionView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Plant.createdAt) private var plants: [Plant]

    @State private var searchText = ""
    @State private var filterIndoor: Bool? = nil
    @State private var showAddPlant = false
    @State private var selectedPlant: Plant?

    private var filteredPlants: [Plant] {
        plants.filter { plant in
            let matchesSearch = searchText.isEmpty ||
                plant.name.localizedCaseInsensitiveContains(searchText) ||
                plant.speciesName.localizedCaseInsensitiveContains(searchText) ||
                plant.location.localizedCaseInsensitiveContains(searchText)
            let matchesFilter = filterIndoor == nil || plant.isIndoor == filterIndoor
            return matchesSearch && matchesFilter
        }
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
            .navigationTitle("Plants")
            .searchable(text: $searchText, prompt: "Search plants")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    filterMenu
                }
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
        }
    }

    private var plantGrid: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(filteredPlants) { plant in
                    PlantCardView(plant: plant)
                        .onTapGesture { selectedPlant = plant }
                }
            }
            .padding(16)
        }
    }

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

    private var filterMenu: some View {
        Menu {
            Button("All Plants") { filterIndoor = nil }
            Button("Indoor") { filterIndoor = true }
            Button("Outdoor") { filterIndoor = false }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "line.3.horizontal.decrease.circle")
                if let f = filterIndoor {
                    Text(f ? "Indoor" : "Outdoor")
                        .font(.system(size: 13))
                }
            }
            .foregroundStyle(filterIndoor != nil ? Color.tendGreen : Color.secondary)
        }
    }
}
