import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @Query private var plants: [Plant]

    @State private var showLoadSampleAlert = false
    @State private var showClearAllAlert = false
    @State private var notificationGranted: Bool? = nil

    // Export
    @State private var exportURL: URL?
    @State private var showShareSheet = false
    @State private var exportError: String?

    // Import
    @State private var showImporter = false
    @State private var importResult: String?
    @State private var importError: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Notifications") {
                    HStack {
                        Label("Push notifications", systemImage: "bell.badge.fill")
                        Spacer()
                        if let granted = notificationGranted {
                            Text(granted ? "Enabled" : "Disabled")
                                .foregroundStyle(granted ? Color.tendGreen : .secondary)
                        }
                    }

                    Button("Enable care reminders") {
                        requestNotifications()
                    }
                    .foregroundStyle(Color.tendGreen)

                    Text("Tend uses local notifications to remind you when a care task is due. Your data never leaves your device.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }

                Section("Backup") {
                    Button {
                        exportBackup()
                    } label: {
                        Label("Export backup", systemImage: "square.and.arrow.up")
                    }
                    .foregroundStyle(Color.tendGreen)
                    .disabled(plants.isEmpty)

                    Button {
                        showImporter = true
                    } label: {
                        Label("Import backup", systemImage: "square.and.arrow.down")
                    }
                    .foregroundStyle(Color.tendGreen)

                    if let result = importResult {
                        Text(result)
                            .font(.system(size: 13))
                            .foregroundStyle(Color.tendGreen)
                    }
                    if let error = exportError ?? importError {
                        Text(error)
                            .font(.system(size: 13))
                            .foregroundStyle(.red)
                    }

                    Text("Export saves all your plants, care tasks, and history as a JSON file. Re-importing skips any plant already in the app — no duplicates.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }

                Section("Sample Data") {
                    Button("Load sample plants") {
                        showLoadSampleAlert = true
                    }
                    .foregroundStyle(Color.tendGreen)
                    .disabled(!plants.isEmpty)

                    Button("Clear all plants", role: .destructive) {
                        showClearAllAlert = true
                    }
                    .disabled(plants.isEmpty)

                    Text("Sample data seeds 6 realistic plants with varied care tasks. Use it to explore the app before adding your own plants.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }

                Section("Organisation") {
                    NavigationLink {
                        GroupsView()
                    } label: {
                        Label("Manage groups", systemImage: "folder.fill")
                    }
                    .foregroundStyle(Color.tendGreen)

                    NavigationLink {
                        RoutinesView()
                    } label: {
                        Label("Routines", systemImage: "clock.arrow.2.circlepath")
                    }
                    .foregroundStyle(Color.tendGreen)

                    Text("Groups tag plants with custom labels. Routines are saved bulk-reschedule actions you can run with one tap.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }

                Section("About") {
                    LabeledContent("Version", value: appVersion)
                    LabeledContent("Plants tracked", value: "\(plants.count)")

                    Link("Get an Anthropic API key", destination: URL(string: "https://console.anthropic.com")!)
                        .foregroundStyle(Color.tendGreen)

                    Text("The optional AI care lookup uses Claude via the Anthropic API. Add your key to Secrets.plist. The app works fully without it.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.tendBackground)
            .navigationTitle("Settings")
            .onAppear { checkNotificationStatus() }
            .sheet(isPresented: $showShareSheet) {
                if let url = exportURL {
                    ActivityView(activityItems: [url])
                }
            }
            .fileImporter(
                isPresented: $showImporter,
                allowedContentTypes: [.json],
                allowsMultipleSelection: false
            ) { result in
                handleImport(result: result)
            }
            .alert("Load sample plants?", isPresented: $showLoadSampleAlert) {
                Button("Load") {
                    SampleDataService.insertSampleData(into: context)
                    WidgetReloadService.reloadAll()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This adds 6 sample plants with realistic care history. Clear them any time from this screen.")
            }
            .alert("Delete all plants?", isPresented: $showClearAllAlert) {
                Button("Delete All", role: .destructive) {
                    for plant in plants { NotificationService.shared.cancelAll(for: plant) }
                    SampleDataService.deleteAllPlants(from: context)
                    WidgetReloadService.reloadAll()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This permanently deletes all \(plants.count) plants and their care history.")
            }
        }
    }

    // MARK: - Actions

    private func exportBackup() {
        exportError = nil
        do {
            exportURL = try ExportImportService.exportURL(from: context)
            showShareSheet = true
        } catch {
            exportError = "Export failed: \(error.localizedDescription)"
        }
    }

    private func handleImport(result: Result<[URL], Error>) {
        importResult = nil
        importError = nil
        switch result {
        case .failure(let error):
            importError = "Could not open file: \(error.localizedDescription)"
        case .success(let urls):
            guard let url = urls.first else { return }
            do {
                let (imported, skipped) = try ExportImportService.importBackup(from: url, into: context)
                if imported == 0 && skipped > 0 {
                    importResult = "All \(skipped) plant\(skipped == 1 ? "" : "s") already exist — nothing imported."
                } else if skipped == 0 {
                    importResult = "\(imported) plant\(imported == 1 ? "" : "s") imported."
                } else {
                    importResult = "\(imported) imported, \(skipped) already existed."
                }
            } catch {
                importError = "Import failed: \(error.localizedDescription)"
            }
        }
    }

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }

    private func checkNotificationStatus() {
        Task {
            let settings = await UNUserNotificationCenter.current().notificationSettings()
            notificationGranted = settings.authorizationStatus == .authorized
        }
    }

    private func requestNotifications() {
        Task {
            let granted = await NotificationService.shared.requestPermissionIfNeeded()
            notificationGranted = granted
        }
    }
}
