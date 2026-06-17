import SwiftUI
import SwiftData

struct ProductDetailView: View {
    @Bindable var product: Product

    @State private var showEdit = false
    @State private var showUnarchiveAlert = false

    private var assignedPlants: [Plant] {
        (product.plants ?? []).sorted { $0.name < $1.name }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                photoCard
                infoCard
                if !assignedPlants.isEmpty { plantsCard }
                if product.isArchived { unarchiveButton }
            }
            .padding(16)
            .padding(.bottom, 32)
        }
        .background(Color.tendBackground)
        .navigationTitle(product.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit") { showEdit = true }
            }
        }
        .sheet(isPresented: $showEdit) {
            ProductAddEditView(product: product)
        }
        .alert("Unarchive \(product.name)?", isPresented: $showUnarchiveAlert) {
            Button("Unarchive") { product.isArchived = false }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The product will reappear in pickers and the main list.")
        }
    }

    // MARK: - Cards

    @ViewBuilder
    private var photoCard: some View {
        if let data = product.photoData, let img = UIImage(data: data) {
            Image(uiImage: img)
                .resizable()
                .scaledToFill()
                .frame(maxWidth: .infinity)
                .frame(height: 200)
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: 14))
        }
    }

    private var infoCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header row
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(product.category.color.opacity(0.15))
                        .frame(width: 40, height: 40)
                    Image(systemName: product.category.sfSymbol)
                        .font(.system(size: 18))
                        .foregroundStyle(product.category.color)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(product.name)
                        .font(.system(size: 20, weight: .bold))
                    HStack(spacing: 6) {
                        Text(product.category.displayName)
                            .font(.system(size: 13))
                            .foregroundStyle(product.category.color)
                        if let form = product.form {
                            Text("·")
                                .foregroundStyle(.secondary)
                            Text(form.displayName)
                                .font(.system(size: 13))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                Spacer()
                if product.isArchived {
                    Text("Archived")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.secondary.opacity(0.12))
                        .clipShape(Capsule())
                }
            }

            if let d = product.dilutionNotes {
                infoRow(label: "Dilution", value: d, icon: "drop.fill")
            }
            if let d = product.dosageNotes {
                infoRow(label: "Dosage", value: d, icon: "info.circle.fill")
            }
            if let p = product.purchasedFrom {
                infoRow(label: "From", value: p, icon: "storefront.fill")
            }
            if let n = product.notes {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Notes")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Text(n)
                        .font(.system(size: 14))
                        .foregroundStyle(.primary)
                }
                .padding(.top, 4)
            }
        }
        .padding(14)
        .tendCard()
    }

    private func infoRow(label: String, value: String, icon: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 13))
                .foregroundStyle(product.category.color.opacity(0.7))
                .frame(width: 16)
            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.system(size: 14))
            }
        }
    }

    private var plantsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Assigned Plants")
                .tendSectionHeader()

            VStack(spacing: 0) {
                ForEach(Array(assignedPlants.enumerated()), id: \.element.id) { idx, plant in
                    NavigationLink(destination: PlantDetailView(plant: plant)) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(plant.name)
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundStyle(.primary)
                                Text(plant.speciesName)
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.secondary.opacity(0.5))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                    }
                    if idx < assignedPlants.count - 1 {
                        Divider().padding(.horizontal, 14)
                    }
                }
            }
            .tendCard()
        }
    }

    private var unarchiveButton: some View {
        Button {
            showUnarchiveAlert = true
        } label: {
            Label("Unarchive product", systemImage: "arrow.uturn.backward")
                .frame(maxWidth: .infinity)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Color.tendGreen)
                .padding(.vertical, 14)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .shadow(color: .black.opacity(0.06), radius: 4, x: 0, y: 2)
        }
        .buttonStyle(.plain)
    }
}
