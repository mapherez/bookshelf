import { test } from 'node:test'
import assert from 'node:assert/strict'
import { testLibrary } from './testLibrary.ts'
import {
  empty,
  inventory,
  markDeleted,
  placeBook,
  reorderShelf,
  stamp,
  uid,
} from '../src/library.ts'
import { Drive } from '../src/drive.ts'
import {
  SyncEngine,
  ReconnectError,
  RetryableError,
  timing,
  type CloudFiles,
  type Progress,
} from '../src/sync/engine.ts'
import { mergeLibrary, restoreLibrary } from '../src/sync/merge.ts'
import { reconcile, downloadCovers, previousBackup } from '../src/sync/librarySync.ts'

class Files implements CloudFiles {
  data = new Map<string, Blob>()
  versions = new Map<string, number>()
  writes: string[] = []
  async find(name: string) {
    return this.data.has(name) ? { id: name, version: String(this.versions.get(name)) } : undefined
  }
  async read(id: string) {
    assert.ok(this.data.has(id))
    return this.data.get(id)!
  }
  async put(name: string, blob: Blob) {
    this.writes.push(name)
    this.data.set(name, blob)
    const version = (this.versions.get(name) ?? 0) + 1
    this.versions.set(name, version)
    return { id: name, version: String(version) }
  }
}
void test('last edit wins per entity including tombstones, independent of upload order', () => {
  const left = testLibrary()
  const right = structuredClone(left)
  const [a, b, c] = inventory(left.doc)
  const [x, y, z] = inventory(right.doc)
  a.book.title = 'Recent'
  a.book.updatedAt = '2026-03-10T12:00:00Z'
  x.book.title = 'Old'
  x.book.updatedAt = '2026-03-10T11:00:00Z'
  b.book.notes = 'stale'
  b.book.updatedAt = '2026-03-10T11:00:00Z'
  y.book.status = 'Done'
  y.book.updatedAt = '2026-03-10T12:00:00Z'
  markDeleted(c.book, left.doc)
  z.book.updatedAt = '2026-03-09T12:00:00Z'
  const merged = mergeLibrary(left.doc.libraryData, right.doc.libraryData)
  assert.deepEqual(merged, mergeLibrary(right.doc.libraryData, left.doc.libraryData))
  const all = inventory({ libraryData: merged })
  assert.equal(all.find((item) => item.book.id === a.book.id)?.book.title, 'Recent')
  assert.equal(all.find((item) => item.book.id === b.book.id)?.book.status, 'Done')
  assert.equal(all.find((item) => item.book.id === b.book.id)?.book.notes, undefined)
  assert.equal(
    all.some((item) => item.book.id === c.book.id),
    false,
  )
  assert.deepEqual(mergeLibrary(merged, right.doc.libraryData), merged)
})
void test('moves preserve unrelated edits, ranks and the original timestamps of neighbours', () => {
  const { doc } = testLibrary(),
    copy = structuredClone(doc)
  const [first, neighbour] = inventory(doc)
  const original = neighbour.book.updatedAt
  placeBook(doc, first.book, first.shelf.id, 13)
  assert.equal(neighbour.book.updatedAt, original)
  const other = inventory(copy)[1].book
  other.status = 'Done'
  stamp(other, copy)
  const data = mergeLibrary(doc.libraryData, copy.libraryData)
  const shelf = data.bookcases.find((r) => r.id === first.room.id)!.shelves[0]
  assert.equal(shelf.books[0].status, 'Done')
  assert.equal(shelf.books[13].id, first.book.id)
  placeBook(doc, first.book, doc.libraryData.bookcases[1].shelves[0].id, 0)
  reorderShelf(doc, first.room, first.shelf.id, 1)
  const merged = mergeLibrary(copy.libraryData, doc.libraryData)
  const moves = inventory({ libraryData: merged }).filter((x) => x.book.id === first.book.id)
  assert.equal(moves.length, 1)
  assert.equal(moves[0].room.name, 'Study')
  assert.equal(merged.bookcases.find((r) => r.id === first.room.id)?.shelves[1].id, first.shelf.id)
})
void test('two devices retain different additions and resolve equal timestamps deterministically', () => {
  const a = testLibrary(),
    b = structuredClone(a)
  for (const lib of [a, b]) {
    const first = inventory(lib.doc)[0]
    placeBook(lib.doc, { ...first.book, id: uid() }, first.shelf.id, 3)
    first.book.lastModifiedBy = lib === a ? 'first' : 'second'
    first.book.title = first.book.lastModifiedBy
  }
  const combined = mergeLibrary(a.doc.libraryData, b.doc.libraryData)
  assert.equal(inventory({ libraryData: combined }).length, 18)
  assert.deepEqual(combined, mergeLibrary(b.doc.libraryData, a.doc.libraryData))
  assert.equal(
    inventory({ libraryData: combined }).find((i) => i.book.id === inventory(a.doc)[0].book.id)
      ?.book.title,
    'second',
  )
})
void test('publishes metadata without local settings or identity, no write on reads, previous backup is restorable', async () => {
  const files = new Files()
  await reconcile(files, empty())
  assert.deepEqual(files.writes, [])
  const desktop = testLibrary()
  desktop.doc.syncMetadata.email = 'private@example.com'
  desktop.settings.theme = 'dark'
  await reconcile(files, desktop)
  const first = await files.read('library.json')
  assert.doesNotMatch(await first.text(), /private@example|theme|syncMetadata/)
  const phone = empty()
  phone.doc.libraryData = (await reconcile(files, phone)).libraryData
  await reconcile(files, phone)
  assert.deepEqual(files.writes, ['library.json'])
  const old = inventory(phone.doc)[7]
  const item = inventory(desktop.doc).find((i) => i.book.id === old.book.id)!
  markDeleted(item.book, desktop.doc)
  await reconcile(files, desktop)
  assert.deepEqual(files.writes, ['library.json', 'library.previous.json', 'library.json'])
  const previous = await previousBackup(files)
  assert.equal(inventory(previous).length, 16)
  phone.doc.libraryData = (await reconcile(files, phone)).libraryData
  assert.equal(inventory(phone.doc).length, 15)
  assert.equal(files.writes.length, 3, 'a read after deletion should preserve the previous backup')
  phone.doc.libraryData = restoreLibrary(phone.doc, previous.libraryData)
  assert.equal(inventory(await reconcile(files, phone)).length, 16)
})
void test('content-addressed covers transfer once, before publication and after the catalogue', async () => {
  const files = new Files(),
    source = testLibrary()
  const [a, b] = inventory(source.doc)
  a.book.coverAssetId = 'cover1'
  b.book.coverAssetId = 'cover2'
  source.images = { cover1: 'data:image/png;base64,AAEC', cover2: 'data:image/png;base64,AAEC' }
  await reconcile(files, source)
  assert.equal(files.writes.length, 2)
  assert.match(files.writes[0], /^cover-[0-9a-f]{64}$/)
  assert.equal(files.writes[1], 'library.json')
  const target = empty()
  const snap = await reconcile(files, target)
  assert.equal(inventory(snap).length, 16)
  for await (const batch of downloadCovers(files, snap, {})) Object.assign(target.images, batch)
  assert.deepEqual(target.images, source.images)
  files.data.set(files.writes[0], new Blob(['bad']))
  await assert.rejects(downloadCovers(files, snap, {}).next(), /integrity/)
})
void test('detects a concurrent publish and a local edit during upload, never replaces corrupt data', async (t) => {
  const files = new Files(),
    lib = testLibrary()
  await reconcile(files, lib)
  const ref = await files.find('library.json')
  inventory(lib.doc)[0].book.title = 'changed'
  stamp(inventory(lib.doc)[0].book, lib.doc)
  await assert.rejects(
    reconcile(files, lib, () => false),
    RetryableError,
  )
  const original = files.find.bind(files)
  let calls = 0
  t.mock.method(files, 'find', async (name: string) =>
    name === 'library.json' && ++calls > 1 ? { ...ref, version: '5' } : original(name),
  )
  await assert.rejects(reconcile(files, lib), RetryableError)
  files.data.set('library.json', new Blob(['{}']))
  await assert.rejects(reconcile(files, lib), /Unsupported/)
  assert.equal(files.writes.length, 1)
})
void test('scheduler coalesces changes, caps delays, backs off and does not poll while idle', async (t) => {
  t.mock.timers.enable({ apis: ['Date', 'setTimeout'], now: 1_000_000 })
  let calls = 0,
    online = true,
    enabled = true
  const states: Progress[] = []
  const engine = new SyncEngine({
    enabled: () => enabled,
    online: () => online,
    update: (s) => states.push(s),
    run: async () => {
      calls++
      if (calls === 3) throw new RetryableError('network')
      if (calls === 5) throw new ReconnectError()
    },
  })
  await engine.sync()
  const advance = async (ms: number) => {
    t.mock.timers.tick(ms)
    await new Promise((r) => setImmediate(r))
  }
  engine.changed()
  await advance(4000)
  engine.changed()
  await advance(4999)
  assert.equal(calls, 1)
  await advance(1)
  assert.equal(calls, 2)
  engine.resume()
  for (let n = 0; n < 10; n++) {
    engine.changed()
    await advance(3000)
  }
  assert.equal(calls, 3)
  assert.equal(states.at(-1)?.phase, 'error')
  await advance(timing.retry)
  assert.equal(calls, 4)
  await advance(600000)
  assert.equal(calls, 4)
  online = false
  await engine.sync()
  assert.equal(states.at(-1)?.phase, 'offline')
  online = true
  engine.resume(true)
  await advance(0)
  assert.equal(states.at(-1)?.phase, 'reauthorize')
  await advance(600000)
  assert.equal(calls, 5)
  enabled = false
  engine.changed()
  await advance(6000)
  assert.equal(calls, 5)
  await engine.sync(true)
  assert.equal(calls, 6)
  engine.stop()
})
void test('Drive requests stay in appDataFolder and expired access stops requests', async (t) => {
  const token = {
    account: 'test',
    email: 'sample@example.org',
    clientId: 'client',
    token: 'example',
    expires: Date.now() + 60000,
  }
  const signal = new AbortController().signal
  let calls = 0
  t.mock.method(globalThis, 'fetch', async (input: string, init: RequestInit) => {
    calls++
    assert.equal(new Headers(init.headers).get('authorization'), 'Bearer example')
    const url = new URL(input)
    if (init.method === 'POST') {
      assert.match(await (init.body as Blob).text(), /"parents":\["appDataFolder"\]/)
      return Response.json({ id: 'id', version: '1' })
    }
    assert.equal(url.searchParams.get('spaces'), 'appDataFolder')
    return Response.json({ files: [] })
  })
  const drive = new Drive(token, signal)
  await drive.find('library.json')
  await drive.put('library.json', new Blob(['{}'], { type: 'application/json' }))
  const before = calls
  await assert.rejects(
    new Drive({ ...token, expires: 0 }, signal).find('library.json'),
    ReconnectError,
  )
  assert.equal(calls, before)
})

void test('Drive uses resumable uploads for large covers and pauses on ambiguous catalogues', async (t) => {
  const drive = new Drive(
    {
      account: 'test',
      email: 'reader@example.org',
      clientId: 'test',
      token: 'test',
      expires: Date.now() + 60000,
    },
    new AbortController().signal,
  )
  const blob = new Blob([new Uint8Array(6 * 1024 * 1024)], { type: 'image/png' })
  const location = 'https://www.googleapis.com/upload/drive/v3/files?upload_id=test'
  let completed = false
  let requests = 0
  t.mock.method(globalThis, 'fetch', async (input: string, init: RequestInit) => {
    const url = new URL(input)
    if (init.method === 'POST') {
      assert.equal(url.searchParams.get('uploadType'), 'resumable')
      assert.equal(new Headers(init.headers).get('x-upload-content-length'), String(blob.size))
      assert.ok(typeof init.body === 'string')
      assert.deepEqual(JSON.parse(init.body).parents, ['appDataFolder'])
      return new Response(null, { headers: { location } })
    }
    if (init.method === 'PUT') {
      assert.equal(input, location)
      assert.equal(init.body, blob)
      completed = true
      return Response.json({ id: 'large', version: '2' })
    }
    if (++requests === 1) return Response.json({ files: [{ id: 'first' }], nextPageToken: 'more' })
    if (requests === 2) {
      assert.equal(url.searchParams.get('pageToken'), 'more')
      return Response.json({ files: [{ id: 'second' }] })
    }
    return new Response(null, { status: 429 })
  })
  assert.equal((await drive.put('cover-test', blob)).id, 'large')
  assert.ok(completed)
  await assert.rejects(drive.find('library.json'), /Multiple copies/)
  await assert.rejects(drive.find('library.json'), RetryableError)
})
