import { test } from 'node:test'
import assert from 'node:assert/strict'
import 'fake-indexeddb/auto'
import { IDBFactory } from 'fake-indexeddb'
import { testLibrary } from './testLibrary.ts'
import {
  active,
  coverUsage,
  deleteCovers,
  inventory,
  parseBackup,
  parseDocument,
  placeBook,
  reorderShelf,
  matches,
} from '../src/library.ts'
import { Workspace, activeAccount, rememberAccount } from '../src/storage.ts'
import { fetchCover } from '../src/coverImport.ts'
import { Drive } from '../src/drive.ts'

function fixture() {
  return {
    libraryData: {
      bookcases: [
        {
          id: 'case-one',
          name: 'Sala',
          shelves: [
            { id: 'row-one', position: 1, books: [] },
            {
              id: 'row-two',
              position: 0,
              books: [
                {
                  id: 'x',
                  title: 'Deleted',
                  author: 'A',
                  position: 0,
                  deletedAt: '2026-03-11T00:00:00Z',
                },
                {
                  id: 'y',
                  title: 'Árvore',
                  author: 'B',
                  isbn: '978-0-441-17271-9',
                  coverAssetId: 'y.jpg',
                  notes: 'Original',
                },
              ],
            },
          ],
        },
      ],
    },
  }
}
test('books retain notes, covers, names and deleted items but hide tombstones', () => {
  const doc = parseDocument(fixture()),
    visible = inventory(doc)
  assert.equal(visible.length, 1)
  assert.equal(visible[0].number, 1)
  assert.equal(visible[0].room.name, 'Sala')
  assert.equal(visible[0].book.notes, 'Original')
  assert.equal(visible[0].book.status, 'No status')
  assert.equal(visible[0].book.coverAssetId, 'y.jpg')
  assert.equal(visible[0].shelf.books.length, 2)
  assert.ok(matches(visible[0].book, 'arvore'))
  assert.ok(matches(visible[0].book, '9780441172719'))
})
test('order survives shelf and book moves, including across rooms', () => {
  const { doc } = testLibrary()
  const [room, other] = doc.libraryData.bookcases
  const [row] = room.shelves
  const first = row.books[0]
  placeBook(doc, first, row.id, 5)
  assert.equal(row.books[5].id, first.id)
  placeBook(doc, first, other.shelves[1].id, 1)
  reorderShelf(doc, other, other.shelves[1].id, -1)
  const restored = inventory(parseDocument(JSON.parse(JSON.stringify(doc))))
  assert.equal(restored.length, 16)
  const moved = restored.filter((x) => x.book.id === first.id)
  assert.equal(moved.length, 1)
  assert.equal(moved[0].number, 1)
  assert.equal(moved[0].index, 1)
  assert.equal(moved[0].room.id, other.id)
  for (const r of doc.libraryData.bookcases)
    for (const s of r.shelves) active(s.books).forEach((b, i) => assert.equal(b.position, i))
})
test('invalid backups fail before replacement', () => {
  for (const raw of [
    null,
    {},
    { libraryData: {} },
    { bookcases: [null] },
    { schemaVersion: 13, bookcases: [] },
    { ...fixture(), images: { id: 'file:///garbage' } },
  ])
    assert.throws(() => parseBackup(raw))
  const dup = fixture()
  dup.libraryData.bookcases.push(dup.libraryData.bookcases[0])
  assert.throws(() => parseBackup(dup))
})
test('new guest and account workspaces start and stay empty', async (t) => {
  const original = globalThis.indexedDB
  globalThis.indexedDB = new IDBFactory()
  t.after(() => {
    globalThis.indexedDB = original
  })
  for (const key of ['guest', 'google:new@example.org']) {
    const store = new Workspace(key)
    const lib = await store.read()
    assert.deepEqual(lib.doc.libraryData.bookcases, [])
    assert.deepEqual(lib.images, {})
    assert.ok(!lib.sample)
    lib.settings.theme = 'dark'
    await store.write(lib)
    const saved = await new Workspace(key).read()
    assert.equal(saved.settings.theme, 'dark')
    assert.deepEqual(saved.doc.libraryData.bookcases, [])
  }
})
function database(version: number) {
  return new Promise<IDBDatabase>((resolve, reject) => {
    const req = indexedDB.open('bookshelf_app', version)
    req.onupgradeneeded = () => {
      for (const name of ['documents', 'settings', 'cover_assets'])
        req.result.createObjectStore(name)
    }
    req.onsuccess = () => resolve(req.result)
    req.onerror = () => reject(req.error)
  })
}
test('upgrading removes retired records, preserves React workspaces and rejects stale edits', async () => {
  const db = await database(3)
  const tx = db.transaction(['documents', 'settings', 'cover_assets'], 'readwrite')
  tx.objectStore('documents').put('old', 'library_document')
  tx.objectStore('documents').put('old', 'google:dev@example.org::document::library_document')
  tx.objectStore('settings').put('old', 'app_settings')
  tx.objectStore('cover_assets').put('old', 'y.jpg')
  tx.objectStore('documents').put(
    { doc: parseDocument(fixture()), settings: { displayMode: 'spine' }, revision: 'one' },
    'guest::react::library',
  )
  tx.objectStore('cover_assets').put('data:image/png;base64,AAEC', 'guest::react::cover::y.jpg')
  tx.objectStore('cover_assets').put(
    'data:image/png;base64,AAEC',
    'google:dev@example.org::react::cover::y.jpg',
  )
  await new Promise((resolve) => (tx.oncomplete = resolve))
  db.close()
  assert.equal(await activeAccount(), 'guest')
  const upgraded = await database(4)
  for (const name of ['documents', 'settings', 'cover_assets']) {
    const keys = upgraded.transaction(name).objectStore(name).getAllKeys()
    await new Promise((resolve) => (keys.onsuccess = resolve))
    assert.ok(keys.result.every((k) => String(k).includes('::react::')))
  }
  upgraded.close()
  const guest = new Workspace('guest'),
    second = new Workspace('guest')
  const data = await guest.read(),
    stale = await second.read()
  assert.equal(data.images['y.jpg'], 'data:image/png;base64,AAEC')
  assert.equal(data.settings.displayMode, 'spine')
  inventory(data.doc)[0].book.status = 'Done'
  inventory(data.doc)[0].room.icon = 'Castle'
  await guest.write(data)
  await assert.rejects(second.write(stale), /another tab/)
  const reload = await guest.read()
  assert.equal(inventory(reload.doc)[0].book.status, 'Done')
  assert.equal(inventory(reload.doc)[0].room.icon, 'Castle')
  deleteCovers(reload, new Set(['y.jpg']))
  await guest.write(reload)
  assert.deepEqual((await guest.read()).images, {})
  await rememberAccount('google:dev@example.org')
  const drive = new Workspace(await activeAccount())
  assert.deepEqual((await drive.read()).images, data.images)
  assert.equal(inventory((await drive.read()).doc).length, 0)
  await rememberAccount('guest')
})
test('cover cleanup distinguishes unused files and removes shared references without deleting books', () => {
  const lib = testLibrary()
  lib.images = { unused: 'a', shared: 'b' }
  const [a, b, c] = inventory(lib.doc)
  a.book.coverAssetId = 'unused'
  a.book.deletedAt = new Date().toISOString()
  b.book.coverAssetId = c.book.coverAssetId = 'shared'
  assert.equal(coverUsage(lib.doc).get('shared')?.length, 2)
  assert.equal(coverUsage(lib.doc).has('unused'), false)
  deleteCovers(lib, new Set(['unused']))
  assert.deepEqual(lib.images, { shared: 'b' })
  assert.equal(a.book.coverAssetId, null)
  deleteCovers(lib, new Set(['shared']))
  assert.equal(b.book.coverAssetId, null)
  assert.equal(c.book.coverAssetId, null)
  assert.equal(inventory(lib.doc).length, 15)
})
test('cover URL validation and download size limit', async (t) => {
  const signal = new AbortController().signal
  for (const url of ['file:///private', 'javascript:alert(1)', 'https://user:pass@example.org']) {
    await assert.rejects(fetchCover(url, signal), /direct HTTP/)
  }
  t.mock.method(globalThis, 'fetch', async (_url: URL, init: RequestInit) => {
    assert.equal(init.credentials, 'omit')
    assert.equal(init.referrerPolicy, 'no-referrer')
    return new Response(new Uint8Array(10 * 1024 * 1024 + 1))
  })
  await assert.rejects(fetchCover('https://example.org/large.jpg', signal), /10 MB/)
})
test('Google Drive uses the last valid backup when the current copy is invalid', async (t) => {
  const docs: Record<string, string> = {
    'bookshelf-backup.json': 'bad json',
    'bookshelf-backup-prev.json': JSON.stringify(fixture()),
    'settings.json': '{"displayMode":"spine"}',
  }
  t.mock.method(globalThis, 'fetch', async (input: string, init: RequestInit) => {
    assert.equal((init.headers as Record<string, string>).Authorization, 'Bearer test')
    const url = new URL(input),
      name = url.searchParams.get('q')?.split("'")[1]
    if (name) return Response.json({ files: docs[name] ? [{ id: name, name, version: '1' }] : [] })
    return new Response(docs[url.pathname.split('/').at(-1)!])
  })
  const { lib, fallback } = await new Drive('test').restore()
  assert.equal(fallback, true)
  assert.equal(lib.settings.displayMode, 'spine')
  assert.equal(inventory(lib.doc)[0].book.title, 'Árvore')
})
test('Drive backs up the previous file and checks for concurrent edits', async (t) => {
  let version = 1
  const writes: string[] = []
  const sample = testLibrary()
  const doc = JSON.stringify(sample.doc)
  t.mock.method(globalThis, 'fetch', async (input: string, init: RequestInit) => {
    const url = new URL(input),
      name = url.searchParams.get('q')?.split("'")[1]
    if (name) return Response.json({ files: [{ id: name, name, version: String(version) }] })
    if (init.method === 'PATCH') {
      writes.push(url.pathname.split('/').at(-1)!)
      if (writes.length === 1) assert.equal(await (init.body as Blob).text(), doc)
      return Response.json({})
    }
    return new Response(doc)
  })
  const drive = new Drive('test')
  assert.equal(await drive.backup(sample, () => false), false)
  assert.deepEqual(writes, [])
  assert.equal(await drive.backup(sample, () => true), true)
  assert.deepEqual(writes, ['bookshelf-backup-prev.json', 'settings.json', 'bookshelf-backup.json'])
  await assert.rejects(
    drive.backup(sample, () => {
      version++
      return true
    }),
    /changed/,
  )
  assert.equal(writes.filter((x) => x === 'bookshelf-backup.json').length, 1)
})
