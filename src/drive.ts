import { inventory, now, parseBackup, parseSettings, type Library } from './library.ts'
import { imageData } from './storage.ts'
type FileRef = { id: string; name: string; version: string }
type GoogleIdentity = {
  accounts: {
    oauth2: {
      initTokenClient: (config: {
        client_id: string
        scope: string
        callback: (r: { access_token?: string }) => void
        error_callback: () => void
      }) => { requestAccessToken: (opts: { prompt: string }) => void }
    }
  }
}
declare global {
  interface Window {
    google?: GoogleIdentity
  }
}
const base = 'https://www.googleapis.com/drive/v3'
const upload = 'https://www.googleapis.com/upload/drive/v3/files'
const main = 'bookshelf-backup.json',
  previous = 'bookshelf-backup-prev.json'

export function authorize(clientId: string): Promise<Drive> {
  return new Promise((resolve, reject) => {
    const fail = () => reject(new Error('Google connection cancelled or unavailable.'))
    if (!window.google) return fail()
    window.google.accounts.oauth2
      .initTokenClient({
        client_id: clientId,
        scope: 'https://www.googleapis.com/auth/drive.file',
        error_callback: fail,
        callback: (response) => {
          if (!response.access_token) return fail()
          const drive = new Drive(response.access_token)
          drive.identify().then(() => resolve(drive), reject)
        },
      })
      .requestAccessToken({ prompt: 'select_account' })
  })
}
export class Drive {
  email = ''
  private token: string
  constructor(token: string) {
    this.token = token
  }
  private async request(url: string, init?: RequestInit) {
    const res = await fetch(url, {
      ...init,
      signal: AbortSignal.timeout(60000),
      headers: { ...init?.headers, Authorization: 'Bearer ' + this.token },
    })
    if (!res.ok)
      throw new Error(
        res.status === 401
          ? 'Google session expired. Reconnect to continue.'
          : 'Drive request failed (' + res.status + '). Try again.',
      )
    return res
  }
  async identify() {
    const profile = await (await this.request(base + '/about?fields=user(emailAddress)')).json()
    const email = profile.user?.emailAddress?.trim().toLowerCase()
    if (!email) throw new Error('Google did not return an account.')
    this.email = email
  }
  private async find(name: string) {
    const escaped = name.replaceAll('\\', '\\\\').replaceAll("'", "\\'")
    const query = new URLSearchParams({
      q: `name='${escaped}' and trashed=false`,
      fields: 'files(id,name,version)',
      pageSize: '2',
    })
    const result = await (await this.request(base + '/files?' + query)).json()
    const files: FileRef[] = result.files
    if (files.length > 1)
      throw new Error(
        'More than one Drive file named ' + name + '. Resolve the duplicate before syncing.',
      )
    return files[0] as FileRef | undefined
  }
  private async download(file: FileRef) {
    return this.request(base + '/files/' + encodeURIComponent(file.id) + '?alt=media')
  }
  private async put(name: string, data: Blob, ref?: FileRef) {
    if (ref) {
      await this.request(upload + '/' + encodeURIComponent(ref.id) + '?uploadType=media', {
        method: 'PATCH',
        body: data,
      })
      return
    }
    const boundary = 'bookshelf_' + crypto.randomUUID()
    const body = new Blob([
      `--${boundary}\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n${JSON.stringify({ name, mimeType: data.type })}\r\n--${boundary}\r\nContent-Type: ${data.type}\r\n\r\n`,
      data,
      `\r\n--${boundary}--`,
    ])
    await this.request(upload + '?uploadType=multipart', {
      method: 'POST',
      headers: { 'Content-Type': 'multipart/related; boundary=' + boundary },
      body,
    })
  }
  async restore() {
    const file = await this.find(main)
    let lib: Library | undefined
    if (file) {
      const raw = await (await this.download(file)).text()
      try {
        lib = parseBackup(JSON.parse(raw))
      } catch {
        /* Try the last good version. */
      }
    }
    const fallback = !lib
    if (!lib) {
      const older = await this.find(previous)
      if (!older) throw new Error('No valid Bookshelf backup found on Drive.')
      lib = parseBackup(await (await this.download(older)).json())
    }
    const settings = await this.find('settings.json')
    if (settings) lib.settings = parseSettings(await (await this.download(settings)).json())
    for (const { book } of inventory(lib.doc)) {
      const id = book.coverAssetId
      if (!id || Object.hasOwn(lib.images, id)) continue
      const ref = await this.find('cover-meta-' + id + '.json')
      if (!ref) continue
      const meta = await (await this.download(ref)).json()
      const bytes = await this.find('cover-bytes-' + id + '.' + meta.fileExtension)
      if (bytes) lib.images[id] = await imageData(await (await this.download(bytes)).blob())
    }
    return { lib, fallback }
  }
  async backup(lib: Library, confirmReplace: () => boolean) {
    const current = await this.find(main)
    if (current && !confirmReplace()) return false
    const json = (data: unknown) => new Blob([JSON.stringify(data)], { type: 'application/json' })
    if (current) {
      const raw = await (await this.download(current)).json()
      parseBackup(raw)
      await this.put(previous, json(raw), await this.find(previous))
    }
    for (const [id, url] of Object.entries(lib.images)) {
      const bytes = await (await fetch(url)).blob()
      const fileExtension = bytes.type.split('/')[1]
      const name = 'cover-bytes-' + id + '.' + fileExtension,
        meta = 'cover-meta-' + id + '.json'
      if (!(await this.find(name))) await this.put(name, bytes)
      if (!(await this.find(meta)))
        await this.put(
          meta,
          json({
            id,
            fileExtension,
            mimeType: bytes.type,
            byteLength: bytes.size,
            createdAt: now(),
            updatedAt: now(),
          }),
        )
    }
    const latest = await this.find(main)
    if (latest?.id !== current?.id || latest?.version !== current?.version)
      throw new Error('The Drive backup changed. Review it before uploading again.')
    await this.put('settings.json', json(lib.settings), await this.find('settings.json'))
    await this.put(main, json(lib.doc), current)
    return true
  }
}
