# Bookshelf – Current Product and Architecture Spec

## Product Goal

Bookshelf is a Flutter app for managing the physical location of books in a personal library.

The app mirrors real storage:

```text
Bookcases
  → Shelves
    → Books
```

The product target is:

- **Web**
- **Mobile**

The app must remain **offline-first** while supporting future sync across devices.

---

## Core Product Principles

### 1. Local-first runtime

The app always runs from **local data**.

This is a hard rule:

- UI reads local state
- writes happen locally first
- remote storage is only for synchronization

Cloud is not the live database used by the app at runtime.

### 2. Offline-first usage

Users must be able to:

- open the app offline
- browse the library offline
- create/edit/delete offline
- sync later when connectivity and login are available

### 3. Sync as replication, not primary storage

Cloud exists to:

- back up user data
- replicate it across Web and mobile
- recover state on another device

It does **not** replace local persistence.

### 4. Guest mode

Guest mode should allow:

- full local usage
- no cloud sync
- no account requirement

Logged-in users get sync capability, but the app remains local-first.

---

## Current Implementation State

Implemented:

- bookcase CRUD
- shelf add/remove/reorder
- book add/edit/remove/reorder
- drag & drop inside shelves
- drag & drop between shelves
- move book between shelves
- global search
- cover/spine visual modes
- independent `List / Cover / Spine` modes inside the bookcase detail screen
- local persistence on Web and native targets
- sync metadata model
- fake remote sync provider
- basic conflict detection and resolution simulation

Not implemented yet:

- login/auth
- real cloud provider integration
- real cover image import/storage
- production-grade conflict UI

---

## Data Model

### Runtime document

The persisted unit is a `LibraryDocument`.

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
- future cross-device sync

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

---

## Local Storage Strategy

### Web

Web must use a robust local persistence layer.

Current approach:

- **IndexedDB**

Reason:

- browser storage needs to survive normal Web usage
- this is more appropriate than lightweight key-value storage for a sync-capable app

### Mobile

Mobile stores local data persistently on device.

Current approach:

- local JSON document via app documents directory

Planned:

- keep local document storage
- add real asset storage for covers

---

## Sync Model

### Current direction

When sync is triggered:

1. load local document
2. load remote document
3. compare revisions and entity timestamps
4. merge where possible
5. detect conflicts
6. ask user if conflict needs explicit resolution
7. write resolved result locally
8. replicate resolved result remotely

### Current implementation

Already present:

- `SyncEngine`
- fake remote provider
- sync report model
- conflict detection
- keep-local / keep-remote resolution

### Current limitations

Still incomplete for production:

- conflict UI is basic
- remote provider is fake
- merge logic needs further hardening
- no auth/account model yet

---

## Conflict Rules

### Current rules

- local and remote are compared by `updatedAt`
- entities can be soft-deleted via `deletedAt`
- if both sides changed the same entity since the last sync, a conflict is reported
- resolution currently supports:
  - use local
  - use remote

### Required future rules

The final system must handle:

- edit vs edit
- edit vs delete
- create on both sides
- nested entity divergence
- later: reorder conflicts

It must avoid:

- silent overwrite
- silent data loss
- corruption from cross-device parallel edits

---

## Current UI Scope

### Home screen

Current scope:

- list bookcases
- create / rename / delete bookcases
- search books
- change visual mode
- inspect sync state
- run sync simulator

### Bookcase screen

Current scope:

- list shelves
- add/remove/reorder shelves
- add/edit/remove/reorder books
- move books between shelves
- drag books within shelves and between shelves
- visualize books in `List`, `Cover` and `Spine`

---

## Cover Images

### Current state

Not implemented yet.

### Requirement

Cover storage must work on:

- Web
- Mobile

This cannot rely on the same storage mechanism for both.

Recommended direction:

- abstract cover storage behind a dedicated service
- Web: browser-compatible persisted asset storage
- Mobile: local file storage under a managed covers directory

---

## Authentication

### Current state

Not implemented yet.

### Planned behaviour

Guest:

- local-only usage
- no sync

Logged-in user:

- local-first usage remains unchanged
- sync becomes available
- startup checks local vs remote divergence
- user is informed if resolution is required

---

## Auto-sync

### Current state

Not implemented yet.

### Planned behaviour

Auto-sync is intended as an optional feature.

Target behaviour:

- app remains local-first
- sync runs in the background when possible
- user can still work offline
- sync should be periodic and/or triggered by lifecycle and change events

This is conceptually closer to background replication than to “save directly to cloud”.

---

## Recommended Next Steps

1. Implement cover storage abstraction
2. Implement real cloud provider integration
3. Add login and account binding
4. Add auto-sync settings and behaviour
5. Continue hardening conflict UX and sync test scenarios

---

## Non-goals for now

These are intentionally deferred:

- desktop product support
- production auth
- production cloud sync
- production image pipeline

The current focus is the correctness of the local-first sync architecture.
