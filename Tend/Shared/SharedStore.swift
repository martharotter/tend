import Foundation
import SwiftData
import os.log

let appGroupID = "group.com.martha.Tend"

private let storeLog = Logger(subsystem: appGroupID, category: "SharedStore")

// MARK: - Stable store URL

/// The canonical SQLite URL inside the App Group container.
/// Both the main app and the widget extension open this path.
var sharedStoreURL: URL {
    guard let groupURL = FileManager.default.containerURL(
        forSecurityApplicationGroupIdentifier: appGroupID
    ) else {
        fatalError("""
        Cannot resolve App Group '\(appGroupID)'.
        Enable App Groups in Signing & Capabilities for both the Tend and \
        TendWidget targets and register the group in the Apple Developer portal.
        """)
    }
    return groupURL.appendingPathComponent("Tend.sqlite")
}

// MARK: - Container factory

func makeSharedModelContainer(
    cloudKitDatabase: ModelConfiguration.CloudKitDatabase = .none
) -> ModelContainer {
    let schema = Schema([Plant.self, PlantPhoto.self, CareTask.self, CareEvent.self])
    let url = sharedStoreURL
    let config = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: cloudKitDatabase)

    do {
        return try ModelContainer(for: schema, migrationPlan: TendMigrationPlan.self, configurations: [config])
    } catch {
        fatalError("""
        SwiftData failed to open the store at:
          \(url.path)
        This usually means a schema change wasn't migrated.
        Add a new VersionedSchema and MigrationStage — see "How to change \
        the schema" in CLAUDE.md.
        Underlying error: \(error)
        """)
    }
}

// MARK: - One-time migration from the pre-App-Group default location

/// Copies the old default SwiftData store into the App Group container on the
/// first launch after this change. Call this once from TendApp.init() before
/// opening the container. The widget never calls this.
func migrateDefaultStoreIfNeeded() {
    guard let appSupportURL = FileManager.default
        .urls(for: .applicationSupportDirectory, in: .userDomainMask).first
    else { return }

    let oldURL = appSupportURL.appendingPathComponent("default.store")
    let newURL = sharedStoreURL

    // Skip if source doesn't exist or destination is already in place.
    guard FileManager.default.fileExists(atPath: oldURL.path),
          !FileManager.default.fileExists(atPath: newURL.path)
    else { return }

    storeLog.info("One-time store migration: copying \(oldURL.path) → \(newURL.path)")

    for suffix in ["", "-wal", "-shm"] {
        let src = URL(fileURLWithPath: oldURL.path + suffix)
        let dst = URL(fileURLWithPath: newURL.path + suffix)
        guard FileManager.default.fileExists(atPath: src.path) else { continue }
        do {
            try FileManager.default.copyItem(at: src, to: dst)
            storeLog.info("  copied \(src.lastPathComponent)")
        } catch {
            // Non-fatal: WAL/SHM files may not exist on a clean checkpoint.
            storeLog.error("  failed to copy \(src.lastPathComponent): \(error)")
        }
    }

    // TODO: After confirming the migration works across at least one launch,
    // the old store files at \(oldURL.path) can be removed manually or via a
    // cleanup pass. Not deleting automatically in v1.
}
