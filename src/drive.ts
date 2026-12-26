import { ReconnectError, RetryableError, type CloudFiles, type RemoteFile } from './sync/engine.ts'

const scope = 'https://www.googleapis.com/auth/drive.appdata'
const files = 'https://www.googleapis.com/drive/v3/files'
const uploads = 'https://www.googleapis.com/upload/drive/v3/files'
const key = 'bookshelf.drive.session'
type Token = { access_token?: string; expires_in?: number; scope?: string }
type GoogleIdentity = {
  accounts: {
    oauth2: {
      initTokenClient: (config: {
        client_id: string
        scope: string
        include_granted_scopes: boolean
        callback: (response: Token) => void
        error_callback: () => void
      }) => { requestAccessToken: (opts: { prompt: string }) => void }
    }
  }
}
declare global {
  interface Window {
    google?: GoogleIdentity
    bookshelfClientId?: string
  }
}
export type Credentials = {
  clientId: string
  account: string
  email: string
  token: string
  expires: number
}
export function clientId() {
  return window.bookshelfClientId?.trim() || import.meta.env.VITE_GOOGLE_DRIVE_CLIENT_ID?.trim()
}
export function rememberDrive(auth?: Credentials) {
  try {
    sessionStorage.removeItem(key)
    if (auth) sessionStorage.setItem(key, JSON.stringify(auth))
  } catch {
    /* Storage can be disabled. In-memory access still works. */
  }
}
export function resumeDrive(account: string): Credentials | undefined {
  try {
    const auth = JSON.parse(sessionStorage.getItem(key) ?? 'null') as Credentials | null
    if (
      account.startsWith('google:id:') &&
      auth?.account === account &&
      auth.clientId === clientId() &&
      auth.expires > Date.now()
    )
      return auth
  } catch {
    /* Require a new user gesture for authorization. */
  }
  rememberDrive()
}
export function authorize(id: string): Promise<Credentials> {
  return new Promise((resolve, reject) => {
    const cancel = () => reject(new Error('Google connection cancelled or unavailable.'))
    if (!window.google) return cancel()
    window.google.accounts.oauth2
      .initTokenClient({
        client_id: id,
        scope: 'openid email ' + scope,
        include_granted_scopes: false,
        error_callback: cancel,
        callback(response) {
          const { access_token: token, expires_in: ttl } = response
          if (!token || !ttl || !response.scope?.split(' ').includes(scope)) {
            reject(Error('Allow access to Bookshelf app data in Google Drive to continue.'))
            return
          }
          void fetch('https://openidconnect.googleapis.com/v1/userinfo', {
            headers: { Authorization: 'Bearer ' + token },
            signal: AbortSignal.timeout(20000),
            cache: 'no-store',
          })
            .then(async (r) => {
              if (!r.ok) throw Error('Could not verify the Google account.')
              const { sub, email } = await r.json()
              if (typeof sub !== 'string' || !sub || typeof email !== 'string' || !email)
                throw Error('Could not identify your Google account.')
              resolve({
                clientId: id,
                account: 'google:id:' + sub,
                email,
                token,
                expires: Date.now() + (ttl - 60) * 1000,
              })
            })
            .catch(reject)
        },
      })
      .requestAccessToken({ prompt: 'select_account' })
  })
}

export class Drive implements CloudFiles {
  private auth: Credentials
  private signal: AbortSignal
  constructor(auth: Credentials, signal: AbortSignal) {
    this.auth = auth
    this.signal = signal
  }
  private async request(url: string, init: RequestInit = {}) {
    if (this.auth.expires <= Date.now()) throw new ReconnectError()
    const headers = new Headers(init.headers)
    headers.set('Authorization', 'Bearer ' + this.auth.token)
    const result = await fetch(url, {
      ...init,
      headers,
      cache: 'no-store',
      signal: AbortSignal.any([this.signal, AbortSignal.timeout(60000)]),
    })
    if (result.status === 401) throw new ReconnectError()
    if (!result.ok) {
      const reason = (await result.json().catch(() => null))?.error?.errors?.[0]?.reason
      if (
        result.status === 429 ||
        result.status >= 500 ||
        [408, 409, 412].includes(result.status) ||
        ['userRateLimitExceeded', 'rateLimitExceeded'].includes(reason)
      )
        throw new RetryableError('Google Drive is busy. Retrying shortly.')
      throw Error(
        reason === 'storageQuotaExceeded'
          ? 'Google Drive is full. Free up space and sync again.'
          : 'Google Drive request failed (' + result.status + '). Try syncing again.',
      )
    }
    return result
  }
  async find(name: string): Promise<RemoteFile | undefined> {
    const query = new URLSearchParams({
      q:
        "'appDataFolder' in parents and name = '" +
        name.replaceAll('\\', '\\\\').replaceAll("'", "\\'") +
        "' and trashed = false",
      spaces: 'appDataFolder',
      fields: 'nextPageToken,incompleteSearch,files(id,version)',
      pageSize: '100',
    })
    const found: RemoteFile[] = []
    for (;;) {
      const response = await this.request(files + '?' + query)
      const date = response.headers.get('date')
      if (date && Math.abs(Date.parse(date) - Date.now()) > 300000)
        throw Error('Check your device clock before syncing.')
      const data = await response.json()
      if (data.incompleteSearch || !Array.isArray(data.files))
        throw new RetryableError('Incomplete Drive listing. Retrying.')
      found.push(...data.files)
      if (!data.nextPageToken) break
      query.set('pageToken', data.nextPageToken)
    }
    if (found.length > 1 && !name.startsWith('cover-'))
      throw Error(
        'Multiple copies of ' +
          name +
          ' found in Drive. Sync paused to protect your library. Export your local backup.',
      )
    return found[0]
  }
  async read(id: string) {
    return (await this.request(files + '/' + encodeURIComponent(id) + '?alt=media')).blob()
  }
  async put(name: string, blob: Blob, existing?: RemoteFile): Promise<RemoteFile> {
    const path = uploads + (existing ? '/' + encodeURIComponent(existing.id) : '')
    const metadata = existing ? {} : { name, parents: ['appDataFolder'], mimeType: blob.type }
    const method = existing ? 'PATCH' : 'POST'
    let result: Response
    if (blob.size > 5 * 1024 * 1024) {
      const init = await this.request(path + '?uploadType=resumable&fields=id,version', {
        method,
        headers: {
          'Content-Type': 'application/json',
          'X-Upload-Content-Type': blob.type,
          'X-Upload-Content-Length': String(blob.size),
        },
        body: JSON.stringify(metadata),
      })
      const location = init.headers.get('location')
      if (!location || new URL(location).origin !== new URL(uploads).origin)
        throw Error('Invalid Drive upload location.')
      result = await this.request(location, { method: 'PUT', body: blob })
    } else if (existing) {
      result = await this.request(path + '?uploadType=media&fields=id,version', {
        method,
        body: blob,
      })
    } else {
      const boundary = 'bookshelf_' + crypto.randomUUID()
      const body = new Blob(
        [
          '--' +
            boundary +
            '\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n' +
            JSON.stringify(metadata) +
            '\r\n--' +
            boundary +
            '\r\nContent-Type: ' +
            blob.type +
            '\r\n\r\n',
          blob,
          '\r\n--' + boundary + '--\r\n',
        ],
        { type: 'multipart/related; boundary=' + boundary },
      )
      result = await this.request(path + '?uploadType=multipart&fields=id,version', {
        method,
        body,
      })
    }
    const ref = await result.json()
    if (!ref.id || !ref.version) throw new RetryableError('Could not confirm upload. Retrying.')
    return ref
  }
}
