import { useEffect, useRef, useState } from 'react'
import { activeAccount, rememberAccount, Workspace } from './storage'
import { now, type Library } from './library'
import type { Drive } from './drive'
type Session = { store: Workspace; library: Library; drive?: Drive }
export function useLibrary() {
  const [session, setSession] = useState<Session>()
  const [error, setError] = useState('')
  const pending = useRef(false)
  useEffect(() => {
    let alive = true
    async function load() {
      const store = new Workspace(await activeAccount())
      const library = await store.read()
      if (alive) setSession({ store, library })
    }
    load().catch((e) => {
      if (alive) setError(String(e))
    })
    return () => {
      alive = false
    }
  }, [])
  async function switchTo(drive?: Drive) {
    const key = drive ? 'google:' + drive.email : 'guest'
    const store = new Workspace(key)
    const library = await store.read()
    await rememberAccount(key)
    setSession({ store, drive, library })
  }
  async function replace(library: Library) {
    if (!session || pending.current) throw Error('A save is still in progress. Try again.')
    pending.current = true
    try {
      await session.store.write(library)
      setSession({ ...session, library })
    } finally {
      pending.current = false
    }
  }
  async function change(edit: (lib: Library) => void, content = true) {
    if (!session) return false
    try {
      const { library } = session
      const next = {
        ...library,
        settings: { ...library.settings },
        doc: content ? structuredClone(library.doc) : library.doc,
        images: { ...library.images },
      }
      edit(next)
      if (content) {
        const meta = next.doc.syncMetadata
        meta.lastLocalChangeAt = now()
        meta.pendingChanges++
        meta.syncStatus = 'pending'
      }
      await replace(next)
      return true
    } catch (e) {
      setError('Changes were not saved. ' + (e instanceof Error ? e.message : String(e)))
      return false
    }
  }
  return { session, error, setError, switchTo, change, replace }
}
