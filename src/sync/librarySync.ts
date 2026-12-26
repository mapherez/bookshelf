import { inventory, parseDocument, type Library } from '../library.ts'
import { imageData, maxImageBytes } from '../storage.ts'
import { type CloudFiles, type RemoteFile, RetryableError } from './engine.ts'
import { mergeLibrary, type Data } from './merge.ts'

const main = 'library.json'
const previous = 'library.previous.json'
type Asset = { file: string; hash: string; mime: string; size: number }
type Snapshot = { schemaVersion: 1; libraryData: Data; covers: Record<string, Asset> }

export async function checksum(blob: Blob) {
  const bytes = new Uint8Array(await crypto.subtle.digest('SHA-256', await blob.arrayBuffer()))
  return Array.from(bytes, (b) => b.toString(16).padStart(2, '0')).join('')
}
function coverIds(data: Data, selected?: string) {
  const ids = new Set<string>()
  const rooms = data.bookcases
    .slice()
    .sort((a, b) => Number(b.id === selected) - Number(a.id === selected))
  for (const { book } of inventory({ libraryData: { bookcases: rooms } })) {
    if (book.coverAssetId) ids.add(book.coverAssetId)
  }
  return ids
}
function parse(input: unknown): Snapshot {
  const snapshot = input as Snapshot
  if (
    snapshot?.schemaVersion !== 1 ||
    !snapshot.libraryData ||
    !snapshot.covers ||
    typeof snapshot.covers !== 'object' ||
    Array.isArray(snapshot.covers)
  )
    throw Error('Unsupported Drive library. Sync stopped.')
  // Local imports are ordered by dense positions. Deleted entries can share
  // a position, so restore canonical rank order before comparing snapshots.
  const libraryData = mergeLibrary(parseDocument(snapshot).libraryData, { bookcases: [] })
  for (const id of coverIds(libraryData)) {
    const info = snapshot.covers[id]
    if (
      !Object.hasOwn(snapshot.covers, id) ||
      !info ||
      typeof info.file !== 'string' ||
      !info.file ||
      !/^[a-f0-9]{64}$/.test(info.hash) ||
      !/^image\/(png|jpeg|webp|gif|avif)$/.test(info.mime) ||
      !Number.isInteger(info.size) ||
      info.size < 1 ||
      info.size > maxImageBytes
    )
      throw Error('Invalid Drive cover information. Sync stopped.')
  }
  return { schemaVersion: 1, libraryData, covers: snapshot.covers }
}
const json = (doc: Snapshot) => new Blob([JSON.stringify(doc)], { type: 'application/json' })
async function readFile(files: CloudFiles, ref: RemoteFile) {
  const blob = await files.read(ref.id)
  return parse(JSON.parse(await blob.text()))
}
async function checkVersion(files: CloudFiles, expected?: RemoteFile) {
  const latest = await files.find(main)
  if (latest?.id !== expected?.id || latest?.version !== expected?.version)
    throw new RetryableError('Library changed on another device. Retrying.')
}
async function coverManifest(
  files: CloudFiles,
  data: Data,
  images: Library['images'],
  remote?: Snapshot,
) {
  const covers: Record<string, Asset> = Object.create(null)
  const known = new Map(Object.values(remote?.covers ?? {}).map((asset) => [asset.hash, asset]))
  for (const id of coverIds(data)) {
    if (remote && Object.hasOwn(remote.covers, id)) {
      covers[id] = remote.covers[id]
      continue
    }
    const local = images[id]
    if (!Object.hasOwn(images, id) || !local?.startsWith('data:image/'))
      throw Error('A cover is missing. Restore or remove that cover before syncing.')
    const blob = await (await fetch(local)).blob()
    const hash = await checksum(blob)
    const existing = known.get(hash)
    if (existing) {
      covers[id] = existing
      continue
    }
    const name = 'cover-' + hash
    const ref = (await files.find(name)) ?? (await files.put(name, blob))
    const asset = { file: ref.id, hash, mime: blob.type, size: blob.size }
    known.set(hash, asset)
    covers[id] = asset
  }
  return covers
}

// Send assets first. A failed transfer must never publish an incomplete catalogue.
// Never send local UI preferences, auth, the pending count or this device's ID as the recipient's identity.
export async function reconcile(
  files: CloudFiles,
  local: Library,
  stillCurrent: () => boolean = () => true,
) {
  const current = await files.find(main)
  const remote = current ? await readFile(files, current) : undefined
  const data = mergeLibrary(local.doc.libraryData, remote?.libraryData ?? { bookcases: [] })
  const covers = await coverManifest(files, data, local.images, remote)
  const merged: Snapshot = { schemaVersion: 1, libraryData: data, covers }
  if (!stillCurrent()) throw new RetryableError('Local library changed. Retrying.')
  if (
    remote ? JSON.stringify(data) !== JSON.stringify(remote.libraryData) : data.bookcases.length > 0
  ) {
    await checkVersion(files, current)
    if (remote) await files.put(previous, json(remote), await files.find(previous))
    if (!stillCurrent()) throw new RetryableError('Local library changed. Retrying.')
    if (remote) await checkVersion(files, current)
    const written = await files.put(main, json(merged), current)
    await checkVersion(files, written)
  }
  return merged
}

// Display the catalogue before fetching images. Yield small batches so that
// downloaded covers survive navigation and retries without blocking the editor.
export async function* downloadCovers(
  files: CloudFiles,
  snapshot: Snapshot,
  images: Library['images'],
  selected?: string,
) {
  const cache = new Map<string, string>()
  const missing: string[] = []
  for (const id of coverIds(snapshot.libraryData, selected)) {
    if (Object.hasOwn(images, id)) cache.set(snapshot.covers[id].hash, images[id])
    else missing.push(id)
  }
  let batch: Record<string, string> = Object.create(null)
  for (const [index, id] of missing.entries()) {
    const asset = snapshot.covers[id]
    let url = cache.get(asset.hash)
    if (!url) {
      const blob = await files.read(asset.file)
      if (blob.size !== asset.size || (await checksum(blob)) !== asset.hash)
        throw Error('A downloaded cover failed its integrity check. Try syncing again.')
      url = await imageData(blob.slice(0, blob.size, asset.mime))
      cache.set(asset.hash, url)
    }
    batch[id] = url
    if (index === 0 || index % 8 === 0 || index === missing.length - 1) {
      yield batch
      batch = Object.create(null)
    }
  }
}

export async function previousBackup(files: CloudFiles) {
  const ref = await files.find(previous)
  if (!ref) throw Error('There is no previous Drive backup yet.')
  const snapshot = await readFile(files, ref)
  const images: Library['images'] = {}
  for await (const batch of downloadCovers(files, snapshot, {})) Object.assign(images, batch)
  return { libraryData: snapshot.libraryData, images }
}
