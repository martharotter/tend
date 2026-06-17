import SwiftUI
import SwiftData

struct StarterProductsImportView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var existingProducts: [Product]

    @State private var selectedNames: Set<String> = []

    private var entries: [StarterProductEntry] { StarterProductsService.all }

    private var existingNameKeys: Set<String> {
        Set(existingProducts.map { $0.name.lowercased() })
    }

    private var entriesByCategory: [(ProductCategory, [StarterProductEntry])] {
        ProductCategory.allCases.compactMap { cat in
            let items = entries.filter { $0.category == cat }
            return items.isEmpty ? nil : (cat, items)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(entriesByCategory, id: \.0) { category, items in
                    Section(category.pluralName) {
                        ForEach(items, id: \.name) { entry in
                            let key = entry.name.lowercased()
                            let alreadyExists = existingNameKeys.contains(key)
                            HStack(spacing: 12) {
                                ZStack {
                                    Circle()
                                        .fill(category.color.opacity(0.12))
                                        .frame(width: 32, height: 32)
                                    Image(systemName: category.sfSymbol)
                                        .font(.system(size: 14))
                                        .foregroundStyle(category.color)
                                }

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(entry.name)
                                        .font(.system(size: 15))
                                        .foregroundStyle(alreadyExists ? .secondary : .primary)
                                    if let form = entry.form {
                                        Text(form.displayName + (alreadyExists ? " — already in library" : ""))
                                            .font(.system(size: 12))
                                            .foregroundStyle(.secondary)
                                    } else if alreadyExists {
                                        Text("Already in library")
                                            .font(.system(size: 12))
                                            .foregroundStyle(.secondary)
                                    }
                                }

                                Spacer()

                                if alreadyExists {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(Color.secondary.opacity(0.35))
                                        .font(.system(size: 20))
                                } else {
                                    Image(systemName: selectedNames.contains(key) ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(selectedNames.contains(key) ? Color.tendGreen : Color.secondary.opacity(0.4))
                                        .font(.system(size: 20))
                                }
                            }
                            .contentShape(Rectangle())
                            .onTapGesture {
                                guard !alreadyExists else { return }
                                if selectedNames.contains(key) { selectedNames.remove(key) }
                                else { selectedNames.insert(key) }
                            }
                            .opacity(alreadyExists ? 0.6 : 1)
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.tendBackground)
            .navigationTitle("Starter Products")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Import \(selectedNames.count)") { importSelected() }
                        .fontWeight(.semibold)
                        .disabled(selectedNames.isEmpty)
                }
            }
        }
    }

    private func importSelected() {
        let toImport = entries.filter { selectedNames.contains($0.name.lowercased()) }
        StarterProductsService.importSelected(toImport, existingNames: existingNameKeys, into: context)
        dismiss()
    }
}
