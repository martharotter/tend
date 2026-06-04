import SwiftUI
import SwiftData
import WidgetKit

@main
struct TendApp: App {
    @Environment(\.scenePhase) private var scenePhase
    let container: ModelContainer

    init() {
        migrateDefaultStoreIfNeeded()
        container = makeSharedModelContainer(cloudKitDatabase: .automatic)
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                // Light mode only. To support dark mode, remove the line below
                // and audit Color.tend* values for dark-mode variants in Extensions.swift.
                .preferredColorScheme(.light)
        }
        .modelContainer(container)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                WidgetCenter.shared.reloadAllTimelines()
            }
        }
    }
}
