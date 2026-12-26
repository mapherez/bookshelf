import { empty, newRoom, now, uid } from '../src/library.ts'

// Imported by tests only, after the empty-start checks.
export function testLibrary() {
  const lib = empty()
  const living = newRoom('Living Room', 2, 'Sofa')
  const study = newRoom('Study', 2, 'LampDesk')
  living.rank = 0
  study.rank = 1
  lib.doc.libraryData.bookcases = [living, study]
  living.shelves[0].books = Array.from({ length: 14 }, (_, position) => ({
    id: uid(),
    title: ['Dune', 'Solaris', 'Traveler'][position] ?? 'Book ' + position,
    author: 'Test Author',
    updatedAt: now(),
    position,
    status: position < 2 ? 'Reading' : 'To Read',
  }))
  for (const shelf of [living.shelves[1], study.shelves[1]]) {
    shelf.books.push({ ...living.shelves[0].books[3], id: uid(), position: 0 })
  }
  return lib
}
