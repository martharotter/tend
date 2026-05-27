# Tend — Architecture Reference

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
