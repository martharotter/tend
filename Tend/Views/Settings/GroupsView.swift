import SwiftUI
import SwiftData

// MARK: - GroupsView

struct GroupsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \PlantGroup.name) private var groups: [PlantGroup]

    @State private var showAddSheet = false
    @State private var editingGroup: PlantGroup?

    var body: some View {
        List {
            if groups.isEmpty {
                ContentUnavailableView(
                    "No Groups",
                    systemImage: "folder",
                    description: Text("Tap + to create a group.")
                )
                .listRowBackground(Color.clear)
            } else {
                ForEach(groups) { group in
                    GroupRow(group: group)
                        .contentShape(Rectangle())
                        .onTapGesture { editingGroup = group }
                }
                .onDelete(perform: deleteGroups)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.tendBackground)
        .navigationTitle("Groups")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if !groups.isEmpty { EditButton() }
                Button { showAddSheet = true } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $showAddSheet) {
            GroupEditSheet(group: nil)
        }
        .sheet(item: $editingGroup) { group in
            GroupEditSheet(group: group)
        }
    }

    private func deleteGroups(at offsets: IndexSet) {
        for idx in offsets { context.delete(groups[idx]) }
    }
}

// MARK: - GroupRow

private struct GroupRow: View {
    let group: PlantGroup

    private var plantCount: Int { (group.plants ?? []).count }

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(groupColor.opacity(0.15))
                    .frame(width: 36, height: 36)
                if let emoji = group.emoji, !emoji.isEmpty {
                    Text(emoji)
                        .font(.system(size: 18))
                } else {
                    Image(systemName: "folder.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(groupColor)
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(group.name)
                    .font(.system(size: 15, weight: .medium))
                Text("\(plantCount) \(plantCount == 1 ? "plant" : "plants")")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color.secondary.opacity(0.5))
        }
        .padding(.vertical, 4)
    }

    private var groupColor: Color {
        guard let hex = group.colorHex else { return Color.tendGreen }
        return Color(hex: hex) ?? Color.tendGreen
    }
}

// MARK: - GroupEditSheet

struct GroupEditSheet: View {
    let group: PlantGroup?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Plant.name) private var allPlants: [Plant]

    @State private var name = ""
    @State private var emoji = ""
    @State private var selectedColorHex: String? = nil
    @State private var memberIDs: Set<UUID> = []

    private var isCreating: Bool { group == nil }

    private static let presetColors: [(label: String, hex: String)] = [
        ("Green",  "#4A7C59"),
        ("Teal",   "#3A8A7B"),
        ("Blue",   "#5B8DB8"),
        ("Purple", "#7B5CB8"),
        ("Pink",   "#D4607A"),
        ("Orange", "#E07B39"),
        ("Brown",  "#8B6347"),
        ("Moss",   "#5A6E3A"),
    ]

    var body: some View {
        NavigationStack {
            Form {
                identitySection
                colorSection
                plantsSection
            }
            .scrollContentBackground(.hidden)
            .background(Color.tendBackground)
            .navigationTitle(isCreating ? "New Group" : "Edit Group")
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

    private var identitySection: some View {
        Section("Group") {
            LabeledContent("Name") {
                TextField("e.g. Succulents", text: $name)
                    .multilineTextAlignment(.trailing)
            }
            LabeledContent("Emoji") {
                TextField("Optional", text: $emoji)
                    .multilineTextAlignment(.trailing)
                    .onChange(of: emoji) { _, new in
                        // Keep at most one character
                        if new.count > 1 { emoji = String(new.prefix(1)) }
                    }
            }
        }
    }

    private var colorSection: some View {
        Section("Color") {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 8), spacing: 10) {
                ForEach(Self.presetColors, id: \.hex) { option in
                    let isSelected = selectedColorHex == option.hex
                    Circle()
                        .fill(Color(hex: option.hex) ?? Color.tendGreen)
                        .frame(width: 30, height: 30)
                        .overlay(
                            Circle()
                                .strokeBorder(.white, lineWidth: isSelected ? 3 : 0)
                        )
                        .overlay(
                            Circle()
                                .strokeBorder(
                                    isSelected ? (Color(hex: option.hex) ?? Color.tendGreen) : Color.clear,
                                    lineWidth: isSelected ? 2 : 0
                                )
                                .padding(-3)
                        )
                        .onTapGesture {
                            selectedColorHex = isSelected ? nil : option.hex
                        }
                        .animation(.easeInOut(duration: 0.15), value: isSelected)
                }
            }
            .padding(.vertical, 6)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
        }
    }

    @ViewBuilder
    private var plantsSection: some View {
        Section {
            if allPlants.isEmpty {
                Text("No plants yet.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(allPlants) { plant in
                    let isMember = memberIDs.contains(plant.id)
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(plant.name)
                                .font(.system(size: 15))
                            Text(plant.speciesName)
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if isMember {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(Color.tendGreen)
                                .font(.system(size: 20))
                        } else {
                            Image(systemName: "circle")
                                .foregroundStyle(.secondary.opacity(0.5))
                                .font(.system(size: 20))
                        }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        withAnimation(.easeInOut(duration: 0.1)) {
                            if isMember { memberIDs.remove(plant.id) }
                            else { memberIDs.insert(plant.id) }
                        }
                    }
                }
            }
        } header: {
            Text("Plants")
        } footer: {
            if !allPlants.isEmpty {
                Text("\(memberIDs.count) of \(allPlants.count) selected")
            }
        }
    }

    // MARK: - Logic

    private func populateForEdit() {
        guard let g = group else { return }
        name = g.name
        emoji = g.emoji ?? ""
        selectedColorHex = g.colorHex
        memberIDs = Set((g.plants ?? []).map(\.id))
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }

        let target: PlantGroup
        if let existing = group {
            target = existing
        } else {
            target = PlantGroup(name: trimmed)
            context.insert(target)
        }

        target.name = trimmed
        target.emoji = emoji.isEmpty ? nil : emoji
        target.colorHex = selectedColorHex
        target.plants = allPlants.filter { memberIDs.contains($0.id) }

        dismiss()
    }
}

// MARK: - Color(hex:)

private extension Color {
    init?(hex: String) {
        let h = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        guard h.count == 6, let value = UInt64(h, radix: 16) else { return nil }
        self.init(
            red:   Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8)  & 0xFF) / 255,
            blue:  Double( value        & 0xFF) / 255
        )
    }
}
