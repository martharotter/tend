import SwiftUI
import SwiftData
import PhotosUI

struct ProductAddEditView: View {
    var product: Product? = nil
    var initialCategory: ProductCategory = .feed

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var category = ProductCategory.feed
    @State private var form: ProductForm? = nil
    @State private var dilutionNotes = ""
    @State private var dosageNotes = ""
    @State private var purchasedFrom = ""
    @State private var notes = ""
    @State private var photoImage: UIImage? = nil
    @State private var selectedItem: PhotosPickerItem? = nil
    @State private var showCamera = false
    @State private var showArchiveAlert = false

    private var isEditing: Bool { product != nil }

    var body: some View {
        NavigationStack {
            Form {
                photoSection
                basicSection
                usageSection
                purchaseSection
                notesSection
                if isEditing { archiveSection }
            }
            .scrollContentBackground(.hidden)
            .background(Color.tendBackground)
            .navigationTitle(isEditing ? "Edit Product" : "New Product")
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
            .onChange(of: selectedItem) { _, item in loadPhoto(from: item) }
            .onAppear {
                populate()
                if product == nil { category = initialCategory }
            }
            .sheet(isPresented: $showCamera) {
                CameraPickerView { img in
                    if let img { photoImage = img }
                }
            }
            .alert("Archive \(product?.name ?? "product")?", isPresented: $showArchiveAlert) {
                Button("Archive", role: .destructive) {
                    product?.isArchived = true
                    dismiss()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("The product will be hidden from pickers. Its care history references are kept.")
            }
        }
    }

    // MARK: - Sections

    private var photoSection: some View {
        Section("Photo") {
            HStack(spacing: 14) {
                ZStack {
                    if let img = photoImage {
                        Image(uiImage: img)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 80, height: 80)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                    } else {
                        RoundedRectangle(cornerRadius: 10)
                            .fill(category.color.opacity(0.12))
                            .frame(width: 80, height: 80)
                            .overlay {
                                Image(systemName: category.sfSymbol)
                                    .font(.system(size: 28))
                                    .foregroundStyle(category.color.opacity(0.5))
                            }
                    }
                    if photoImage != nil {
                        Button {
                            photoImage = nil
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 18))
                                .foregroundStyle(.white)
                                .background(Color.black.opacity(0.5), in: Circle())
                        }
                        .offset(x: 28, y: -28)
                    }
                }

                VStack(spacing: 8) {
                    PhotosPicker(selection: $selectedItem, matching: .images) {
                        Label("Photo Library", systemImage: "photo.on.rectangle")
                            .font(.system(size: 14))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(Color.tendGreen)

                    Button {
                        showCamera = true
                    } label: {
                        Label("Camera", systemImage: "camera.fill")
                            .font(.system(size: 14))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(Color.tendGreen)
                }
            }
            .padding(.vertical, 4)
            .listRowBackground(Color.clear)
        }
    }

    private var basicSection: some View {
        Section("Product") {
            LabeledContent("Name") {
                TextField("e.g. Tomorite", text: $name)
                    .multilineTextAlignment(.trailing)
            }

            Picker("Category", selection: $category) {
                ForEach(ProductCategory.allCases) { cat in
                    Label(cat.displayName, systemImage: cat.sfSymbol).tag(cat)
                }
            }
            .pickerStyle(.menu)

            Picker("Form", selection: $form) {
                Text("Not specified").tag(ProductForm?.none)
                ForEach(ProductForm.allCases) { f in
                    Text(f.displayName).tag(ProductForm?.some(f))
                }
            }
            .pickerStyle(.menu)
        }
    }

    private var usageSection: some View {
        Section("Usage") {
            LabeledContent("Dilution") {
                TextField("e.g. 20ml per 4.5L water", text: $dilutionNotes)
                    .multilineTextAlignment(.trailing)
            }
            LabeledContent("Dosage") {
                TextField("e.g. Apply every 7 days", text: $dosageNotes)
                    .multilineTextAlignment(.trailing)
            }
        }
    }

    private var purchaseSection: some View {
        Section("Purchase") {
            LabeledContent("Bought from") {
                TextField("e.g. Woodies, Mr Middleton", text: $purchasedFrom)
                    .multilineTextAlignment(.trailing)
            }
        }
    }

    private var notesSection: some View {
        Section("Notes") {
            TextEditor(text: $notes)
                .frame(minHeight: 72)
        }
    }

    @ViewBuilder
    private var archiveSection: some View {
        Section {
            Button("Archive product", role: .destructive) {
                showArchiveAlert = true
            }
        } footer: {
            Text("Archived products are hidden from pickers but their care history references are preserved.")
                .font(.system(size: 12))
        }
    }

    // MARK: - Logic

    private func populate() {
        guard let p = product else { return }
        name = p.name
        category = p.category
        form = p.form
        dilutionNotes = p.dilutionNotes ?? ""
        dosageNotes = p.dosageNotes ?? ""
        purchasedFrom = p.purchasedFrom ?? ""
        notes = p.notes ?? ""
        if let data = p.photoData { photoImage = UIImage(data: data) }
    }

    private func loadPhoto(from item: PhotosPickerItem?) {
        guard let item else { return }
        Task {
            if let data = try? await item.loadTransferable(type: Data.self),
               let img = UIImage(data: data) {
                photoImage = img
            }
            selectedItem = nil
        }
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }

        let target: Product
        if let existing = product {
            target = existing
        } else {
            target = Product(name: trimmed, category: category)
            context.insert(target)
        }

        target.name = trimmed
        target.category = category
        target.form = form
        target.dilutionNotes = dilutionNotes.isEmpty ? nil : dilutionNotes
        target.dosageNotes = dosageNotes.isEmpty ? nil : dosageNotes
        target.purchasedFrom = purchasedFrom.isEmpty ? nil : purchasedFrom
        target.notes = notes.isEmpty ? nil : notes
        target.photoData = photoImage?.jpegDataCompressed

        dismiss()
    }
}
