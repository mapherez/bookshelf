# Personal Library Manager – Feature Overview

## Goal
A simple, offline-first mobile application (iOS & Android) that allows users to digitally manage the physical location of books in their home library.

The app mirrors real-world bookshelves so users always know where each book is located.

---

## Core Concept

The application represents the user's real-world book storage:

```
Home
→ Bookcases (furniture)
  → Shelves (inside bookcases)
    → Books (positions on shelves)
```

Each book has a visual and logical location.

---

## Tech Stack

- **Framework:** Flutter (iOS, Android, Web)
- **Local Storage:** JSON (`books.json`) + compressed image folder (`/covers`)
- **Image Compression:** `flutter_image_compress` (max width 400px, quality 80%)
- **Cloud Sync:** Manual sync to Google Drive / iCloud (folder-based, incremental)

---

## Data Architecture

All library data is stored in a **single JSON file**. Cover images are stored separately as compressed JPGs in a `/covers` folder, referenced by relative path in the JSON.

```
/MyLibrary
  books.json
  /covers
    <uuid>.jpg
    <uuid>.jpg
```

The app is **stateless by design** — no data is stored inside the app itself. Everything lives in the `/MyLibrary` folder, making sync and restore straightforward.

---

# Main Features

## 1. Bookcase Management

Users can create digital representations of their real bookcases.

Capabilities:
- Create a new bookcase
- Name the bookcase (e.g. "Living Room", "Bedroom", "Office")
- Choose the number of shelves
- Edit bookcase name
- Add or remove shelves
- Delete bookcases

Each bookcase visually displays its shelves.

---

## 2. Shelf Organization

Shelves represent the physical shelves inside a bookcase.

Capabilities:
- Add shelves
- Remove shelves
- Rearrange books inside shelves
- Move books between shelves

Each shelf displays books in order from left to right.

---

## 3. Book Management

Users can add books and place them in specific shelf positions.

Capabilities:
- Add a book
- Edit book details
- Remove a book
- Move books within a shelf
- Move books between shelves
- Move books between bookcases

Book information includes:
- Title
- Author
- Cover image (compressed on import)
- Optional notes

---

## 4. Drag and Drop Organization

Books can be visually rearranged to match the physical shelf.

Capabilities:
- Drag books within the same shelf
- Drag books to other shelves
- Drag books to different bookcases
- Automatic position update on drop

---

## 5. Book Visualization

Books are displayed visually to resemble real shelves.

### Cover Mode (Default)
Books are shown using their front cover as thumbnails.

### Spine Mode
Books are displayed using spine-style thumbnails to simulate a real bookshelf view.

Users can switch between display modes at any time.

---

## 6. Library Overview (Home Screen)

The home screen shows all bookcases.

Capabilities:
- View all bookcases
- Quick preview of books inside each bookcase
- Select a bookcase to open it
- Create new bookcases

---

## 7. Global Book Search

Users can search for books across the entire library.

Search fields:
- Title
- Author

Search results show the exact location of each book.

Example:
```
"Dune" → Shelf 2 → Living Room Bookcase
```

---

## 8. Cover Image Handling

When a user adds a cover image to a book:
1. User selects an image from gallery or camera
2. App automatically compresses the image (`maxWidth: 400px, quality: 80%`)
3. Compressed file is saved to `/covers/<uuid>.jpg`
4. JSON stores the relative path: `"cover": "covers/<uuid>.jpg"`

Target size per cover: **20–60KB**. 500 books ≈ ~30MB maximum.

---

## 9. Cloud Sync

The app syncs the entire `/MyLibrary` folder to Google Drive or iCloud.

Behaviour:
- Sync is **manual** — triggered by the user
- Sync is **incremental** — only new or changed files are uploaded
- Restoring on a new device = download the folder and point the app to it
- No backend, no account required beyond the user's own cloud storage

Supported providers:
- Google Drive
- Apple iCloud

---

## 10. Offline First

The application works fully without internet.

- All data stored locally in `/MyLibrary`
- No account required to use the app
- Cloud sync is optional and manual

---

## 11. Settings

Application configuration.

- Display mode (cover / spine)
- Cloud sync settings (provider, folder path)
- Library preferences

---

# Future Enhancements

## Automatic Book Information
Books can be added automatically using external data sources.

- Search by title or ISBN
- Auto-fetch title, author, and cover image

Possible integrations:
- Google Books API
- OpenLibrary API

---

## Barcode / ISBN Scanner
- Scan ISBN barcode using device camera
- Auto-fill book information
- Automatically download and compress cover image

---

## Reading Tracking
- Mark books as read / reading / unread
- Track reading status
- Add personal notes per book

---

## Library Statistics
- Total number of books
- Books per bookcase
- Books per author
- Books per genre

---

## Visual Shelf Customization
- Shelf styles and themes
- Background customization
- Book spacing options

---

## User Profile & Export
- Export / import full library
- Manage sync settings

---

# Long-Term Vision

A lightweight personal library system that:
- Mirrors real book storage
- Works fully offline
- Runs on iOS, Android, and Web (Flutter)
- Stays simple, fast, and dependency-free
