import { useEffect, useRef, useState } from 'react'
import { active, now, uid, type Book, type Bookcase, type Located, type Status } from './library'
import { decodeCover, fetchCover } from './coverImport'
import { IsbnScanner } from './IsbnScanner'
import { Cover, Icon, StatusField, Backdrop, poster } from './ui'

export function Profile({ book: b }: { book: Book }) {
  return (
    <div className="profile">
      <h2>{b.title}</h2>
      <p>{b.author}</p>
      {b.isbn && (
        <span className="code">
          <Icon name="Barcode" />
          ISBN {b.isbn}
        </span>
      )}
    </div>
  )
}
function Location({
  name,
  number,
  index,
  size,
}: {
  name: string
  number: number
  index: number
  size: number
}) {
  return (
    <div className="location">
      <div className="miniShelf" aria-hidden>
        {Array.from({ length: size }, (_, i) => (
          <i
            key={i}
            style={{ height: i === index ? 30 : [23, 19, 25, 27, 22, 18][i % 6] }}
            className={index === i ? 'here' : ''}
          />
        ))}
      </div>
      <div>
        <b>
          {name} · Shelf {number}
        </b>
        <span>
          Position {index + 1} of {size}
        </span>
      </div>
    </div>
  )
}
export function Details({
  item,
  status,
  action,
}: {
  item: Located
  status: (s: Status) => void
  action: (kind: 'edit' | 'move' | 'delete' | 'locate') => void
}) {
  const { book: b, room, number, index, shelf } = item
  return (
    <div className="detail">
      <div className="artwell" style={poster(b)}>
        <Backdrop book={b} />
        <div className="angled">
          <Cover book={b} />
        </div>
      </div>
      <Profile book={b} />
      <div className="readingState">
        <span>Reading status</span>
        <StatusField title={b.title} status={b.status} onChange={status} />
      </div>
      <div className="loc">
        <span className="caption">Location</span>
        <Location
          name={room.name}
          number={number}
          index={index}
          size={active(shelf.books).length}
        />
      </div>
      {b.notes && (
        <div className="notes">
          <span className="caption">Notes</span>
          <p>{b.notes}</p>
        </div>
      )}
      <div className="actions">
        <button className="solid" onClick={() => action('locate')}>
          <Icon name="MapPin" />
          Show on shelf
        </button>
        <button className="secondary" onClick={() => action('move')}>
          <Icon name="ArrowRightLeft" />
          Move
        </button>
      </div>
      <div className="modify">
        <button onClick={() => action('edit')}>
          <Icon name="Pencil" />
          Edit book
        </button>
        <button className="danger" onClick={() => action('delete')}>
          <Icon name="Trash2" />
          Delete book
        </button>
      </div>
    </div>
  )
}
export type Suggestion = Pick<Book, 'title' | 'author' | 'isbn'> & { image?: string }
export function Lookup({ choose }: { choose: (s: Suggestion) => void }) {
  const [scanning, setScanning] = useState(false)
  const [q, setQ] = useState(''),
    [busy, setBusy] = useState(false),
    [error, setError] = useState('')
  const controller = useRef<AbortController | null>(null)
  useEffect(() => () => controller.current?.abort(), [])
  const isbn = q.replace(/[-\s]/g, '').toUpperCase(),
    isISBN = /^(\d{9}[\dX]|\d{13})$/.test(isbn)
  function manual() {
    choose({ title: isISBN ? '' : q.trim(), author: '', isbn: isISBN ? isbn : '' })
  }
  async function lookup(isbn: string) {
    controller.current?.abort()
    const abort = new AbortController()
    controller.current = abort
    const signal = AbortSignal.any([abort.signal, AbortSignal.timeout(12000)])
    setBusy(true)
    setError('')
    try {
      const r = await fetch(
        'https://openlibrary.org/search.json?q=isbn:' + isbn + '&limit=1&fields=title,author_name',
        { signal },
      )
      if (!r.ok) throw Error()
      const doc = (await r.json()).docs?.[0]
      if (!doc?.title) {
        setError('No match for this ISBN. Enter the details manually.')
        return
      }
      let image: string | undefined
      try {
        const cover = await fetchCover(
          'https://covers.openlibrary.org/b/isbn/' + isbn + '-L.jpg?default=false',
          signal,
        )
        image = await decodeCover(cover)
      } catch {
        /* A cover is optional. */
      }
      if (!abort.signal.aborted)
        choose({ title: doc.title, author: doc.author_name?.join(', ') || '', isbn, image })
    } catch {
      if (!abort.signal.aborted)
        setError('Open Library is unavailable. Try again or enter the details manually.')
    } finally {
      if (!abort.signal.aborted) setBusy(false)
    }
  }
  if (scanning)
    return (
      <IsbnScanner
        cancel={(message) => {
          setScanning(false)
          setError(message ?? '')
        }}
        scanned={(code) => {
          setScanning(false)
          setQ(code)
          if (navigator.onLine) void lookup(code)
          else setError('ISBN scanned. Enter the details manually or look it up when online.')
        }}
      />
    )
  return (
    <div className="addPane">
      <label className="find">
        <Icon name="Search" />
        <input
          aria-label="Look up a book"
          placeholder="Book title or ISBN"
          autoFocus={!matchMedia('(pointer: coarse)').matches && !isISBN && !error}
          value={q}
          onChange={(e) => {
            controller.current?.abort()
            setBusy(false)
            setError('')
            setQ(e.target.value)
          }}
          onKeyDown={(e) => {
            if (e.key === 'Enter') {
              if (isISBN) void lookup(isbn)
              else manual()
            }
          }}
        />
      </label>
      {isISBN && (
        <button disabled={busy} className="solid" onClick={() => void lookup(isbn)}>
          {busy ? 'Searching…' : 'Look up ISBN on Open Library'}
        </button>
      )}
      {error && <p role="alert">{error}</p>}
      {!isISBN && (
        <p className="lookupHint">
          Scan a barcode or enter an ISBN to find book details and a cover on Open Library.
        </p>
      )}
      <button
        className={isISBN ? 'secondary' : 'solid'}
        disabled={busy}
        onClick={() => setScanning(true)}
      >
        <Icon name="Barcode" />
        Scan barcode
      </button>
      <button className="secondary" onClick={manual}>
        <Icon name="Pencil" />
        Enter manually
      </button>
    </div>
  )
}
type Props = {
  item?: Located
  initial?: Suggestion
  rooms: Bookcase[]
  room: Bookcase
  target?: string
  moving: boolean
  cancel: () => void
  save: (book: Book, shelf: string, index: number, image?: string) => void
}
export function BookEditor({ item, initial, rooms, room, target, moving, cancel, save }: Props) {
  const original = item?.book
  const [b, set] = useState<Book>(
    () =>
      original ?? {
        title: initial?.title ?? '',
        author: initial?.author ?? '',
        isbn: initial?.isbn,
        id: uid(),
        position: 0,
        updatedAt: now(),
        status: 'To Read',
      },
  )
  const [image, setImage] = useState(initial?.image),
    [error, setError] = useState(''),
    [busy, setBusy] = useState(false)
  const [r, setRoom] = useState(item?.room.id ?? room.id)
  const selected = rooms.find((x) => x.id === r) ?? rooms[0],
    shelves = active(selected.shelves)
  const [s, setShelf] = useState(item?.shelf.id ?? target ?? shelves[0].id)
  const shelf = shelves.find((x) => x.id === s) ?? shelves[0]
  const size = active(shelf.books).filter((x) => x.id !== b.id).length
  const [n, setN] = useState(item?.index ?? size)
  const index = Math.min(n, size)
  const [url, setUrl] = useState('')
  const [showUrl, setShowUrl] = useState(false)
  const [coverError, setCoverError] = useState('')
  const controller = useRef<AbortController | null>(null)
  useEffect(() => () => controller.current?.abort(), [])
  async function importCover(file?: File) {
    if (busy) return
    const abort = new AbortController()
    controller.current = abort
    setBusy(true)
    setCoverError('')
    try {
      const blob =
        file ?? (await fetchCover(url, AbortSignal.any([abort.signal, AbortSignal.timeout(15000)])))
      const data = await decodeCover(blob)
      if (abort.signal.aborted) return
      setImage(data)
      setShowUrl(false)
      setUrl('')
    } catch (e) {
      if (!abort.signal.aborted)
        setCoverError(
          e instanceof TypeError || e instanceof DOMException
            ? 'Could not load this image. Check your connection or try a different site. Some sites block direct imports.'
            : e instanceof Error
              ? e.message
              : 'Could not open this image.',
        )
    } finally {
      if (!abort.signal.aborted) setBusy(false)
    }
  }
  const pendingUrl = showUrl && !!url.trim()
  return (
    <form
      className="editor"
      onSubmit={(e) => {
        e.preventDefault()
        if (busy) return
        if (pendingUrl) {
          void importCover()
          return
        }
        if (!moving && (!b.title.trim() || !b.author.trim())) {
          setError('Enter the title and author.')
          return
        }
        save(
          moving
            ? b
            : {
                ...b,
                title: b.title.trim(),
                author: b.author.trim(),
                isbn: b.isbn?.trim(),
                notes: b.notes?.trim(),
              },
          shelf.id,
          index,
          image,
        )
      }}
    >
      {moving ? (
        <div className="chosenBook">
          <Cover book={b} />
          <Profile book={b} />
        </div>
      ) : (
        <>
          <div className="upload">
            {image ? (
              <img className="cover" src={image} alt="Selected cover" />
            ) : (
              <Cover book={b} />
            )}
            <div>
              <label className="secondary">
                <Icon name="ImagePlus" />
                Choose cover
                <input
                  type="file"
                  accept="image/png,image/jpeg,image/gif,image/webp,image/avif"
                  disabled={busy}
                  onChange={(e) => {
                    const file = e.target.files?.[0]
                    e.target.value = ''
                    if (file) void importCover(file)
                  }}
                />
              </label>
              <button
                type="button"
                className="secondary"
                aria-expanded={showUrl}
                disabled={busy}
                onClick={() => {
                  setShowUrl(!showUrl)
                  setCoverError('')
                }}
              >
                <Icon name="Link2" />
                {showUrl ? 'Cancel URL' : 'Import from URL'}
              </button>
              {(image || b.coverAssetId) && (
                <button
                  type="button"
                  className="manual"
                  disabled={busy}
                  onClick={() => {
                    setCoverError('')
                    setImage(undefined)
                    set({ ...b, coverAssetId: null })
                  }}
                >
                  Remove cover
                </button>
              )}
            </div>
          </div>
          {showUrl && (
            <div className="coverUrl">
              <label className="field">
                Cover URL
                <input
                  autoFocus
                  type="url"
                  inputMode="url"
                  placeholder="https://example.com/cover.jpg"
                  autoComplete="off"
                  disabled={busy}
                  value={url}
                  onChange={(e) => {
                    setUrl(e.target.value)
                    setCoverError('')
                  }}
                  onKeyDown={(e) => {
                    if (e.key === 'Enter') {
                      e.preventDefault()
                      if (pendingUrl) void importCover()
                    }
                  }}
                />
              </label>
              <p>
                Use a direct image link up to 10 MB. Saving the book keeps a local copy for offline
                use.
              </p>
              <button
                type="button"
                className="secondary"
                disabled={!pendingUrl || busy}
                onClick={() => importCover()}
              >
                {busy ? 'Importing…' : 'Import cover'}
              </button>
            </div>
          )}
          {coverError && <p role="alert">{coverError}</p>}
          <div className="manualEntry">
            {(['title', 'author', 'isbn'] as const).map((key) => (
              <label key={key} className="field">
                {key === 'isbn' ? 'ISBN (optional)' : key === 'title' ? 'Title' : 'Author'}
                <input
                  value={b[key] ?? ''}
                  required={key !== 'isbn'}
                  onChange={(e) => set({ ...b, [key]: e.target.value })}
                />
              </label>
            ))}
          </div>
        </>
      )}
      <div className="twoFields">
        <label className="field">
          Bookcase
          <select
            value={selected.id}
            onChange={(e) => {
              setRoom(e.target.value)
              setShelf('')
              setN(Infinity)
            }}
          >
            {rooms.map((x) => (
              <option key={x.id} value={x.id}>
                {x.name}
              </option>
            ))}
          </select>
        </label>
        <label className="field">
          Shelf
          <select
            value={shelf.id}
            onChange={(e) => {
              setShelf(e.target.value)
              setN(Infinity)
            }}
          >
            {shelves.map((x, i) => (
              <option key={x.id} value={x.id}>
                Shelf {i + 1}
              </option>
            ))}
          </select>
        </label>
      </div>
      <label className="field">
        Position
        <select value={index} onChange={(e) => setN(Number(e.target.value))}>
          {Array.from({ length: size + 1 }, (_, i) => (
            <option key={i} value={i}>
              {i + 1}
              {size === 0 ? '' : i === 0 ? ' · First' : i === size ? ' · Last' : ''}
            </option>
          ))}
        </select>
      </label>
      {moving ? (
        <Location
          name={selected.name}
          number={shelves.indexOf(shelf) + 1}
          index={index}
          size={size + 1}
        />
      ) : (
        <>
          <div className="readingState">
            <span>Reading status</span>
            <StatusField
              title={b.title}
              status={b.status}
              onChange={(status) => set({ ...b, status })}
            />
          </div>
          <label className="field">
            Notes
            <textarea
              rows={2}
              value={b.notes ?? ''}
              onChange={(e) => set({ ...b, notes: e.target.value })}
            />
          </label>
        </>
      )}
      {error && <p role="alert">{error}</p>}
      <div className="actions">
        <button type="button" className="secondary" onClick={cancel}>
          Cancel
        </button>
        <button className="solid" disabled={busy || pendingUrl}>
          <Icon name={item ? 'Check' : 'Plus'} />
          {item ? 'Save changes' : 'Add book'}
        </button>
      </div>
    </form>
  )
}
