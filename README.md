# Bookshelf

Bookshelf is a personal library for physical books. The English web app uses React, TypeScript, Vite and IndexedDB. It works as a guest and can back up to Google Drive.

## Run locally

Use Node.js 22.18 or newer and npm. Run these commands in the repository root.

```sh
npm ci
npm run dev
```

Open [Bookshelf](http://127.0.0.1:5173/). Every new workspace starts empty. Select **New bookcase** to create your first bookcase or use **Library & backup → Import backup** to restore your own collection. Existing libraries stay intact across deployments.

- Use the plus next to **Bookcases** to create a bookcase and choose its icon. The extra menu beside its name lets you change its name or icon, add shelves or delete it.
- Switch between **Covers** and **Spines** in **Shelves**, or use **Grid** and **List**. Grid and List scroll continuously and only mount artwork near the viewport. On a phone, swipe individual shelves sideways.
- Press `/` to search by title, author or ISBN. Select **Show on shelf** to locate the book.
- Drag a book to another position, or select **Move** for precise placement across bookcases.
- Use **Add book** for manual entry or an online ISBN lookup through Open Library. Use **Choose cover** for a local file or **Import from URL** for a direct image link. The image must be a JPEG, PNG, GIF, WebP or AVIF up to 10 MB. Remote servers must allow browser access via CORS. Saving the book stores a local copy for offline use.
- **Library & backup → Manage covers** lists imported files, sizes and associated books. Delete individual covers or clear unused files in bulk. Deleting a file also removes its references from any books sharing it. This only affects the local workspace. Books without images use generated covers.
- **Reading** shows books marked as in progress. Changing status keeps the physical book in place.

## Local storage

Bookshelf uses IndexedDB (`bookshelf_app`, version 4). On first open, the upgrade removes retired client records and keeps existing React workspaces. This applies separately to each browser profile and origin, including protocol, hostname and port. Use **Library & backup** to transfer a library between origins. Exports include local images, notes, settings and soft-deleted records. Keep backups private.

Changes are saved locally. If another tab saves a newer version, reload before editing again. Importing replaces the active workspace after confirmation. Export a backup before clearing site data or changing devices.

## Optional Google Drive

Set `VITE_GOOGLE_DRIVE_CLIENT_ID` in `.env.local` using the Google OAuth web client for Bookshelf. Enable the Drive API, register the exact web origin and restart Vite. Reuse the same OAuth project for access to previous app files. The browser requests the `drive.file` scope. Access tokens stay in memory.

Use **Library & backup** to connect. Each account has a separate local workspace. Choose **Copy guest library here** or **Restore from Drive** as appropriate. Backup and restore are manual and replace the destination. Disconnect to return to the guest workspace. The Drive adapter uses the existing JSON and cover file names and keeps the previous library document. Multi-file uploads can be interrupted. Keep a local export before switching devices.

## Checks and deployment

```sh
npm test
npm run build
npm run test:browser
npm run preview
```

The build includes strict TypeScript checks and generates the offline worker. Serve `dist/` at the site root over HTTPS or loopback. Let the first online visit finish caching the app before using it offline. Development mode runs without the worker.

Browser tests use an installed Chrome with an isolated profile, test data imported after verifying an empty first launch and simulated ISBN and image responses. They also check continuous scrolling through 500 books at mobile width. Set `BOOKSHELF_SCREENSHOTS=1` to save screenshots in the ignored `AUDIT/react/` directory. Unit tests use fake IndexedDB and simulated Drive responses.

## Project layout

- `src/library.ts` defines the document, validation, shelf order and search.
- `src/storage.ts` and `src/useLibrary.ts` manage local persistence. `src/drive.ts` handles Google Drive.
- `src/App.tsx`, `Sidebar.tsx`, `Views.tsx`, `BookEditor.tsx` `CoverManager.tsx` and `Backup.tsx` implement the user flows.
- `src/ui.tsx` centralizes icon selection, cover rendering and shared controls.
