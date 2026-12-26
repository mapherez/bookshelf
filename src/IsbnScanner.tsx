import { useEffect, useEffectEvent, useRef, useState } from 'react'

type Props = { scanned: (isbn: string) => void; cancel: (message?: string) => void }

export function IsbnScanner({ scanned, cancel }: Props) {
  const preview = useRef<HTMLVideoElement>(null)
  const [hint, setHint] = useState('Starting camera…')
  const finish = useEffectEvent(scanned)
  const dismiss = useEffectEvent(cancel)
  useEffect(() => {
    const video = preview.current!
    let stream: MediaStream | undefined
    let timer: number | undefined
    let closed = false
    function stop() {
      closed = true
      window.clearTimeout(timer)
      stream?.getTracks().forEach((track) => track.stop())
      video.srcObject = null
    }
    function exit(reason?: string) {
      if (closed) return
      stop()
      dismiss(reason)
    }
    function hide() {
      if (document.hidden) exit()
    }
    async function start() {
      if (!window.isSecureContext) return exit('Open Bookshelf over HTTPS to scan a barcode.')
      if (!navigator.mediaDevices?.getUserMedia)
        return exit('No camera available. Enter the ISBN instead.')
      stream = await navigator.mediaDevices.getUserMedia({
        video: {
          facingMode: { ideal: 'environment' },
          width: { ideal: 1280 },
          height: { ideal: 720 },
        },
        audio: false,
      })
      // Permission may arrive after the user has left the drawer.
      if (closed) return stop()
      stream
        .getVideoTracks()[0]
        ?.addEventListener('ended', () => exit('Camera disconnected. Try scanning again.'))
      video.srcObject = stream
      const [, { createReader }] = await Promise.all([video.play(), import('./barcode')])
      if (closed) return
      const read = createReader()
      setHint('Fit the full barcode inside the frame and hold still.')
      function scan() {
        if (closed) return
        let code
        try {
          code = read(video)
        } catch {
          return exit('Could not read the camera. Enter the ISBN instead.')
        }
        if (code) {
          if (/^(978\d|979[1-9])\d{9}$/.test(code)) {
            stop()
            finish(code)
            return
          }
          setHint('This barcode is not an ISBN. Look for one starting with 978 or 979.')
        }
        timer = window.setTimeout(scan, 180)
      }
      scan()
    }
    document.addEventListener('visibilitychange', hide)
    void start().catch((e: unknown) => {
      exit(
        e instanceof DOMException && e.name === 'NotAllowedError'
          ? 'Camera access is blocked. Allow it in your browser settings or enter the ISBN.'
          : 'Could not start the scanner. Try again or enter the ISBN.',
      )
    })
    return () => {
      document.removeEventListener('visibilitychange', hide)
      stop()
    }
  }, [])

  return (
    <div className="addPane">
      <div className="scanner">
        <video ref={preview} muted playsInline autoPlay aria-label="ISBN camera preview" />
      </div>
      <p className="lookupHint" role="status">
        {hint}
      </p>
      <button className="secondary" onClick={() => cancel()}>
        Cancel scan
      </button>
    </div>
  )
}
