# Bookshelf - Web-First Product and Sync Spec

## Product Goal

Bookshelf is a Flutter app for managing the physical location of books in a personal library.

The app mirrors real storage:

```text
Bookcases
  -> Shelves
    -> Books
```

The active product target is now:

- **Web first**
- **Local/offline first**
- **Guest mode by default**
- **Optional Google Drive sync and backup**
- **Apple/iCloud later**

The app should remain simple to use and simple to maintain.

---

## Core Product Principles

### 1. Local-first runtime

The app always runs from **local data**.

This is a hard rule:

- UI reads local state
- writes happen locally first
- cloud storage is only for backup and synchronization

Cloud is not the live database used by the app at runtime.

### 2. Offline-first usage

Users must be able to:

- open the app offline
- browse the library offline
- create, edit, and delete offline
- connect and sync later when they choose to

### 3. Guest mode is the default

Guest mode should allow:

- full local usage
- no account requirement
- no cloud dependency

Users should be able to build a real library before connecting a cloud account.

### 4. No backend services in the current product direction

The current Web-first direction intentionally avoids:

- Firebase
- Supabase
- custom servers
- backend-hosted databases

The intended system is a simple local app that uploads and retrieves its own backup files from the user's cloud drive.

### 5. Direct cloud-drive sync

The current cloud direction is:

- **Google Drive first** on Web
- **Apple/iCloud later**

Cloud is used to:

- back up user data
- restore user data on another device or browser
- replicate app state for the connected user

Cloud does **not** replace local persistence.

---

## Current Implementation State

Implemented:

- bookcase CRUD
- shelf add, remove, and reorder
- book add, edit, remove, and reorder
- drag and drop inside shelves
- drag and drop between shelves
- move book between shelves
- global search
- cover and spine visual modes
- independent `List / Cover / Spine` modes inside the bookcase detail screen
- local persistence on Web and native targets
- dedicated app settings persistence on Web and native targets
- sync metadata model
- fake remote sync provider
- basic conflict detection and resolution simulation

Not implemented yet:

- Google account connection on Web
- direct Google Drive backup and sync
- guest vs connected-user local namespace separation
- cloud backup for covers
- previous-backup safety copy
- Apple/iCloud integration

---

## Local Data Model

### Library document

The persisted library unit is a `LibraryDocument`.

```json
{
  "schemaVersion": 1,
  "libraryData": {
    "bookcases": []
  },
  "syncMetadata": {}
}
```

### `libraryData`

Contains the actual library content:

- `Bookcase`
- `LibraryShelf`
- `Book`

### Entity metadata

Each entity includes sync-relevant metadata:

- `updatedAt`
- `lastModifiedBy`
- `deletedAt`

This supports:

- soft delete
- merge by entity
- conflict detection
- future sync decisions when comparing local and cloud state

### `syncMetadata`

Current sync metadata includes:

- `deviceId`
- `lastLocalChangeAt`
- `lastSuccessfulSyncAt`
- `lastKnownRemoteRevision`
- `syncStatus`
- `pendingChanges`
- `autoSyncEnabled`
- `accountProvider`
- `accountId`
- `conflictDetectedAt`

### Settings document

The app already persists a second unit for app preferences, stored separately from the library document.

Examples of settings that belong there:

- visual preferences
- sync preferences
- future UI preferences

This should later map to a dedicated `settings.json` backup file in cloud storage.

---

## Local Storage Strategy

### Web

Web remains the active platform and must use robust local persistence.

Current approach:

- **IndexedDB**

Near-term evolution for Web:

- keep IndexedDB
- separate **guest local data** from **connected-user local data**

### Guest vs connected-user namespaces

The Web app should maintain at least two local modes:

- `guest`
- `google:<account-id>`

This is required so that:

- guest data remains available after logout
- connected-user data is hidden while disconnected
- reconnecting the same Google account restores that user's local workspace

### Native

Native scaffolding can remain in the repo, but it is not the current delivery focus.

---

## Cloud Backup Model

### Current direction

Cloud sync for the Web-first version should use the user's own Google Drive.

The app should connect directly to Drive and store its own backup files there.

### Intended remote file layout

Initial target files:

- `bookshelf-backup.json`
- `settings.json`

Deferred safety and asset files:

- `bookshelf-backup-prev.json`
- `covers/`

### File responsibilities

#### `bookshelf-backup.json`

Primary backup of the library document.

#### `settings.json`

Backup of app settings, independent from the main library backup.

#### `bookshelf-backup-prev.json`

Deferred feature.

This will later store the previous known-good backup so that the app has a recovery path if the newest backup is corrupted or partially written.

#### `covers/`

Deferred feature.

This will later store cover-image assets separately from the main JSON documents.

---

## User Flows

### Guest starts using the app

1. User opens the app with no Google connection.
2. User works entirely with local guest data.
3. No cloud interaction is required.

### Guest connects Google and no cloud backup exists

1. User connects a Google account.
2. App checks for `bookshelf-backup.json`.
3. If none exists and guest data exists, app asks whether to upload the current guest data.
4. If accepted, that data becomes the first cloud-backed state for the connected user.

### Guest connects Google and cloud backup exists

1. User connects a Google account.
2. App checks for `bookshelf-backup.json`.
3. If it exists, the app offers to load cloud data into the connected user workspace.
4. Guest data stays preserved locally and separate.

### User disconnects Google

1. App disconnects the Google session.
2. Connected-user data stops being shown.
3. App returns to guest mode.
4. Guest local data becomes visible again if it exists.

---

## Sync Model for Web V1

### Primary goal

The first production-ready Web sync goal is **simple backup and restore with explicit sync**, not fully automatic distributed merging.

### V1 behaviour

The first Web release should prioritize:

- upload local library data to Drive
- download cloud library data from Drive
- restore local state from cloud when user chooses
- keep guest and connected-user local data separate

### Explicit simplification for V1

V1 should avoid complex merge behaviour between guest data and cloud data.

When ambiguity exists, the UI should prefer explicit user choices such as:

- upload current local data to Drive
- load cloud data locally
- replace local with cloud
- replace cloud with local

### Existing sync engine

The current sync engine and fake remote store remain useful as internal architecture scaffolding, but they are not the final production transport.

The fake remote layer should eventually be replaced by a direct Google Drive-backed implementation.

---

## Cover Images

### Current state

Local cover handling exists, but cloud backup for covers is not part of the first Google Drive milestone.

### Planned direction

After JSON backup works reliably:

- keep cover storage abstracted behind a dedicated service
- add cloud backup for cover assets
- decide final asset layout under the remote `covers/` area

---

## Authentication / Connection Model

### Current state

No real Google connection exists yet.

### Planned behaviour

The Web-first implementation should treat this as a **cloud connection flow**, not a backend account system.

That means:

- guest mode works without sign-in
- connecting Google enables Drive backup and sync
- disconnecting Google returns to guest mode
- there is no app-owned backend account model in this phase

---

## Auto-sync

### Current state

Not implemented yet.

### Planned behaviour

Auto-sync may be added later, but it is not required for the first Google Drive milestone.

The first production goal should focus on:

- manual sync
- explicit backup and restore actions
- correctness of guest vs connected-user flows

---

## Recommended Implementation Phases

### Phase 1

- document the now-implemented local app settings model and store accurately in code and docs
- keep the remote Google Drive file layout and user flows clearly documented

### Phase 2

- split Web local storage into guest and connected-user namespaces
- make the app switch cleanly between those modes
- keep guest data preserved across connect and disconnect transitions

### Phase 3

- add Google account connection on Web
- expose connected and disconnected state in the app shell
- surface the active account identity for namespace selection

### Phase 4

- replace the fake remote layer with direct Google Drive backup and sync
- implement direct Google Drive backup and restore for `bookshelf-backup.json`
- implement direct Google Drive backup and restore for `settings.json`
- keep V1 sync explicit and manual rather than automatic

### Phase 5

- implement the connect and disconnect backup decision flows in the UI
- add `bookshelf-backup-prev.json`
- add safer backup replacement flow
- add validation and recovery handling

### Phase 6

- add cloud backup for cover assets
- refine sync UX
- expand tests for namespace switching, sync correctness, and recovery handling
- evaluate Apple/iCloud later

---

## Non-goals for the current phase

These are intentionally out of scope for now:

- Firebase
- Supabase
- custom backend services
- backend-hosted user accounts
- Apple/iCloud implementation in the current milestone
- background sync as a launch requirement
- desktop product support

The current focus is a clean, local-first Web app with direct Google Drive backup and sync.
