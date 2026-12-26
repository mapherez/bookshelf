export const statuses = ['No status', 'To Read', 'Reading', 'Done'] as const
export type Status = (typeof statuses)[number]
type Entry = {
  id: string
  updatedAt: string
  deletedAt?: string | null
  lastModifiedBy?: string | null
}
export type Book = Entry & {
  position: number
  title: string
  author: string
  isbn?: string | null
  coverAssetId?: string | null
  notes?: string | null
  status: Status
}
export type Shelf = Entry & { position: number; books: Book[] }
export const bookcaseIcons = {
  LibraryBig: 'Library',
  Sofa: 'Sofa',
  LampDesk: 'Desk lamp',
  BedDouble: 'Bed',
  House: 'House',
  Armchair: 'Armchair',
  Coffee: 'Coffee',
  CookingPot: 'Kitchen',
  Briefcase: 'Office',
  GraduationCap: 'School',
  Baby: 'Nursery',
  Gamepad2: 'Games',
  Heart: 'Heart',
  Star: 'Star',
  Moon: 'Moon',
  Trees: 'Trees',
  Rocket: 'Rocket',
  Mountain: 'Mountain',
  Castle: 'Castle',
  Globe: 'Globe',
} as const
export type BookcaseIcon = keyof typeof bookcaseIcons
export type Bookcase = Entry & { name: string; icon: BookcaseIcon; shelves: Shelf[] }
export type DocumentData = {
  schemaVersion: number
  libraryData: { bookcases: Bookcase[] }
  syncMetadata: {
    deviceId: string
    lastLocalChangeAt: string
    pendingChanges: number
    syncStatus: string
    lastSuccessfulSyncAt?: string | null
    accountId?: string | null
    accountProvider?: string | null
  }
}
export type Settings = {
  schemaVersion: number
  theme: 'system' | 'light' | 'dark'
  view: 'shelves' | 'list' | 'grid'
  displayMode: 'cover' | 'spine'
  selected?: string
  collapsed?: boolean
}
export type Library = {
  doc: DocumentData
  settings: Settings
  images: Record<string, string>
  sample?: boolean
}
export type Located = { book: Book; room: Bookcase; shelf: Shelf; number: number; index: number }
export const now = () => new Date().toISOString()
export const uid = () =>
  crypto.randomUUID?.() ??
  Array.from(crypto.getRandomValues(new Uint8Array(16)), (v) =>
    v.toString(16).padStart(2, '0'),
  ).join('')
export const defaults: Settings = {
  schemaVersion: 1,
  theme: 'system',
  view: 'shelves',
  displayMode: 'cover',
}
export const active = <T extends Entry>(items: T[]) => items.filter((x) => !x.deletedAt)
export function inventory(doc: DocumentData): Located[] {
  return active(doc.libraryData.bookcases).flatMap((room) =>
    active(room.shelves).flatMap((shelf, i) =>
      active(shelf.books).map((book, index) => ({ book, room, shelf, number: i + 1, index })),
    ),
  )
}
export function normalize(value: string) {
  return value.toLowerCase().normalize('NFD').replace(/\p{M}/gu, '').replaceAll('’', "'").trim()
}
export function matches(b: Pick<Book, 'title' | 'author' | 'isbn'>, q: string) {
  const key = normalize(q)
  return (
    normalize(b.title + ' ' + b.author).includes(key) ||
    !!(
      b.isbn &&
      /^[\d -]+x?$/.test(key) &&
      key.match(/\d/) &&
      b.isbn.replace(/[- ]/g, '').toLowerCase().includes(key.replace(/[- ]/g, ''))
    )
  )
}
export function newRoom(name: string, count = 1, icon: BookcaseIcon = 'LibraryBig'): Bookcase {
  return {
    id: uid(),
    name,
    icon,
    updatedAt: now(),
    shelves: Array.from({ length: count }, (_, position) => ({
      id: uid(),
      position,
      updatedAt: now(),
      books: [],
    })),
  }
}
export function empty(): Library {
  return {
    doc: {
      schemaVersion: 1,
      libraryData: { bookcases: [] },
      syncMetadata: {
        deviceId: uid(),
        lastLocalChangeAt: now(),
        pendingChanges: 0,
        syncStatus: 'idle',
      },
    },
    settings: { ...defaults },
    images: {},
  }
}
export function stamp(entry: Entry, doc: DocumentData) {
  entry.updatedAt = now()
  entry.lastModifiedBy = doc.syncMetadata.deviceId
}
export function reindex(entries: (Entry & { position: number })[], doc: DocumentData) {
  active(entries).forEach((item, i) => {
    if (item.position !== i) {
      item.position = i
      stamp(item, doc)
    }
  })
}
export function placeBook(doc: DocumentData, book: Book, target: string, index: number) {
  let dest: Shelf | undefined
  for (const room of active(doc.libraryData.bookcases)) {
    for (const shelf of active(room.shelves)) {
      const old = shelf.books.findIndex((b) => b.id === book.id && !b.deletedAt)
      if (old !== -1) {
        shelf.books.splice(old, 1)
        reindex(shelf.books, doc)
      }
      if (shelf.id === target) dest = shelf
      if (old !== -1 || shelf.id === target) {
        stamp(room, doc)
        stamp(shelf, doc)
      }
    }
  }
  if (!dest) throw new Error('Destination shelf no longer exists.')
  const before = active(dest.books)[index]
  stamp(book, doc)
  dest.books.splice(before ? dest.books.indexOf(before) : dest.books.length, 0, book)
  reindex(dest.books, doc)
}
export function reorderShelf(doc: DocumentData, room: Bookcase, id: string, dir: number) {
  const rows = active(room.shelves),
    i = rows.findIndex((s) => s.id === id)
  if (i < 0 || !rows[i + dir]) return
  rows.splice(i + dir, 0, rows.splice(i, 1)[0])
  room.shelves = [...rows, ...room.shelves.filter((x) => x.deletedAt)]
  reindex(rows, doc)
  stamp(room, doc)
}
function invalid(): never {
  throw new Error(
    'Invalid or unsupported Bookshelf backup. Your current library has not been replaced.',
  )
}
function object(v: unknown): Record<string, unknown> {
  if (!v || typeof v !== 'object' || Array.isArray(v)) invalid()
  return v as Record<string, unknown>
}
export function parseDocument(input: unknown): DocumentData {
  const raw = object(structuredClone(input))
  if (raw.schemaVersion !== undefined && raw.schemaVersion !== 1) invalid()
  const data = object(raw.libraryData)
  if (!Array.isArray(data.bookcases)) invalid()
  const ids = new Set<string>()
  function check(item: Entry) {
    object(item)
    if (
      typeof item.id !== 'string' ||
      !item.id ||
      ids.has(item.id) ||
      (item.deletedAt != null && typeof item.deletedAt !== 'string')
    )
      invalid()
    ids.add(item.id)
    item.updatedAt ??= now()
  }
  function sorted<T extends Entry & { position: number }>(items: T[]) {
    if (!Array.isArray(items)) invalid()
    items.forEach((x, i) => {
      check(x)
      if (!Number.isInteger(x.position)) x.position = i
    })
    return items.sort((a, b) => a.position - b.position)
  }
  for (const room of data.bookcases as Bookcase[]) {
    check(room)
    if (typeof room.name !== 'string') invalid()
    if (typeof room.icon !== 'string' || !Object.hasOwn(bookcaseIcons, room.icon))
      room.icon = 'LibraryBig'
    for (const s of sorted(room.shelves)) {
      for (const b of sorted(s.books)) {
        if (typeof b.title !== 'string' || typeof b.author !== 'string') invalid()
        for (const k of [b.isbn, b.notes, b.coverAssetId])
          if (k != null && typeof k !== 'string') invalid()
        if (!statuses.includes(b.status)) b.status = 'No status'
      }
    }
  }
  const sync = { ...empty().doc.syncMetadata, ...object(raw.syncMetadata ?? {}) }
  if (typeof sync.deviceId !== 'string' || !Number.isInteger(sync.pendingChanges)) invalid()
  return {
    ...raw,
    schemaVersion: 1,
    libraryData: data as DocumentData['libraryData'],
    syncMetadata: sync,
  }
}
export function parseSettings(v: unknown): Settings {
  const s = { ...defaults, ...object(v ?? {}) } as Settings
  if (!['light', 'dark', 'system'].includes(s.theme)) s.theme = 'system'
  if (!['grid', 'shelves', 'list'].includes(s.view)) s.view = 'shelves'
  if (!['spine', 'cover'].includes(s.displayMode)) s.displayMode = 'cover'
  return s
}
export function parseBackup(input: unknown): Library {
  const data = object(input)
  const images = object(data.images ?? {})
  for (const value of Object.values(images))
    if (
      typeof value !== 'string' ||
      !/^data:image\/(jpeg|png|webp|gif|avif);base64,[a-zA-Z0-9+/]+=*$/.test(value)
    )
      invalid()
  return {
    doc: parseDocument(data.doc ?? data),
    settings: parseSettings(data.settings),
    images: images as Record<string, string>,
  }
}

export function coverUsage(doc: DocumentData) {
  const usage = new Map<string, Book[]>()
  for (const { book } of inventory(doc)) {
    const id = book.coverAssetId
    if (!id) continue
    const list = usage.get(id) ?? []
    list.push(book)
    usage.set(id, list)
  }
  return usage
}

export function deleteCovers(library: Library, ids: Set<string>) {
  for (const room of library.doc.libraryData.bookcases) {
    for (const shelf of room.shelves) {
      for (const book of shelf.books) {
        if (!book.coverAssetId || !ids.has(book.coverAssetId)) continue
        book.coverAssetId = null
        stamp(book, library.doc)
      }
    }
  }
  for (const id of ids) delete library.images[id]
}
