# 📚 Personal Library Manager

A lightweight, offline-first Flutter app to digitally manage the physical location of books in your home library. Mirrors real-world bookshelves so you always know where each book is.

---

## Tech Stack

- **Framework:** Flutter (iOS, Android, Web)
- **Language:** Dart
- **Local Storage:** JSON (`books.json`) + local image folder (`/covers`)
- **Image Compression:** `flutter_image_compress`
- **Cloud Sync:** Manual sync to Google Drive / iCloud (folder-based, incremental)
- **IDE:** VS Code + Flutter & Dart extensions

---

## Data Architecture

All library data is stored in a **single JSON file** (`books.json`) with the following structure:

```json
{
  "bookcases": [
    {
      "id": "uuid",
      "name": "Living Room",
      "shelves": [
        {
          "id": "uuid",
          "books": [
            {
              "id": "uuid",
              "title": "Book Title",
              "author": "Author Name",
              "cover": "covers/uuid.jpg",
              "notes": "Optional notes"
            }
          ]
        }
      ]
    }
  ]
}
```

Cover images are stored separately in a `/covers` folder as compressed JPGs, referenced by path in the JSON.

### File Structure

```
/MyLibrary
  books.json       ← all library data
  /covers
    uuid1.jpg
    uuid2.jpg
    ...
```

---

## Image Handling

When a user adds a book cover:
1. User selects an image (camera or gallery)
2. App compresses the image (`maxWidth: 400, quality: 80`) using `flutter_image_compress`
3. Compressed file is saved to `/covers/<uuid>.jpg`
4. JSON stores the relative path: `"cover": "covers/uuid.jpg"`

Target size per cover: **20–60KB**. 500 books ≈ ~30MB maximum.

---

## Cloud Sync

The app is **stateless by design** — all data lives in the `/MyLibrary` folder.

Sync strategy:
- Sync the entire `/MyLibrary` folder to Google Drive or iCloud
- Google Drive and iCloud handle **incremental sync** — only new or changed files are uploaded
- Restoring on a new device = downloading the folder and pointing the app to it
- No backend, no account required

---

## Core Features

### MVP
- [x] Bookcase management (create, rename, delete)
- [x] Shelf management (add, remove, reorder)
- [x] Book management (add, edit, remove)
- [x] Drag & drop to rearrange books within and between shelves
- [x] Cover mode and spine mode display
- [x] Global search (title, author) with location result
- [x] Offline-first
- [x] Manual cloud sync (Google Drive / iCloud)

### Future
- [ ] Automatic book info fetch (Google Books / OpenLibrary API)
- [ ] ISBN barcode scanner
- [ ] Reading status tracking
- [ ] Library statistics
- [ ] Visual shelf customization
- [ ] User profile & export/import

---

## Getting Started

### Requirements

- Flutter SDK (latest stable)
- Android Studio (for Android emulator/SDK only)
- Xcode (macOS only, for iOS builds)
- VS Code with **Flutter** and **Dart** extensions

### Setup

```bash
# Clone the repo
git clone <repo-url>
cd personal-library-manager

# Install dependencies
flutter pub get

# Check environment
flutter doctor

# Run on Chrome (quickest for UI dev)
flutter run -d chrome

# Run on Android emulator
flutter run -d android

# Run on iOS simulator (macOS only)
flutter run -d ios
```

---

## Development Workflow

| Target | Purpose |
|---|---|
| Chrome | Fast UI iteration and hot reload |
| Android Emulator | Test gestures, drag & drop, real behaviour |
| iOS Simulator (Mac) | Pre-release testing before App Store submission |

Code is **identical across all targets** — only switch machines for iOS testing.

---

## Key Packages (suggested)

| Package | Purpose |
|---|---|
| `flutter_image_compress` | Compress cover images before saving |
| `uuid` | Generate unique IDs for bookcases, shelves, books |
| `path_provider` | Access local file system paths |
| `image_picker` | Pick images from gallery or camera |
| `google_sign_in` + `googleapis` | Google Drive sync |
| `flutter_riverpod` | State management |
| `reorderables` or similar | Drag & drop shelf reordering |
