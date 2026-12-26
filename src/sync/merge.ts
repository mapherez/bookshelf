import {
  type Book,
  type Bookcase,
  type DocumentData,
  type Shelf,
  type Entry,
  reindex,
  markDeleted,
  stamp,
} from '../library.ts'
export type Data = DocumentData['libraryData']

function compare(a: string, b: string) {
  return a === b ? 0 : a < b ? -1 : 1
}
function byRank(a: Entry, b: Entry) {
  return (a.rank ?? 0) - (b.rank ?? 0) || compare(a.id, b.id)
}

// IDs are global. Placement travels with the winning book or shelf, so a
// concurrent move never leaves a second copy in the old parent.
type Row<T extends Entry> = { parent: string; value: T }
function upsert<T extends Entry>(map: Map<string, Row<T>>, value: T, parent = '') {
  const current = map.get(value.id)
  if (current) {
    const old = current.value
    const order =
      Date.parse(value.updatedAt) - Date.parse(old.updatedAt) ||
      Number(!!value.deletedAt) - Number(!!old.deletedAt) ||
      compare(value.lastModifiedBy ?? '', old.lastModifiedBy ?? '') ||
      compare(parent, current.parent) ||
      compare(JSON.stringify(value), JSON.stringify(old))
    if (order <= 0) return
  }
  map.set(value.id, { parent, value })
}

export function mergeLibrary(local: Data, remote: Data): Data {
  const rooms = new Map<string, Row<Bookcase>>()
  const shelves = new Map<string, Row<Shelf>>()
  const books = new Map<string, Row<Book>>()
  for (const source of [local, remote]) {
    for (const room of source.bookcases) {
      upsert(rooms, { ...room, rank: room.rank ?? Date.parse(room.updatedAt), shelves: [] })
      for (const shelf of room.shelves) {
        upsert(
          shelves,
          { ...shelf, rank: shelf.rank ?? shelf.position, position: 0, books: [] },
          room.id,
        )
        for (const book of shelf.books)
          upsert(books, { ...book, rank: book.rank ?? book.position, position: 0 }, shelf.id)
      }
    }
  }
  for (const { value, parent } of books.values()) {
    if (shelves.has(value.id) || rooms.has(value.id)) throw Error('Overlapping library IDs.')
    shelves.get(parent)!.value.books.push(value)
  }
  for (const { value, parent } of shelves.values()) {
    if (rooms.has(value.id)) throw Error('Overlapping library IDs.')
    value.books.sort(byRank)
    reindex(value.books)
    rooms.get(parent)!.value.shelves.push(value)
  }
  const bookcases = Array.from(rooms.values(), ({ value }) => value).sort(byRank)
  for (const room of bookcases) {
    room.shelves.sort(byRank)
    reindex(room.shelves)
  }
  return { bookcases }
}

// An explicit restore is an edit. Tombstone anything being replaced so it
// cannot silently return on the next pull. Keep device settings and identity.
export function restoreLibrary(current: DocumentData, incoming: Data): Data {
  const removed = structuredClone(current.libraryData)
  for (const room of removed.bookcases) markDeleted(room, current)
  const restored = structuredClone(incoming)
  const times = new Map<string, string>()
  function visit(data: Data, process: (item: Entry) => void) {
    for (const room of data.bookcases) {
      process(room)
      for (const shelf of room.shelves) {
        process(shelf)
        shelf.books.forEach(process)
      }
    }
  }
  visit(removed, (item) => times.set(item.id, item.updatedAt))
  visit(restored, (item) => {
    item.updatedAt = times.get(item.id) ?? item.updatedAt
    stamp(item, current)
  })
  return mergeLibrary(removed, restored)
}
