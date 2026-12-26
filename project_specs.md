# Bookshelf product and sync specification

## Product

Bookshelf mirrors a personal collection of physical books. Each book has a place in a bookcase, on a shelf, at an ordered position. The English React client starts empty, works offline and can be installed from the browser. Account creation is optional. Public users need no private backend, server account or personal infrastructure.

The main view displays covers or spines on shelves. Grid and list views scroll continuously. Search, reading status, notes, manual entry and moving books work offline. ISBN lookup through Open Library, importing a cover URL, Google authorization and Drive transfers need a network connection. The app copies imported images into local storage.

## Local data

The UI reads from a local workspace. Writes commit to IndexedDB before scheduling sync. A revision check prevents a stale tab from replacing another tab’s work. If a revision conflicts, reload and repeat the edit. The service worker caches production assets and the latest runtime configuration. It does not cache requests to external services.

The `bookshelf_app` database (version 4) has `documents`, `cover_assets` and `settings` stores. It separates the `guest` workspace from each `google:id:<sub>` workspace. The active account is remembered locally. A local library contains the following data.

- `doc.libraryData` contains bookcases, shelves and books. Bookcases have a name and a selectable icon. Books have a title, author, optional ISBN, notes, cover reference and reading status.
- Each entity carries a stable ID, an edit timestamp, an optional deletion timestamp and optional last editor device ID. Rank determines order. Dense display positions are derived for active children.
- `doc.syncMetadata` includes this workspace’s device identifier, optional account label, pending change count and timestamps. The recipient retains its own device identity.
- `settings` stores theme, view, cover or spine mode, selected bookcase, navigation state and automatic sync preference. These settings stay local.
- `images` holds locally available cover data by ID. IndexedDB stores the files separately from the catalogue. The cover manager can remove unused files or explicitly clear references from books.

Guest data remains separate after connecting. An explicit **Merge guest library** operation combines entries by ID and retains the guest copy. A matching ISBN alone does not identify a duplicate, since readers may own several copies.

## Google Drive data

The browser connects directly to the user’s [Drive application data folder](https://developers.google.com/workspace/drive/api/guides/appdata). `src/drive.ts` adapts Google Identity Services and Drive API v3 to a small file interface. The cloud catalogue excludes the local session, account email, local settings, pending counter and credentials.

| File                    | Contents                                                                                                         |
| ----------------------- | ---------------------------------------------------------------------------------------------------------------- |
| `library.json`          | Schema version 1, library data including deletions, and the active cover manifest                                |
| `library.previous.json` | The preceding valid catalogue before a changed catalogue is published                                            |
| `cover-<sha256>`        | One image for each distinct content hash. The manifest maps cover IDs to file ID, hash, MIME type and byte count |

A first connection to an empty account with no local records does not create remote files. New images upload before the catalogue that references them. The transport uses [resumable upload sessions](https://developers.google.com/workspace/drive/api/guides/manage-uploads) for files larger than 5 MiB. On download, the catalogue appears first, followed by verified images in batches, prioritizing the selected bookcase. Files already available locally are reused. The app retains older cloud images so restoring the previous catalogue can still find them. Local cleanup does not reclaim Drive space.

## Scheduling and failures

`src/sync/engine.ts` owns timing, retries and single-flight execution. It accepts a sync operation and status callbacks. `src/sync/librarySync.ts` handles catalogue and cover transfers. `src/sync/merge.ts` holds the Bookshelf conflict rules. `src/useLibrary.ts` connects the pieces to React, IndexedDB and browser lifecycle events.

- Automatic sync checks on initial connection, opening with valid access, returning online and returning to the foreground if the last successful check was at least five minutes ago.
- Content edits schedule a sync five seconds after the last edit, with a 30-second limit from the first edit in a batch. Preference changes do not upload the library. There is no idle polling. A closed app resumes on the next authorized opening.
- **Sync now** works even with automatic sync off. The UI shows pending edits, last successful catalogue sync, offline state and reconnection or error messages.
- Temporary network failures, rate limits and detected revision changes trigger retries starting at 15 seconds and increasing to five minutes. Expired authorization requires a fresh user gesture. The tab may reuse an unexpired access token through session storage. No refresh token is stored.
- Switching workspaces cancels the previous scheduler and transfers. Edits during a transfer invalidate stale results. A failed transfer leaves local data available.

## Merge and recovery

The latest change wins independently for each book, shelf and bookcase. The comparison uses the entity’s edit time, independent of upload order. A tie favours a deletion, then uses a stable ordering of editor, parent and content. The entire winning record is retained, including its parent and rank. Moving an item preserves the edit times of neighbours. Deleting a bookcase or shelf marks its descendants as deleted as well. Deletion records are retained so older devices can reconcile.

This model assumes reasonably accurate device clocks. When the Drive response exposes server time, a discrepancy over five minutes stops sync. Before and after publishing, Bookshelf checks the remote file version. These checks reduce the chance of overwriting concurrent work, but two overlapping writes can still race. The design targets occasional personal use and does not provide collaborative editing or field-by-field conflict resolution.

The client stops on ambiguous catalogue files or unsupported data. A local JSON export includes images already downloaded, settings and deletion records. An explicit restore in a connected account marks replaced records as deleted and stamps restored items as new changes. Independent cloud records that the device has never seen can still merge later. Back up first and finish sync before replacing a library. See [Development and deployment](DEVELOPMENT.md) for credentials, hosting and the test procedure.
