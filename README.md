# 📚 Bookshelf

Flutter app to manage a personal physical library on the Web with a local-first architecture and direct cloud-drive backup/sync.

---

## Current Product Direction

The active product target is now:

- **Web first**
- **Guest mode by default**
- **Local/offline-first usage**
- **Optional Google Drive connection for backup/sync**
- **Apple/iCloud later, after the Google flow is stable**

The app is intentionally being kept simple:

- no backend service
- no Firebase / Supabase / custom server
- no cloud database as the runtime source of truth
- Google Drive is used only as the user's own backup/sync target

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

- Real Google Drive sync
- Real Apple/iCloud sync
- Google account connection flow on Web
- Dedicated app settings persistence/sync
- Production-ready cover backup/sync to cloud

---

## Platforms

- **Web:** supported and the active target product
- **Android:** can still be used for testing, but is not the current focus
- **iOS:** deferred for now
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

Cloud is treated as a **backup/sync target**, not as the runtime source of truth.

That means:

- the UI reads local data
- edits are written locally first
- cloud sync is explicit and secondary
- the app remains usable offline

### Guest mode first

The default user experience is:

- open the app as a guest
- start adding bookcases, shelves and books locally
- optionally connect a Google account later

When a user disconnects Google, the app returns to guest mode and shows only guest data.

### Direct Drive sync

The current product direction is to sync directly to the user's own cloud drive:

- **Google Drive** on Web first
- **iCloud / Apple** later

This is **not** a backend-driven architecture.

The goal is a simple app that uploads/downloads its own backup files and restores local state from them when the user chooses to sync.

---

## Local Data Model

### Library document

The app stores a full document envelope:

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

### Planned settings document

The Web-first sync plan also includes a dedicated settings file, separate from the main library document.

This keeps:

- library content in `bookshelf-backup.json`
- app preferences in `settings.json`

---

## Planned Cloud Backup Layout

For Google Drive sync, the intended remote layout is:

- `bookshelf-backup.json` → main library backup
- `settings.json` → app settings backup
- `bookshelf-backup-prev.json` → deferred safety copy of the previous backup
- `covers/` → deferred cover-image backup area

Initial implementation should focus first on:

1. `bookshelf-backup.json`
2. `settings.json`

Then later add:

3. `bookshelf-backup-prev.json`
4. `covers/`

---

## User Flows

### Guest user

- works fully offline
- edits local data only
- does not need an account

### Connect Google

After a successful Google connection:

- if no remote backup exists and local guest data exists, the app asks whether to upload the current local data
- if a remote backup exists, the app offers to load the cloud data into the connected user workspace
- guest data remains preserved locally and separate from connected-user data

### Disconnect Google

- returns the app to guest mode
- connected-user data is not shown while disconnected
- guest data becomes visible again if it exists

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

1. Add dedicated app settings persistence
2. Split guest local storage from connected-user local storage on Web
3. Add Google account connection on Web
4. Replace the fake remote layer with direct Google Drive backup/sync
5. Add `bookshelf-backup-prev.json` safety handling
6. Add cloud backup for cover images

---

## Notes

- The project is being validated primarily on **Web**
- Some simulated sync behaviours are intentionally artificial for testing architecture
- The fake remote layer is temporary and will be replaced by direct drive sync, not by a backend service
