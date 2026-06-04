# Tend — Architecture Reference

## How to change the schema

The models are versioned so SwiftData can migrate an existing store rather than crashing or silently creating an empty one.

### Current versions

| Version | File | Status |
|---------|------|--------|
| `TendSchemaV1` (1.0.0) | `Tend/Models/TendSchemaV1.swift` | current |

`Tend/Models/TendMigrationPlan.swift` lists all versions in `schemas` and all migration stages in `stages`.

The four `@Model` files (`Plant.swift`, `PlantPhoto.swift`, `CareTask.swift`, `CareEvent.swift`) now contain only a `typealias` pointing into the current version. The rest of the app uses these aliases and doesn't need to know about versioning.

### Recipe for adding a new property (or any schema change)

1. **Copy** `TendSchemaV1.swift` to `TendSchemaV2.swift`. Rename the enum to `TendSchemaV2` and bump `versionIdentifier` to `Schema.Version(2, 0, 0)`.
2. **Make your change** in `TendSchemaV2` only. Leave `TendSchemaV1` completely untouched — it's the migration source of truth.
3. **Update the typealiases** in the four model files to point at `TendSchemaV2.*`.
4. **Add the migration stage** in `TendMigrationPlan`:
   - For an additive change (new optional property, new model): use `.lightweight`
   - For a rename or data transform: use `.custom` with a `willMigrate` / `didMigrate` closure
   ```swift
   static var schemas: [any VersionedSchema.Type] { [TendSchemaV1.self, TendSchemaV2.self] }
   static var stages: [MigrationStage] {
       [.lightweight(fromVersion: TendSchemaV1.self, toVersion: TendSchemaV2.self)]
   }
   ```
5. **Build and run.** SwiftData opens the existing store, sees it's on V1, applies the lightweight stage, and continues. Your data survives.

### What a crash on launch means

If the app hits the `fatalError` in `makeSharedModelContainer`, the error message will tell you the store path and the underlying SwiftData error. 99% of the time this means a schema change was made without following the recipe above. Fix: add the missing `VersionedSchema` + `MigrationStage` and rebuild.

### CloudKit compatibility rules (maintain in every version)

- All properties must be optional **or** have a default value.
- No `@Attribute(.unique)` constraints.
- All relationships must have explicit `inverse:` key paths.
- Binary data (`imageData`) works but is slow over CloudKit — consider `CKAsset` if photos become large.

## Tech stack

- **SwiftUI** — all views
- **SwiftData** — persistence layer (SQLite-backed)
- **UserNotifications** — local push reminders, no server required
- **PhotosUI** — photo library picker
- **Anthropic API** — optional AI care enrichment (`/v1/messages`)

## Project layout

```
Tend/
├── App/             TendApp.swift (ModelContainer, app entry), ContentView.swift (TabView)
├── Models/          SwiftData @Model classes
├── Services/        Stateless business logic
├── Views/           One folder per screen
├── Components/      Reusable view pieces
├── Extensions/      Color tokens, Date helpers, UIImage resize
└── Resources/       Assets, JSON database, Info.plist, Secrets.plist (gitignored)
```

## Data model

Four SwiftData models. All properties are optional or have defaults for CloudKit compatibility.

| Model | Key fields |
|-------|-----------|
| `Plant` | name, speciesName, botanicalName?, location, isIndoor, acquisitionDate?, photos, careTasks, careHistory |
| `PlantPhoto` | imageData (Data), sortOrder, plant? (inverse) |
| `CareTask` | taskTypeRaw (String), intervalDays, lastCompleted?, nextDue?, plant? (inverse) |
| `CareEvent` | taskTypeRaw (String), completedAt, note?, plant? (inverse) |

`CareTask.taskTypeRaw` and `CareEvent.taskTypeRaw` store the `CareTaskType` enum raw value as a String — CloudKit does not persist Swift enum types directly.

## Care database

`Tend/Resources/plant_care_database.json` — 30 curated plants, indoor + outdoor. Parsed once at startup by `CareDatabaseService.shared`. Matched case-insensitively on `commonName`. Returns `PlantCareDefaults` with per-task `default` intervals in days; `null` means the task is not on a schedule for that species (skip it when seeding tasks).

`CareDatabaseService.makeTasks(for:)` creates `CareTask` objects directly from the database. `CareDatabaseService.defaults(for:)` returns the raw `PlantCareDefaults` struct for read-only access (used in `AddEditPlantView`).

## AI enrichment

`AnthropicService.shared.fetchCareRecommendations(for:)` — async, throws `AnthropicError`.

- Model: `claude-haiku-4-5-20251001`
- Endpoint: `https://api.anthropic.com/v1/messages`
- Prompt: asks for JSON with `intervals` (per task type, days or null) + `careNotes` + `lightConditions`
- The response is parsed with `JSONSerialization` and validated before applying
- Falls back gracefully: `AnthropicError.missingAPIKey` if no `Secrets.plist`, `networkError` if offline

## Secrets handling

- `Tend/Resources/Secrets.plist` — gitignored, contains `ANTHROPIC_API_KEY`
- `Tend/Resources/Secrets.example.plist` — committed, placeholder value
- Read at runtime: `Bundle.main.url(forResource: "Secrets", withExtension: "plist")` → `NSDictionary`
- The key never touches `Info.plist` or any tracked file

## Notifications

`NotificationService.shared` (singleton, `@MainActor`). Schedules a `UNCalendarNotificationTrigger` at 09:00 on `task.nextDue`. Notification ID format: `tend.<plantUUID>.<taskType>` — allows targeted cancel/reschedule per task.

Permission is requested on demand from Settings rather than cold on first launch.

## Scheduling logic

When a task is marked done (`CareTask.markDone()`):
1. `lastCompleted` = now
2. `nextDue` = now + `intervalDays` (reset from actual completion, not theoretical due date)
3. A new `CareEvent` is inserted
4. Notification rescheduled

## Sample data

`SampleDataService.insertSampleData(into:)` — inserts 6 plants (mix of indoor/outdoor) with backdated care history so the dashboard has overdue/due items immediately. `deleteAllPlants(from:)` removes everything.

## Widget

The `TendWidget` extension target shows due-today care tasks on the Home Screen and Lock Screen.

### App Group

Both the main app and widget read from the same SwiftData store via App Group `group.com.martha.Tend`.

The shared SQLite file lives at:
```
FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.com.martha.Tend")!
    .appendingPathComponent("Tend.sqlite")
```

Configured in `Tend/Shared/SharedStore.swift` — `makeSharedModelContainer()` is called from `TendApp.init()` and from the widget's `TendTodayProvider`.

> **Prerequisite:** You must enable the App Groups capability in Xcode (Signing & Capabilities → + → App Groups → add `group.com.martha.Tend`) for **both** targets, and register the group in the Apple Developer portal under your team. Until that is done, `containerURL(forSecurityApplicationGroupIdentifier:)` returns nil and both targets fall back to the default store location (data is not shared).

### Shared sources

`Tend/Models/`, `Tend/Extensions/`, and `Tend/Shared/` are compiled into both targets via XcodeGen `sources` paths. No Swift Package needed — the widget links directly against the same model source files.

### URL scheme

`tend://` is registered in `Tend/Resources/Info.plist` (via `project.yml`). The widget sets `.widgetURL(URL(string: "tend://dashboard"))` on its content view. `ContentView` handles `onOpenURL` and switches to `selectedTab = 0`.

### Thumbnail caching

The widget caches pre-scaled JPEG thumbnails in the App Group container:
```
<AppGroup>/WidgetThumbnails/<photoID>_small.jpg   // 200 px — list rows
<AppGroup>/WidgetThumbnails/<photoID>_hero.jpg    // 400 px — systemSmall background
```
`ThumbnailCache.shared.thumbnail(photoID:imageData:size:)` checks the cache first; on a miss it scales the full image and writes to the cache. Cache entries are keyed by `PlantPhoto.id` — new photo = new UUID = new entry. Old entries are harmless and can be purged if desired.

### Widget reload

`WidgetReloadService.reloadAll()` calls `WidgetCenter.shared.reloadAllTimelines()`. Called from:
- `TendApp` whenever the app enters `.active` scene phase
- `DashboardView.markDone(task:)`
- `AddEditPlantView.save()`
- `SettingsView` "Load sample plants" and "Delete all plants" actions

### Timeline refresh

The provider builds one entry (current data) and sets policy `.after(nextRefresh)` where `nextRefresh` is the earlier of:
- Start of tomorrow 00:00 (to roll over the "due today" set)
- The next `CareTask.nextDue` date within the following 24 h (to show newly-due tasks promptly)

### Adding filtering later (IntentConfiguration)

The `TODO` comment at the top of `TendWidget/TendTodayWidget.swift` describes the upgrade path: replace `StaticConfiguration` with `IntentConfiguration` using an `AppIntent` that exposes an `isIndoor: Bool` (or a `location: String`) parameter.

## Feature flags / future work

### Enable CloudKit sync

In `TendApp.swift`, change:
```swift
let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
```
to:
```swift
let config = ModelConfiguration(schema: schema, cloudKitDatabase: .automatic)
```
Then enable the **CloudKit** capability in Xcode (Signing & Capabilities) and create an iCloud container in the Apple Developer portal. Note: `PlantPhoto.imageData` stores photos as raw `Data` — this works but is inefficient for CloudKit sync. Consider migrating photos to `CKAsset` before enabling sync.

### Enable dark mode

In `TendApp.swift`, remove the `.preferredColorScheme(.light)` modifier. Then add dark-mode variants for `Color.tend*` tokens in `Extensions/Extensions.swift`.
