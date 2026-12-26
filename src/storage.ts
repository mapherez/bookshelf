import { empty, parseDocument, parseSettings, uid, type Library } from './library.ts'

function open(): Promise<IDBDatabase> {
  return new Promise((resolve, reject) => {
    const req = indexedDB.open('bookshelf_app', 4)
    req.onupgradeneeded = () => {
      // Version 3 shared these stores with the retired client. Keep only web workspaces.
      const keep = {
        documents: (key: string) => key.endsWith('::react::library'),
        settings: (key: string) => key === 'react_session',
        cover_assets: (key: string) => key.includes('::react::cover::'),
      }
      for (const [name, isCurrent] of Object.entries(keep)) {
        if (!req.result.objectStoreNames.contains(name)) {
          req.result.createObjectStore(name)
          continue
        }
        const store = req.transaction!.objectStore(name)
        const keys = store.openKeyCursor()
        keys.onsuccess = () => {
          const cursor = keys.result
          if (!cursor) return
          if (typeof cursor.key !== 'string' || !isCurrent(cursor.key)) store.delete(cursor.key)
          cursor.continue()
        }
      }
    }
    req.onerror = () => reject(req.error)
    req.onblocked = () => reject(new Error('Close other Bookshelf tabs and reload.'))
    req.onsuccess = () => {
      req.result.onversionchange = () => req.result.close()
      resolve(req.result)
    }
  })
}
function value<T>(req: IDBRequest<T>): Promise<T> {
  return new Promise((resolve, reject) => {
    req.onsuccess = () => resolve(req.result)
    req.onerror = () => reject(req.error)
  })
}

export async function activeAccount() {
  const db = await open()
  try {
    const current = await value(
      db.transaction('settings').objectStore('settings').get('react_session'),
    )
    return typeof current === 'string' ? current : 'guest'
  } finally {
    db.close()
  }
}
export async function rememberAccount(account: string) {
  const db = await open()
  try {
    const tx = db.transaction('settings', 'readwrite')
    await new Promise<void>((resolve, reject) => {
      tx.oncomplete = () => resolve()
      tx.onabort = () => reject(tx.error)
      tx.objectStore('settings').put(account, 'react_session')
    })
  } finally {
    db.close()
  }
}
export const maxImageBytes = 10 * 1024 * 1024
export async function imageData(blob: Blob): Promise<string> {
  if (
    !/^image\/(jpeg|png|webp|gif|avif)$/.test(blob.type) ||
    !blob.size ||
    blob.size > maxImageBytes
  )
    throw new Error('Choose a JPG, PNG, GIF, AVIF or WebP image up to 10 MB.')
  const bytes = new Uint8Array(await blob.arrayBuffer())
  // Full chunks must be multiples of three to avoid padding in the middle.
  let data = 'data:' + blob.type + ';base64,'
  for (let i = 0; i < bytes.length; i += 24576)
    data += btoa(String.fromCharCode(...bytes.subarray(i, i + 24576)))
  return data
}
export class Workspace {
  readonly account: string
  private key: string
  private revision?: string
  private saved: Record<string, string> = {}
  constructor(account: string) {
    this.account = account
    this.key = account + '::react::library'
  }
  async read(): Promise<Library> {
    const db = await open()
    try {
      const tx = db.transaction(['documents', 'cover_assets'])
      const covers = tx.objectStore('cover_assets')
      const prefix = this.account + '::react::cover::'
      // Include unused covers so they can be inspected and removed after a reload.
      const range = IDBKeyRange.bound(prefix, prefix.slice(0, -1) + ';', false, true)
      const [current, keys, images] = await Promise.all([
        value(tx.objectStore('documents').get(this.key)),
        value(covers.getAllKeys(range)),
        value(covers.getAll(range)),
      ])
      const lib: Library = current
        ? {
            doc: parseDocument(current.doc),
            settings: parseSettings(current.settings),
            sample: current.sample === true,
            images: {},
          }
        : empty()
      lib.images = Object.fromEntries(
        keys.map((key, i) => [(key as string).slice(prefix.length), images[i]]),
      )
      this.revision = current?.revision
      this.saved = { ...lib.images }
      return lib
    } finally {
      db.close()
    }
  }
  async write(lib: Library) {
    const db = await open()
    try {
      const revision = uid(),
        expected = this.revision
      const tx = db.transaction(['documents', 'cover_assets'], 'readwrite')
      const docs = tx.objectStore('documents'),
        covers = tx.objectStore('cover_assets')
      await new Promise<void>((resolve, reject) => {
        let conflict = false
        tx.onabort = () =>
          reject(
            conflict
              ? new Error('The library changed in another tab. Reload before editing.')
              : tx.error,
          )
        tx.oncomplete = () => resolve()
        const read = docs.get(this.key)
        read.onsuccess = () => {
          if (read.result?.revision !== expected) {
            conflict = true
            tx.abort()
            return
          }
          docs.put(
            { doc: lib.doc, settings: lib.settings, sample: lib.sample === true, revision },
            this.key,
          )
          for (const [id, data] of Object.entries(lib.images))
            if (data !== this.saved[id]) covers.put(data, this.account + '::react::cover::' + id)
          for (const id of Object.keys(this.saved))
            if (!Object.hasOwn(lib.images, id))
              covers.delete(this.account + '::react::cover::' + id)
        }
      })
      this.revision = revision
      this.saved = { ...lib.images }
    } finally {
      db.close()
    }
  }
}
