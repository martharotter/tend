import SwiftUI
import SwiftData

struct ProductPickerSheet: View {
    let category: ProductCategory
    @Binding var selectedIDs: Set<UUID>

    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Product.name) private var allProducts: [Product]

    @State private var showAddProduct = false

    private var relevant: [Product] {
        allProducts.filter { $0.category == category && !$0.isArchived }
    }

    var body: some View {
        NavigationStack {
            List {
                if relevant.isEmpty {
                    ContentUnavailableView(
                        "No \(category.pluralName)",
                        systemImage: category.sfSymbol,
                        description: Text("Add one below.")
                    )
                    .listRowBackground(Color.clear)
                } else {
                    Section {
                        ForEach(relevant) { product in
                            let isSelected = selectedIDs.contains(product.id)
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
                                    Text(product.name)
                                        .font(.system(size: 15))
                                    if let form = product.form {
                                        Text(form.displayName)
                                            .font(.system(size: 12))
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                Spacer()
                                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(isSelected ? category.color : Color.secondary.opacity(0.4))
                                    .font(.system(size: 22))
                            }
                            .contentShape(Rectangle())
                            .onTapGesture {
                                if isSelected { selectedIDs.remove(product.id) }
                                else { selectedIDs.insert(product.id) }
                            }
                        }
                    }
                }

                Section {
                    Button {
                        showAddProduct = true
                    } label: {
                        Label("New \(category.displayName)", systemImage: "plus.circle.fill")
                            .foregroundStyle(category.color)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.tendBackground)
            .navigationTitle(category.pluralName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
            .sheet(isPresented: $showAddProduct) {
                ProductAddEditView(initialCategory: category)
            }
        }
    }
}
