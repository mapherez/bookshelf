import { useEffect, useState } from 'react'
import { authorize, type Drive } from './drive'
import { empty, inventory, now, parseBackup, type Library } from './library'
import { Workspace } from './storage'
import { count, Icon } from './ui'
const clientId = import.meta.env.VITE_GOOGLE_DRIVE_CLIENT_ID?.trim()
const message = (e: unknown) => (e instanceof Error ? e.message : 'Operation failed.')
function download(lib: Library) {
  const blob = new Blob([JSON.stringify(lib)], { type: 'application/json' })
  const link = document.createElement('a')
  link.href = URL.createObjectURL(blob)
  link.download = 'bookshelf-' + now().slice(0, 10) + '.json'
  link.click()
  setTimeout(() => URL.revokeObjectURL(link.href), 30000)
}
type Props = {
  library: Library
  account: string
  drive?: Drive
  switchTo: (d?: Drive) => Promise<void>
  replace: (lib: Library) => Promise<void>
  dirty: (busy: boolean) => void
  manageCovers: () => void
  close: () => void
}
export function Backup({
  library,
  account,
  drive,
  switchTo,
  replace,
  dirty,
  manageCovers,
  close,
}: Props) {
  const [ready, setReady] = useState(!!window.google)
  const [busy, setBusy] = useState(false),
    [info, setInfo] = useState('')
  const guest = account === 'guest'
  useEffect(() => {
    if (!clientId || window.google) return
    const script = document.createElement('script')
    script.src = 'https://accounts.google.com/gsi/client'
    script.onload = () => setReady(true)
    script.onerror = () => setInfo('Google sign-in is unavailable. Check your connection.')
    document.head.append(script)
    return () => script.remove()
  }, [])
  async function run(task: () => Promise<void>) {
    setBusy(true)
    dirty(true)
    setInfo('')
    try {
      await task()
    } catch (e) {
      setInfo(message(e))
    } finally {
      dirty(false)
      setBusy(false)
    }
  }
  async function restore(next: Library, source: string, remote = false) {
    if (
      !confirm(
        `Replace this workspace with ${count(inventory(next.doc).length)} from ${source}? Download a copy first to keep the current version.`,
      )
    )
      return
    next.doc.syncMetadata = {
      ...next.doc.syncMetadata,
      deviceId: library.doc.syncMetadata.deviceId,
      accountProvider: guest ? null : 'google',
      accountId: guest ? null : account.slice(7),
      pendingChanges: remote ? 0 : 1,
      syncStatus: remote ? 'idle' : 'pending',
      lastSuccessfulSyncAt: remote ? now() : null,
    }
    await replace(next)
    close()
  }
  return (
    <div className="backup">
      <fieldset disabled={busy}>
        <h3>On this device</h3>
        <p>
          {guest ? 'Guest library' : account.slice(7)} · {count(inventory(library.doc).length)}
        </p>
        {library.sample && (
          <p>This workspace started with sample books. Export your changes before starting over.</p>
        )}
        <button className="secondary" onClick={manageCovers}>
          <Icon name="HardDrive" />
          Manage covers
        </button>
        <button className="secondary" onClick={() => download(library)}>
          <Icon name="Download" />
          Export backup
        </button>
        <label className="secondary">
          <Icon name="Upload" />
          Import backup
          <input
            type="file"
            accept=".json,application/json"
            onChange={(e) => {
              const file = e.target.files?.[0]
              e.target.value = ''
              if (file)
                void run(async () => restore(parseBackup(JSON.parse(await file.text())), file.name))
            }}
          />
        </label>
        {library.sample && (
          <button
            className="secondary"
            onClick={() =>
              run(async () => {
                if (
                  !confirm(
                    'Clear this sample library, including changes you made? Export a backup first to keep a copy.',
                  )
                )
                  return
                const clean = empty()
                clean.settings = library.settings
                await replace(clean)
                close()
              })
            }
          >
            Start with an empty library
          </button>
        )}
        <h3>Google Drive</h3>
        <p>
          {guest
            ? 'Connect to a separate library. Your guest books stay on this device.'
            : 'Backups are manual. Restoring replaces this account’s local library.'}
        </p>
        {!drive &&
          (clientId ? (
            <button
              className="solid"
              disabled={!ready}
              onClick={() => run(async () => switchTo(await authorize(clientId)))}
            >
              <Icon name="Cloud" />
              {guest ? 'Connect Google Drive' : 'Reconnect to Google Drive'}
            </button>
          ) : (
            <p>Google Drive is not configured for this installation.</p>
          ))}
        {drive && (
          <>
            <button
              className="secondary"
              onClick={() =>
                run(async () => {
                  const copy = structuredClone(library)
                  Object.assign(copy.doc.syncMetadata, {
                    pendingChanges: 0,
                    syncStatus: 'idle',
                    lastSuccessfulSyncAt: now(),
                    accountId: drive.email,
                    accountProvider: 'google',
                  })
                  if (
                    await drive.backup(copy, () =>
                      confirm('Replace the current Bookshelf backup on Google Drive?'),
                    )
                  ) {
                    await replace(copy)
                    setInfo('Backup saved to Google Drive.')
                  }
                })
              }
            >
              Back up to Drive
            </button>
            <button
              className="secondary"
              onClick={() =>
                run(async () => {
                  const { lib, fallback } = await drive.restore()
                  await restore(lib, fallback ? 'the previous Drive backup' : 'Google Drive', true)
                })
              }
            >
              Restore from Drive
            </button>
            <button
              className="secondary"
              onClick={() =>
                run(async () => restore(await new Workspace('guest').read(), 'your guest library'))
              }
            >
              Copy guest library here
            </button>
          </>
        )}
        {!guest && (
          <button className="secondary" onClick={() => run(() => switchTo())}>
            Disconnect and return to guest
          </button>
        )}
      </fieldset>
      <p role="status">{busy ? 'Working…' : info}</p>
    </div>
  )
}
