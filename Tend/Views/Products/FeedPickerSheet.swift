import SwiftUI

struct FeedPickerSheet: View {
    let task: CareTask
    var onComplete: (() -> Void)? = nil

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var selectedIDs: Set<UUID> = []
    @State private var useSomethingElse = false
    @State private var freeFormName = ""

    private var feedProducts: [Product] {
        ((task.plant?.products) ?? []).filter { $0.category == .feed && !$0.isArchived }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(feedProducts) { product in
                        let isSelected = selectedIDs.contains(product.id)
                        HStack(spacing: 12) {
                            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(isSelected ? Color.tendGreen : Color.secondary.opacity(0.4))
                                .font(.system(size: 22))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(product.name)
                                    .font(.system(size: 15))
                                if let form = product.form {
                                    Text(form.displayName)
                                        .font(.system(size: 12))
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                        }
                        .contentShape(Rectangle())
                        .onTapGesture {
                            if isSelected { selectedIDs.remove(product.id) }
                            else { selectedIDs.insert(product.id) }
                            useSomethingElse = false
                        }
                    }
                } header: {
                    Text("Which feed did you use?")
                }

                Section {
                    HStack(spacing: 12) {
                        Image(systemName: useSomethingElse ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(useSomethingElse ? Color.secondary : Color.secondary.opacity(0.4))
                            .font(.system(size: 22))
                        Text("Something else…")
                            .font(.system(size: 15))
                            .foregroundStyle(useSomethingElse ? .primary : .secondary)
                        Spacer()
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        useSomethingElse.toggle()
                        if useSomethingElse { selectedIDs = [] }
                    }

                    if useSomethingElse {
                        TextField("Product name", text: $freeFormName)
                            .font(.system(size: 15))
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.tendBackground)
            .navigationTitle("Record Feed")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Mark Done") { confirm() }
                        .fontWeight(.semibold)
                        .foregroundStyle(Color.tendGreen)
                }
            }
            .onAppear { prePopulate() }
        }
    }

    private func prePopulate() {
        let history = (task.plant?.careHistory ?? [])
            .filter { $0.taskType == .feed && !$0.isSkipped && !($0.productsUsed ?? []).isEmpty }
            .sorted { $0.completedAt > $1.completedAt }
        guard let most = history.first else { return }
        let assignedIDs = Set(feedProducts.map(\.id))
        selectedIDs = Set((most.productsUsed ?? []).map(\.id)).intersection(assignedIDs)
    }

    private func confirm() {
        let event = task.markDone()
        guard let plant = task.plant else { dismiss(); return }
        event.plant = plant
        if !selectedIDs.isEmpty {
            event.productsUsed = feedProducts.filter { selectedIDs.contains($0.id) }
        }
        if useSomethingElse {
            let trimmed = freeFormName.trimmingCharacters(in: .whitespaces)
            if !trimmed.isEmpty { event.freeFormProduct = trimmed }
        }
        context.insert(event)
        plant.careHistory = (plant.careHistory ?? []) + [event]
        NotificationService.shared.schedule(task: task, plant: plant)
        WidgetReloadService.reloadAll()
        onComplete?()
        dismiss()
    }
}
