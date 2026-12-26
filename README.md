# Bookshelf

Bookshelf is a personal library for physical books. The English web app uses React, TypeScript, Vite and IndexedDB. It starts empty, works offline and can sync directly with each reader’s Google Drive. No Bookshelf server account or NoX backend is required.

## Run locally

Use Node.js 22.18 or newer and npm. Run these commands in the repository root.

```sh
npm ci
npm run dev
```

Open [Bookshelf](http://127.0.0.1:5173/). Every new workspace starts empty. Select **New bookcase** to create your first bookcase or use **Settings → Import backup** to restore your own collection. Existing libraries stay intact across deployments.

- Use the plus next to **Bookcases** to create a bookcase and choose its icon. The extra menu beside its name lets you change its name or icon, add shelves or delete it.
- Switch between **Covers** and **Spines** in **Shelves**, or use **Grid** and **List**. Grid and List scroll continuously and only mount artwork near the viewport. On a phone, swipe individual shelves sideways.
- On a phone, swipe right from the left edge to open the menu and swipe left to dismiss it. In **Add book** and **Settings**, drag the top handle up to expand the panel or down to close it. Tap the handle to switch between sizes.
- Press `/` to search by title, author or ISBN. Select **Show on shelf** to locate the book.
- Drag a book to another position, or select **Move** for precise placement across bookcases.
- In **Add book**, scan a barcode, type an ISBN or enter details manually. **Scan barcode** uses the camera after permission. Hold the full barcode horizontally inside the frame. The [ZXing reader](https://github.com/zxing-js/library) processes frames on your device. When online, Bookshelf looks up the ISBN and cover through Open Library. When offline, it keeps the ISBN for manual entry. Check the details and shelf before saving.
- On a phone, [camera access](https://developer.mozilla.org/en-US/docs/Web/API/MediaDevices/getUserMedia) requires HTTPS. If permission is blocked, allow camera access in the browser settings or type the ISBN instead.
- Use **Choose cover** for a local file or **Import from URL** for a direct image link. The image must be a JPEG, PNG, GIF, WebP or AVIF up to 10 MB. Remote servers must allow browser access via CORS. Saving the book stores a local copy for offline use.
- **Settings → Manage covers** lists imported files, sizes and associated books. Delete individual covers or clear unused files in bulk. Deleting a file also removes its references from any books sharing it. Removing a book’s cover also syncs that change when connected. Unused image files are cleaned up locally. Books without images use generated covers.
- **Reading** shows books marked as in progress. Changing status keeps the physical book in place.

## Install on your phone

Use the production build at the root of an HTTPS site. Open it online once so Bookshelf can cache the app. In the menu, open **Settings → Install Bookshelf**. A browser that offers installation shows an **Install app** button here.

- On iPhone or iPad, open the site in Safari and select **Share → Add to Home Screen**.
- On Android, open the browser menu and select **Install app** or **Add to Home screen**.

Launch from the Bookshelf icon for a standalone window. If the installed app starts with separate storage, connect the same Google account or import a local backup. Keep an export before removing the installation or clearing browser data.

## Local storage and backups

Each browser profile and origin (protocol, hostname and port) has its own IndexedDB database. Each device has a guest library and a separate library for each Google account. Updates to the app keep the local data at the same origin. If another tab writes to the same library, reload before editing.

Under **Settings**, **Export backup** saves a JSON file with the catalogue, notes, local images, settings and deletion records. Treat the file as private. **Import backup** asks for confirmation before replacing the active collection. In a connected library, that change also syncs. Export first, especially before changing hosts or devices.

## Optional Google Drive sync

1. Open **Settings → Connect Google Drive**. Choose your account. Bookshelf checks that account’s library when automatic sync is on.
2. To include books you added before signing in, select **Merge guest library** and confirm. The original guest collection stays on this device.
3. On another device, open the same deployment and connect the same account. Bookcases, shelves, books, reading status, notes and covers sync. Your theme and view stay local.
4. Use **Sync now** to check immediately. The panel shows pending edits, last sync, connection problems and the **Sync automatically** switch. After Google access expires, choose **Reconnect to Google Drive**. Changes made offline remain on the device until sync succeeds.

The latest edit wins for each book, shelf or bookcase, including moves and deletions. Separate books can change independently. Sync runs while the app is open. If you need to close it immediately after an edit, wait for **Synced** or use **Sync now**. For recovery, **Restore previous Drive backup** offers the preceding version of the catalogue after the first update. Disconnecting returns to guest mode and keeps the local account library.

Bookshelf uses the private [Google Drive application data folder](https://developers.google.com/workspace/drive/api/guides/appdata). The previous experimental manual `drive.file` backups are separate. To migrate a test library, export its JSON while it is accessible, connect the new account and import the file into an empty library.

## Host Bookshelf

After the first image has been published, copy `compose.yaml` and `.env.example` to the host. For a fresh deployment run the following, filling in the optional public OAuth client ID before starting the container.

```sh
cp .env.example .env
docker compose pull
docker compose up -d
```

The default URL is [http://localhost:8080](http://localhost:8080). Put an HTTPS reverse proxy in front for mobile access. Set `GOOGLE_DRIVE_CLIENT_ID` in the host’s `.env` for Docker, or `VITE_GOOGLE_DRIVE_CLIENT_ID` in `.env.local` for Vite. Leaving it blank enables guest-only use. Never put a client secret in these variables.

See [Development and deployment](DEVELOPMENT.md) for Google Cloud setup, local Docker builds before the first release, checks, Git hooks and publishing to GHCR. See [Product and sync specification](project_specs.md) for the data model and conflict rules.
