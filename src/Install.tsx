import { useEffect, useState } from 'react'
import { Icon } from './ui'
type InstallEvent = Event & { prompt: () => Promise<unknown> }
let offer: InstallEvent | undefined
window.addEventListener('beforeinstallprompt', (e) => {
  e.preventDefault()
  offer = e as InstallEvent
  window.dispatchEvent(new Event('bookshelf-install'))
})
window.addEventListener('appinstalled', () => {
  offer = undefined
})

export function Install() {
  const [available, setAvailable] = useState(!!offer)
  const [installed, setInstalled] = useState(
    matchMedia('(display-mode: standalone)').matches ||
      (navigator as Navigator & { standalone?: boolean }).standalone,
  )
  useEffect(() => {
    const ready = () => setAvailable(true)
    const done = () => setInstalled(true)
    window.addEventListener('bookshelf-install', ready)
    window.addEventListener('appinstalled', done)
    return () => {
      window.removeEventListener('bookshelf-install', ready)
      window.removeEventListener('appinstalled', done)
    }
  }, [])
  if (installed) return null
  return (
    <section className="installApp">
      <img alt="" src="/apple-touch-icon.png" width="46" height="46" />
      <div>
        <h3>Install Bookshelf</h3>
        {available ? (
          <button
            className="manual"
            onClick={async () => {
              const pending = offer
              offer = undefined
              setAvailable(false)
              await pending?.prompt().catch(() => {})
            }}
          >
            <Icon name="Download" />
            Install app
          </button>
        ) : (
          <p>
            On iPhone or iPad, use Share → Add to Home Screen in Safari. On Android, open the
            browser menu and choose Install app or Add to Home screen.
          </p>
        )}
      </div>
    </section>
  )
}
