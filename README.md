# 📚 Bookshelf

Flutter app to manage a personal physical library across Web and mobile, with a local-first architecture and sync-ready data model.

---

## Current Status

The project already includes:

- Bookcase CRUD
- Shelf add/remove/reorder
- Book add/edit/remove/reorder
- Drag & drop within shelves and between shelves
- Global search by title/author
- Cover/spine display modes
- Independent `List / Cover / Spine` modes inside the bookcase details screen
- Local persistence on Web and native targets
- Sync metadata and a fake remote sync simulator for architecture validation

The project does **not** yet include:

- Real authentication
- Real Google Drive / iCloud sync
- Real cover image import/storage

---

## Platforms

- **Web:** supported and currently the main fast-development target
- **Android:** supported for testing
- **iOS:** planned, not actively validated in this environment
- **Desktop:** not a target product, even if Flutter scaffolding exists

---

## Tech Stack

- **Framework:** Flutter
- **Language:** Dart
- **Web local storage:** IndexedDB via `idb_shim`
- **Native local storage:** local JSON file via `path_provider`
- **Architecture:** local-first with sync-ready document envelope

---

## Architecture

### Local-first

The app always works from **local data**.

Cloud is treated as a **sync target**, not as the runtime source of truth.

That means:

- the UI reads local data
- edits are written locally first
- sync compares local and remote versions
- conflicts are detected before overwriting

### Persisted Document

The app no longer stores only raw library data.

It stores a full document envelope:

```json
{
  "schemaVersion": 1,
  "libraryData": {
    "bookcases": []
  },
  "syncMetadata": {
    "deviceId": "device-123",
    "lastLocalChangeAt": "2026-03-11T12:00:00.000Z",
    "lastSuccessfulSyncAt": null,
    "lastKnownRemoteRevision": null,
    "syncStatus": "pending",
    "pendingChanges": 3,
    "autoSyncEnabled": false
  }
}
```

### Entity Metadata

`Bookcase`, `LibraryShelf` and `Book` include:

- `updatedAt`
- `lastModifiedBy`
- `deletedAt`

This enables:

- merge by entity
- soft delete
- conflict detection
- future sync with remote providers

---

## Storage by Platform

### Web

- Data is stored in **IndexedDB**
- This replaces the earlier lightweight browser storage approach
- It is more appropriate for a sync-ready Web app

### Native

- Data is stored in a local `books.json` inside the app documents area
- A `covers/` folder is still part of the planned native storage strategy
- Real cover storage is not implemented yet

---

## Sync Direction

The intended product direction is:

- user can work offline
- local data remains the runtime source of truth
- cloud stores a synchronized copy
- on startup or sync trigger, local and remote are compared
- if they differ, the app determines what changed and resolves conflicts

Current implementation status:

- sync metadata exists
- fake remote provider exists
- sync simulator exists
- conflict detection exists at `Bookcase`, `Shelf` and `Book` level
- conflict resolution currently supports:
  - keep local
  - keep remote

Real Google / Apple sync is not implemented yet.

---

## Current Project Structure

```text
lib/
  app/
    app.dart
  core/
    models/
    services/
  features/
    home/presentation/
    bookcase/presentation/
  main.dart
```

Important files:

- `lib/core/models/library_document.dart`
- `lib/core/models/sync_metadata.dart`
- `lib/core/services/library_repository.dart`
- `lib/core/services/web_library_repository.dart`
- `lib/core/services/file_library_repository.dart`
- `lib/core/services/sync_engine.dart`

---

## Running the App

### Install dependencies

```bash
flutter pub get
```

### Run on Chrome

```bash
flutter run -d chrome
```

### Run tests

```bash
flutter test
```

### Run on Android emulator

```bash
flutter run
```

If more than one device is available:

```bash
flutter devices
flutter run -d <device-id>
```

---

## Current UX Features

### Home

- View all bookcases
- Create, rename and soft-delete bookcases
- Search books globally
- Switch visual mode between cover/spine
- View sync state and simulate remote sync scenarios

### Bookcase Details

- Add/remove shelves
- Add/edit/remove books
- Reorder shelves
- Reorder books
- Drag books within shelves and between shelves
- Switch independently between `List`, `Cover` and `Spine`

---

## Next Priorities

Recommended next work items:

1. Add real cover image storage for Web + mobile
2. Add real auth + cloud providers
3. Add real cloud sync
4. Add optional auto-sync
5. Polish accessibility, feedback and settings

---

## Notes

- The project is being validated primarily on **Web**
- Some simulated sync behaviours are intentionally artificial for testing architecture
- Real cloud sync behaviour will replace the fake remote layer later
