import SwiftUI
import SwiftData

struct ProductsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Product.name) private var allProducts: [Product]

    @State private var showAddSheet = false
    @State private var showArchived = false
    @State private var showImportSheet = false

    private var activeProducts: [Product] { allProducts.filter { !$0.isArchived } }
    private var archivedProducts: [Product] { allProducts.filter { $0.isArchived } }

    var body: some View {
        NavigationStack {
            Group {
                if allProducts.isEmpty {
                    emptyState
                } else {
                    productList
                }
            }
            .background(Color.tendBackground)
            .navigationTitle("Products")
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        showAddSheet = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 22))
                            .foregroundStyle(Color.tendGreen)
                    }
                }
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Button {
                            showImportSheet = true
                        } label: {
                            Label("Import starter products", systemImage: "square.and.arrow.down")
                        }
                        Divider()
                        Toggle("Show archived", isOn: $showArchived)
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
            .sheet(isPresented: $showAddSheet) {
                ProductAddEditView()
            }
            .sheet(isPresented: $showImportSheet) {
                StarterProductsImportView()
            }
        }
    }

    // MARK: - List

    private var productList: some View {
        List {
            ForEach(ProductCategory.allCases) { category in
                let products = activeProducts.filter { $0.category == category }
                if !products.isEmpty {
                    Section(category.pluralName) {
                        ForEach(products) { product in
                            NavigationLink(destination: ProductDetailView(product: product)) {
                                ProductRow(product: product)
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button("Archive") {
                                    withAnimation { product.isArchived = true }
                                }
                                .tint(.orange)
                            }
                        }
                    }
                }
            }

            if showArchived && !archivedProducts.isEmpty {
                Section("Archived") {
                    ForEach(archivedProducts) { product in
                        NavigationLink(destination: ProductDetailView(product: product)) {
                            ProductRow(product: product)
                        }
                        .swipeActions(edge: .leading, allowsFullSwipe: true) {
                            Button("Unarchive") {
                                withAnimation { product.isArchived = false }
                            }
                            .tint(Color.tendGreen)
                        }
                    }
                }
            }

            if !archivedProducts.isEmpty && !showArchived {
                Section {
                    Button {
                        withAnimation { showArchived = true }
                    } label: {
                        HStack {
                            Image(systemName: "archivebox")
                                .foregroundStyle(.secondary)
                            Text("\(archivedProducts.count) archived product\(archivedProducts.count == 1 ? "" : "s")")
                                .foregroundStyle(.secondary)
                        }
                        .font(.system(size: 14))
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
    }

    // MARK: - Empty state

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "drop.fill")
                .font(.system(size: 60))
                .foregroundStyle(Color.tendGreen.opacity(0.4))
            Text("No products yet")
                .font(.system(size: 20, weight: .semibold))
            Text("Add feeds, treatments, and amendments to track what you use on your plants.")
                .font(.system(size: 15))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
            HStack(spacing: 12) {
                Button {
                    showAddSheet = true
                } label: {
                    Label("Add Product", systemImage: "plus")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 11)
                        .background(Color.tendGreen)
                        .clipShape(Capsule())
                }
                Button {
                    showImportSheet = true
                } label: {
                    Label("Import starters", systemImage: "square.and.arrow.down")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color.tendGreen)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 11)
                        .background(Color.white)
                        .clipShape(Capsule())
                        .shadow(color: .black.opacity(0.07), radius: 4, x: 0, y: 2)
                }
            }
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - ProductRow

private struct ProductRow: View {
    let product: Product

    private var plantCount: Int { (product.plants ?? []).count }

    private var thumbnail: UIImage? {
        guard let data = product.photoData else { return nil }
        return UIImage(data: data)?.resized(maxDimension: 88)
    }

    var body: some View {
        HStack(spacing: 12) {
            if let img = thumbnail {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 44, height: 44)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            } else {
                RoundedRectangle(cornerRadius: 8)
                    .fill(product.category.color.opacity(0.12))
                    .frame(width: 44, height: 44)
                    .overlay {
                        Image(systemName: product.category.sfSymbol)
                            .font(.system(size: 18))
                            .foregroundStyle(product.category.color)
                    }
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(product.name)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(product.isArchived ? .secondary : .primary)
                HStack(spacing: 4) {
                    if let form = product.form {
                        Text(form.displayName)
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    if plantCount > 0 {
                        if product.form != nil {
                            Text("·").foregroundStyle(.secondary).font(.system(size: 12))
                        }
                        Text("Used by \(plantCount) plant\(plantCount == 1 ? "" : "s")")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .opacity(product.isArchived ? 0.65 : 1)
        .padding(.vertical, 2)
    }
}
