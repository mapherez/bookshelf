import { useEffect, useState } from 'react'
import { authorize, clientId, Drive, type Credentials } from './drive'
import { empty, inventory, now, parseBackup, type Library } from './library'
import { Workspace } from './storage'
import { count, Icon } from './ui'
import { mergeLibrary, restoreLibrary } from './sync/merge'
import { previousBackup } from './sync/librarySync'
import type { useLibrary } from './useLibrary'
import { Install } from './Install'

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
  auth?: Credentials
  sync: ReturnType<typeof useLibrary>['sync']
  switchTo: (d?: Credentials) => Promise<void>
  replace: (lib: Library) => Promise<void>
  dirty: (busy: boolean) => void
  manageCovers: () => void
  close: () => void
}
export function Backup({
  library,
  account,
  auth,
  sync,
  switchTo,
  replace,
  dirty,
  manageCovers,
  close,
}: Props) {
  const id = clientId()
  const [ready, setReady] = useState(!!window.google)
  const [busy, setBusy] = useState(false),
    [info, setInfo] = useState('')
  const guest = account === 'guest'
  const { syncMetadata: meta } = library.doc
  const working = sync.progress.phase === 'syncing'
  useEffect(() => {
    if (!id || window.google || !sync.reconnect || !sync.online) return
    const script = document.createElement('script')
    script.src = 'https://accounts.google.com/gsi/client'
    script.onload = () => setReady(true)
    script.onerror = () => setInfo('Google sign-in is unavailable. Check your connection.')
    document.head.append(script)
    return () => script.remove()
  }, [id, sync.reconnect, sync.online])
  async function run(task: () => Promise<unknown>) {
    setBusy(true)
    dirty(true)
    setInfo('')
    try {
      await task()
    } catch (e) {
      setInfo(e instanceof Error ? e.message : 'Operation failed.')
    } finally {
      dirty(false)
      setBusy(false)
    }
  }
  async function restore(next: Library, source: string, merge = false) {
    const total = count(inventory(next.doc).length)
    if (merge && !inventory(next.doc).length) throw Error('The guest library is empty.')
    if (
      !confirm(
        merge
          ? 'Combine ' +
              total +
              ' from your guest library with this account? The most recent edit wins for matching items. The guest copy stays on this device.'
          : 'Replace this library with ' +
              total +
              ' from ' +
              source +
              '? Export a backup first to keep a copy.' +
              (guest ? '' : ' This change will sync to your other devices.'),
      )
    )
      return
    const data = guest
      ? next.doc.libraryData
      : merge
        ? mergeLibrary(library.doc.libraryData, next.doc.libraryData)
        : restoreLibrary(library.doc, next.doc.libraryData)
    await replace({
      doc: {
        ...library.doc,
        libraryData: data,
        syncMetadata: {
          ...meta,
          lastLocalChangeAt: now(),
          pendingChanges: meta.pendingChanges + 1,
          syncStatus: 'pending',
        },
      },
      settings: guest ? next.settings : library.settings,
      images: merge ? { ...next.images, ...library.images } : next.images,
    })
    close()
  }
  return (
    <div className="backup">
      <fieldset disabled={busy}>
        <h3>On this device</h3>
        <p>
          {guest
            ? 'Guest library'
            : (auth?.email ??
              meta.email ??
              (account.startsWith('google:id:') ? 'Google library' : account.slice(7)))}{' '}
          · {count(inventory(library.doc).length)}
        </p>
        <button className="secondary" onClick={manageCovers}>
          <Icon name="HardDrive" />
          Manage covers
        </button>
        <button className="secondary" disabled={working} onClick={() => download(library)}>
          <Icon name="Download" />
          Export backup
        </button>
        <label className="secondary">
          <Icon name="Upload" />
          Import backup
          <input
            type="file"
            disabled={working}
            accept=".json,application/json"
            onChange={(e) => {
              const file = e.target.files?.[0]
              e.target.value = ''
              if (file)
                void run(async () => restore(parseBackup(JSON.parse(await file.text())), file.name))
            }}
          />
        </label>
        {library.sample && guest && (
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
                const fresh = empty()
                fresh.settings = library.settings
                await replace(fresh)
                close()
              })
            }
          >
            Start with an empty library
          </button>
        )}
        <h3>Google Drive</h3>
        {guest ? (
          <p>
            Sync your books and covers with your private Google Drive app data. Guest books stay on
            this device unless you choose to merge them after connecting.
          </p>
        ) : (
          <>
            <div className="syncCard" role="status">
              <strong>
                <Icon name="Cloud" />
                {sync.state}
              </strong>
              <p>
                Last sync ·{' '}
                {meta.lastSuccessfulSyncAt
                  ? new Date(meta.lastSuccessfulSyncAt).toLocaleString('en-GB')
                  : 'Never'}
              </p>
              {meta.pendingChanges > 0 && <p>Pending changes · {meta.pendingChanges}</p>}
              {sync.progress.message && <p>{sync.progress.message}</p>}
            </div>
            <label className="syncToggle">
              Sync automatically
              <input type="checkbox" checked={sync.auto} onChange={() => void sync.toggle()} />
            </label>
          </>
        )}
        {sync.reconnect ? (
          id ? (
            <button
              className="solid"
              disabled={!ready || !sync.online}
              onClick={() => run(async () => switchTo(await authorize(id)))}
            >
              <Icon name="Cloud" />
              {guest ? 'Connect Google Drive' : 'Reconnect to Google Drive'}
            </button>
          ) : (
            <p>Google Drive is not configured for this installation.</p>
          )
        ) : (
          <>
            <button
              className="solid"
              disabled={working || !sync.online}
              onClick={() => run(async () => sync.now())}
            >
              <Icon name="Cloud" />
              Sync now
            </button>
            <button
              className="secondary"
              disabled={working}
              onClick={() =>
                run(async () => restore(await new Workspace('guest').read(), 'guest', true))
              }
            >
              Merge guest library
            </button>
            <button
              className="secondary"
              disabled={working || !sync.online}
              onClick={() =>
                run(async () => {
                  const previous = await previousBackup(
                    new Drive(auth!, AbortSignal.timeout(300000)),
                  )
                  await restore(
                    {
                      ...library,
                      doc: { ...library.doc, libraryData: previous.libraryData },
                      images: previous.images,
                    },
                    'the previous Drive backup',
                  )
                })
              }
            >
              Restore previous Drive backup
            </button>
          </>
        )}
        {!guest && (
          <button
            className="secondary"
            onClick={() =>
              run(async () => {
                if (
                  meta.pendingChanges &&
                  !confirm(
                    'Pending changes will remain in this account on this device. Disconnect anyway?',
                  )
                )
                  return
                await switchTo()
              })
            }
          >
            Disconnect and return to guest
          </button>
        )}
        {info && <p role="alert">{info}</p>}
        <Install />
      </fieldset>
    </div>
  )
}
