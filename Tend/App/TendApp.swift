import SwiftUI
import SwiftData

@main
struct TendApp: App {
    let container: ModelContainer

    init() {
        do {
            let schema = Schema([
                Plant.self,
                PlantPhoto.self,
                CareTask.self,
                CareEvent.self,
            ])
            // CloudKit: to enable iCloud sync, replace with:
            //   ModelConfiguration(schema: schema, cloudKitDatabase: .automatic)
            // and enable the CloudKit capability in the Xcode target (Signing & Capabilities).
            // Also add your iCloud container ID in the Apple Developer portal.
            // Note: PlantPhoto.imageData is large binary — consider moving photos to CloudKit Assets
            // (CKAsset) before enabling sync for a smooth user experience.
            let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
            container = try ModelContainer(for: schema, configurations: [config])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                // Light mode only. To support dark mode, remove the line below
                // and audit Color.tend* values for dark-mode variants in Extensions.swift.
                .preferredColorScheme(.light)
        }
        .modelContainer(container)
    }
}
