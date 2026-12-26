// Scheduling and retry logic is independent of React, Drive and the library schema.
export class RetryableError extends Error {}
export class ReconnectError extends Error {
  constructor() {
    super('Reconnect Google Drive to resume syncing. Your changes are saved on this device.')
  }
}
export type Progress = {
  phase: 'idle' | 'syncing' | 'error' | 'offline' | 'reauthorize'
  message?: string
}

export interface RemoteFile {
  id: string
  version: string
}
export interface CloudFiles {
  find(name: string): Promise<RemoteFile | undefined>
  read(fileId: string): Promise<Blob>
  put(name: string, blob: Blob, existing?: RemoteFile): Promise<RemoteFile>
}
export const timing = { idle: 5000, batch: 30000, resume: 300000, retry: 15000 }

type Options = {
  run: () => Promise<void>
  update: (progress: Progress) => void
  enabled: () => boolean
  online: () => boolean
}
export class SyncEngine {
  private timer?: ReturnType<typeof setTimeout>
  private active?: Promise<void>
  private disposed = false
  private lastCheck = 0
  private pendingSince?: number
  private failures = 0
  private options: Options
  constructor(options: Options) {
    this.options = options
  }
  private schedule(ms: number) {
    clearTimeout(this.timer)
    if (this.disposed || !this.options.enabled()) return
    this.timer = setTimeout(
      () => {
        void this.sync()
      },
      Math.max(0, ms),
    )
  }
  changed() {
    this.pendingSince ??= Date.now()
    this.schedule(Math.min(timing.idle, this.pendingSince + timing.batch - Date.now()))
  }
  resume(force = false) {
    if (force || Date.now() - this.lastCheck >= timing.resume) void this.sync()
  }
  stop() {
    this.disposed = true
    clearTimeout(this.timer)
  }
  async sync(manual = false) {
    if (this.disposed || (!manual && !this.options.enabled())) return
    if (this.active) return this.active
    clearTimeout(this.timer)
    if (!this.options.online()) {
      this.options.update({ phase: 'offline' })
      return
    }
    this.pendingSince = undefined
    this.options.update({ phase: 'syncing' })
    this.active = this.options
      .run()
      .then(() => {
        this.failures = 0
        this.lastCheck = Date.now()
        if (!this.disposed) this.options.update({ phase: 'idle' })
      })
      .catch((e: unknown) => {
        if (this.disposed) return
        const transient =
          e instanceof RetryableError ||
          e instanceof TypeError ||
          (e instanceof DOMException && e.name === 'TimeoutError')
        this.options.update({
          phase:
            e instanceof ReconnectError
              ? 'reauthorize'
              : this.options.online()
                ? 'error'
                : 'offline',
          message: e instanceof Error ? e.message : 'Could not sync.',
        })
        if (transient)
          this.schedule(Math.min(timing.resume, timing.retry * 2 ** Math.min(this.failures++, 5)))
      })
      .finally(() => {
        this.active = undefined
        if (this.pendingSince !== undefined) this.changed()
      })
    await this.active
  }
}
