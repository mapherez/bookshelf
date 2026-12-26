import { useEffect, useRef, useState } from 'react'
import { activeAccount, rememberAccount, Workspace } from './storage'
import { now, type Library } from './library'
import { Drive, rememberDrive, resumeDrive, type Credentials } from './drive'
import { SyncEngine, RetryableError, type Progress } from './sync/engine'
import { reconcile, downloadCovers } from './sync/librarySync'

type Session = { store: Workspace; library: Library; auth?: Credentials; connectedNow?: boolean }
export function useLibrary() {
  const [session, setSession] = useState<Session>()
  const [error, setError] = useState('')
  const [progress, setProgress] = useState<Progress>({ phase: 'idle' })
  const saved = useRef<Session | undefined>(undefined)
  const engine = useRef<SyncEngine | undefined>(undefined)
  const queue = useRef(Promise.resolve())
  const [online, setOnline] = useState(navigator.onLine)
  function show(next: Session) {
    saved.current = next
    setSession(next)
  }
  useEffect(() => {
    let alive = true
    async function load() {
      const store = new Workspace(await activeAccount())
      const library = await store.read()
      if (alive) show({ store, library, auth: resumeDrive(store.account) })
    }
    const network = () => setOnline(navigator.onLine)
    window.addEventListener('online', network)
    window.addEventListener('offline', network)
    void load().catch((e) => {
      if (alive) setError(String(e))
    })
    return () => {
      alive = false
      window.removeEventListener('online', network)
      window.removeEventListener('offline', network)
    }
  }, [])
  // Serialize only short local transactions. No network request holds the lock.
  function commit(store: Workspace, update: (value: Library) => Library) {
    const job = queue.current.then(async () => {
      const active = saved.current
      if (active?.store !== store) throw Error('Library changed. Try again.')
      const library = update(active.library)
      await store.write(library)
      if (saved.current?.store === store) show({ ...active, library })
    })
    queue.current = job.catch(() => {})
    return job
  }
  async function switchTo(auth?: Credentials) {
    const account = auth?.account ?? 'guest'
    if (
      auth &&
      session?.store.account.startsWith('google:id:') &&
      session.store.account !== account
    )
      throw Error('This is a different Google account. Disconnect before switching accounts.')
    const store = new Workspace(account)
    await queue.current
    const library = await store.read()
    if (auth) {
      Object.assign(library.doc.syncMetadata, {
        accountId: account.slice('google:id:'.length),
        email: auth.email,
        accountProvider: 'google',
      })
    }
    await rememberAccount(account)
    rememberDrive(auth)
    setProgress({ phase: 'idle' })
    show({ store, library, auth, connectedNow: !!auth })
  }
  const store = session?.store,
    auth = session?.auth,
    auto = session?.library.settings.autoSync !== false
  useEffect(() => {
    if (!auth || !store) return
    const controller = new AbortController()
    const files = new Drive(auth, controller.signal)
    const scheduler = new SyncEngine({
      enabled: () => auto,
      online: () => navigator.onLine,
      update: (state) => {
        if (state.phase === 'reauthorize') rememberDrive()
        setProgress(state)
      },
      run: async () => {
        const local = saved.current!.library
        const current = () =>
          !controller.signal.aborted &&
          saved.current?.store === store &&
          saved.current.library.doc === local.doc
        const snapshot = await reconcile(files, local, current)
        const merged = {
          ...local.doc,
          libraryData: snapshot.libraryData,
          syncMetadata: {
            ...local.doc.syncMetadata,
            lastSuccessfulSyncAt: now(),
            pendingChanges: 0,
            syncStatus: 'idle',
          },
        }
        await commit(store, (latest) => {
          if (!current()) throw new RetryableError('Library edited during sync. Checking again.')
          return { ...latest, doc: merged }
        })
        for await (const batch of downloadCovers(
          files,
          snapshot,
          local.images,
          local.settings.selected,
        )) {
          if (controller.signal.aborted) return
          await commit(store, (latest) => {
            if (latest.doc !== merged)
              throw new RetryableError('Library edited. Resuming cover downloads.')
            return { ...latest, images: { ...latest.images, ...batch } }
          })
        }
      },
    })
    engine.current = scheduler
    const reconnect = () => scheduler.resume(true)
    const visible = () => {
      if (document.visibilityState === 'visible') scheduler.resume()
    }
    window.addEventListener('online', reconnect)
    document.addEventListener('visibilitychange', visible)
    window.addEventListener('focus', visible)
    window.addEventListener('pageshow', visible)
    if (auto) scheduler.resume(true)
    else setProgress({ phase: 'idle' })
    return () => {
      scheduler.stop()
      controller.abort()
      engine.current = undefined
      window.removeEventListener('online', reconnect)
      document.removeEventListener('visibilitychange', visible)
      window.removeEventListener('focus', visible)
      window.removeEventListener('pageshow', visible)
    }
  }, [store, auth, auto])

  async function replace(library: Library) {
    if (!session) throw Error('Library unavailable.')
    await commit(session.store, (latest) => {
      if (latest !== session.library)
        throw Error('Library changed. Check your library and try again.')
      return library
    })
    engine.current?.changed()
  }
  async function change(edit: (lib: Library) => void, content = true) {
    if (!session) return false
    try {
      await commit(session.store, (library) => {
        const next = {
          ...library,
          settings: { ...library.settings },
          doc: content ? structuredClone(library.doc) : library.doc,
          images: content ? { ...library.images } : library.images,
        }
        edit(next)
        if (content) {
          const meta = next.doc.syncMetadata
          meta.lastLocalChangeAt = now()
          meta.pendingChanges++
          meta.syncStatus = 'pending'
        }
        return next
      })
      if (content) engine.current?.changed()
      return true
    } catch (e) {
      setError('Changes were not saved. ' + (e instanceof Error ? e.message : String(e)))
      return false
    }
  }
  const pending = session?.library.doc.syncMetadata.pendingChanges ?? 0
  const reconnect = !auth || progress.phase === 'reauthorize'
  const state = !online
    ? 'Offline'
    : reconnect
      ? 'Reconnect Google Drive'
      : progress.phase === 'syncing'
        ? 'Syncing…'
        : progress.phase === 'error'
          ? 'Sync error'
          : pending
            ? 'Changes pending'
            : !auto
              ? 'Auto-sync off'
              : session?.library.doc.syncMetadata.lastSuccessfulSyncAt
                ? 'Synced'
                : 'Ready to sync'
  const sync = {
    state,
    progress,
    reconnect,
    online,
    auto,
    now: () => engine.current?.sync(true),
    toggle: () =>
      change((next) => {
        next.settings.autoSync = !auto
      }, false),
  }
  return { session, error, setError, switchTo, change, replace, sync }
}
