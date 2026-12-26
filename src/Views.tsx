import { useEffect, useRef, useState, type DragEvent } from 'react'
import { active, type Book, type Shelf, type Located, type Status } from './library'
import {
  art,
  Backdrop,
  Caption,
  Cover,
  CoverArt,
  count,
  CSS,
  Icon,
  poster,
  StatusField,
  Tool,
} from './ui'
function Spine({ title }: { title: string }) {
  const words = title.split(/\s+/)
  const weight = (pair: string[]) => Math.max(...pair.map((v) => v.length))
  const lines =
    title.length >= 14 && words.length > 1
      ? words
          .slice(1)
          .map((_, i) => [words.slice(0, i + 1).join(' '), words.slice(i + 1).join(' ')])
          .sort((a, b) => weight(a) - weight(b))[0]
      : [title]
  const font = lines.length === 2 ? 12.4 : 14.6
  return (
    <span className="spine" aria-hidden>
      <svg className="spineType" viewBox="0 0 34 100" preserveAspectRatio="none">
        <g transform="translate(0 100) rotate(-90)">
          {lines.map((s, i) => (
            <text
              key={i}
              x="50"
              y={17 + font * 0.335 + (lines.length === 1 ? 0 : i === 0 ? -7 : 7)}
              fontSize={font}
              textAnchor="middle"
              textLength={Math.min(94, s.length * font * 0.57)}
              lengthAdjust="spacingAndGlyphs"
            >
              {s}
            </text>
          ))}
        </g>
      </svg>
      <svg className="publisher" viewBox="0 0 14 12" fill="none" stroke="currentColor">
        <path d="M7 3 2 1v7l5 2 5-2V1L7 3v7" />
      </svg>
    </span>
  )
}
const dragType = 'application/x-bookshelf-book'
type RackProps = {
  shelf: Shelf
  number: number
  spines: boolean
  highlight: string | null
  clear: () => void
  open: (b: Book) => void
  manage: () => void
  add: () => void
  move: (id: string, n: number) => void
}
export function Rack({
  shelf,
  number,
  spines,
  highlight,
  clear,
  open,
  manage,
  add,
  move,
}: RackProps) {
  const row = active(shelf.books),
    name = 'Shelf ' + number
  const rack = useRef<HTMLDivElement>(null)
  const [limits, setLimits] = useState({ start: true, end: true })
  const [drop, setDrop] = useState<number>()
  const anchor = useRef<string>(undefined)
  const marked = row.findIndex((b) => b.id === highlight)
  useEffect(() => {
    const el = rack.current!
    const measure = () => {
      const start = el.scrollLeft < 2,
        end = el.scrollWidth - el.scrollLeft - el.clientWidth < 2
      setLimits((old) => (old.start === start && old.end === end ? old : { start, end }))
    }
    const slots = Array.from(el.querySelectorAll<HTMLElement>('.slot'))
    const chosen =
      marked >= 0 ? slots[marked] : slots.find((slot) => slot.dataset.id === anchor.current)
    if (chosen) {
      const box = chosen.getBoundingClientRect()
      el.scrollLeft +=
        box.left -
        el.getBoundingClientRect().left -
        (marked >= 0 ? (el.clientWidth - box.width) / 2 : 0)
      if (marked >= 0) el.scrollIntoView({ block: 'nearest', inline: 'nearest' })
    }
    const scroll = () => {
      measure()
      const left = el.getBoundingClientRect().left
      anchor.current = slots.find(
        (slot) => slot.getBoundingClientRect().left >= left - 2,
      )?.dataset.id
    }
    const observer = new ResizeObserver(measure)
    observer.observe(el)
    measure()
    el.addEventListener('scroll', scroll)
    return () => {
      observer.disconnect()
      el.removeEventListener('scroll', scroll)
    }
  }, [spines, marked, shelf])
  function turn(dir: number) {
    const el = rack.current!
    el.scrollBy({
      left: el.clientWidth * dir * (spines ? 0.86 : 1),
      behavior: matchMedia('(prefers-reduced-motion: reduce)').matches ? 'instant' : 'smooth',
    })
  }
  function destination(e: DragEvent) {
    const slot = (e.target as Element).closest<HTMLElement>('.slot')
    if (!slot) return row.length
    const box = slot.getBoundingClientRect()
    return Number(slot.dataset.index) + (e.clientX > box.left + box.width / 2 ? 1 : 0)
  }
  return (
    <section className={'bookshelf' + (spines ? ' bound' : '')} aria-label={name}>
      <div className="shelfTitle">
        <h2>{name}</h2>
        <span className="bookcount">{count(row.length)}</span>
        <span className="hair" />
        {marked >= 0 && (
          <button className="position" onClick={clear}>
            Position {marked + 1}
            <Icon name="X" />
          </button>
        )}
        {!(limits.start && limits.end) && (
          <div className="arrows">
            <Tool
              icon="ChevronLeft"
              label={'Previous books on ' + name}
              onClick={() => turn(-1)}
              disabled={limits.start}
            />
            <Tool
              icon="ChevronRight"
              label={'Next books on ' + name}
              onClick={() => turn(1)}
              disabled={limits.end}
            />
          </div>
        )}
        <Tool icon="MoreHorizontal" label={'Manage ' + name} onClick={manage} />
      </div>
      <div
        className={'rack' + (drop === row.length ? ' atEnd' : '')}
        ref={rack}
        onDragOver={(e) => {
          if (e.dataTransfer.types.includes(dragType)) {
            e.preventDefault()
            setDrop(destination(e))
            const r = e.currentTarget.getBoundingClientRect()
            if (e.clientX < r.left + 26 || e.clientX > r.right - 26)
              e.currentTarget.scrollLeft += e.clientX < r.left + 26 ? -12 : 12
          }
        }}
        onDragLeave={(e) => {
          if (!e.currentTarget.contains(e.relatedTarget as Node)) setDrop(undefined)
        }}
        onDrop={(e) => {
          e.preventDefault()
          setDrop(undefined)
          const id = e.dataTransfer.getData(dragType),
            from = row.findIndex((b) => b.id === id),
            to = destination(e)
          if (id) move(id, to - (from >= 0 && from < to ? 1 : 0))
        }}
      >
        <div className="rail">
          {!row.length && (
            <button className="secondary" onClick={add}>
              <Icon name="Plus" />
              Add a book
            </button>
          )}
          {row.map((b, i) => {
            const { cloth, ink, index } = art(b)
            return (
              <div
                key={b.id}
                className={'slot' + (drop === i ? ' drop' : '')}
                data-id={b.id}
                data-index={i}
              >
                <button
                  draggable
                  onDragStart={(e) => {
                    e.dataTransfer.effectAllowed = 'move'
                    e.dataTransfer.setData(dragType, b.id)
                  }}
                  onDragEnd={() => setDrop(undefined)}
                  onKeyDown={(e) => {
                    if (e.key === 'ArrowRight' || e.key === 'ArrowLeft') {
                      e.preventDefault()
                      const node = e.currentTarget.parentElement!
                      const next =
                        e.key === 'ArrowRight'
                          ? node.nextElementSibling
                          : node.previousElementSibling
                      next?.querySelector('button')?.focus()
                    }
                  }}
                  className={'volume' + (marked === i ? ' marked' : '')}
                  aria-label={b.title + ' — ' + b.author}
                  title={b.title + ' — ' + b.author}
                  onClick={() => open(b)}
                  style={CSS({
                    '--cloth': cloth,
                    '--print': ink,
                    '--scale': [
                      1, 0.935, 0.966, 0.985, 0.94, 0.973, 0.973, 1, 0.952, 0.985, 0.925, 0.934,
                    ][index % 12],
                    '--depth': [47, 40, 37, 43, 42, 38, 46, 51, 39][index % 9] + 'px',
                  })}
                >
                  {spines ? <Spine title={b.title} /> : <Cover book={b} />}
                  {marked === i && (
                    <span className="pin">
                      <Icon name="MapPin" />
                    </span>
                  )}
                </button>
              </div>
            )
          })}
        </div>
      </div>
      <div className="wood" />
    </section>
  )
}

type BooksProps = { items: Located[]; open: (b: Book) => void }
// Keep captions and controls searchable and keyboard-accessible throughout the
// collection. Only mount the expensive artwork near the visible part of the page.
const visibility = new WeakMap<Element, (visible: boolean) => void>()
const observer = new IntersectionObserver(
  (entries) => {
    for (const entry of entries) visibility.get(entry.target)?.(entry.isIntersecting)
  },
  { rootMargin: '900px 0px' },
)

function CollectionCover({ book }: { book: Book }) {
  const [visible, setVisible] = useState(false)
  const ref = useRef<HTMLSpanElement>(null)
  useEffect(() => {
    const node = ref.current!
    visibility.set(node, setVisible)
    observer.observe(node)
    return () => {
      observer.unobserve(node)
      visibility.delete(node)
    }
  }, [])
  return (
    <span className="cover" ref={ref} aria-hidden>
      {visible && <CoverArt book={book} />}
    </span>
  )
}

export function Collection({
  items,
  open,
  grid,
  setStatus,
}: BooksProps & { grid: boolean; setStatus: (b: Book, s: Status) => void }) {
  return (
    <div className="collection">
      <div className={grid ? 'tiles' : 'listing'}>
        {!grid && (
          <div className="tableTop">
            <span>Book</span>
            <span>Location</span>
            <span>Status</span>
          </div>
        )}
        {items.map(({ book: b, room, number, index }) =>
          grid ? (
            <button
              className="tile"
              key={b.id}
              onClick={() => open(b)}
              title={b.title + ' — ' + b.author}
            >
              <span className="miniCover">
                <CollectionCover book={b} />
              </span>
              <Caption book={b} />
            </button>
          ) : (
            <div className="entry" key={b.id}>
              <button
                className="entryStart"
                onClick={() => open(b)}
                title={b.title + ' — ' + b.author}
              >
                <CollectionCover book={b} />
                <Caption book={b} />
                <span className="where">
                  <b>{room.name}</b>Shelf {number} · #{index + 1}
                </span>
              </button>
              <StatusField title={b.title} status={b.status} onChange={(s) => setStatus(b, s)} />
              <Tool icon="ChevronRight" label={'View ' + b.title} onClick={() => open(b)} />
            </div>
          ),
        )}
      </div>
    </div>
  )
}

export function Reading({
  items,
  open,
  hero,
  pick,
}: BooksProps & { hero: string; pick: (id: string) => void }) {
  const touch = useRef({ x: 0, y: 0 })
  const index = Math.max(
    0,
    items.findIndex((p) => p.book.id === hero),
  )
  const { book: b, room, number } = items[index]
  const start = Math.min(Math.floor(index / 4) * 4, Math.max(0, items.length - 4))
  function next(delta: number) {
    pick(items[(index + delta + items.length) % items.length].book.id)
  }
  return (
    <div className="spotlight">
      <section
        className="feature"
        style={poster(b)}
        onTouchStart={(e) => (touch.current = { x: e.touches[0].clientX, y: e.touches[0].clientY })}
        onTouchEnd={(e) => {
          const dx = e.changedTouches[0].clientX - touch.current.x,
            dy = e.changedTouches[0].clientY - touch.current.y
          if (Math.abs(dx) > Math.max(45, Math.abs(dy) * 1.5)) next(dx < 0 ? 1 : -1)
        }}
      >
        <Backdrop book={b} />
        <div className="featuredBook">
          <button onClick={() => open(b)} className="angled" aria-label={b.title}>
            <Cover book={b} />
          </button>
        </div>
        <div className="featuredText" aria-live="polite">
          <span className="caption">
            <Icon name="MapPin" />
            {room.name} · Shelf {number}
          </span>
          <h2 className={b.title.length > 12 ? 'lengthy' : ''}>{b.title}</h2>
          <p>{b.author}</p>
          <button className="featureButton" onClick={() => open(b)}>
            View book
            <Icon name="ArrowRight" />
          </button>
        </div>
      </section>
      <div className="onDeck">
        <h2>Reading list</h2>
        {items.length > 1 && (
          <div className="featureNav">
            <Tool icon="ChevronLeft" label="Previous book" onClick={() => next(-1)} />
            <span>
              {index + 1} / {items.length}
            </span>
            <Tool icon="ChevronRight" label="Next book" onClick={() => next(1)} />
          </div>
        )}
      </div>
      <div className="deck">
        {items.slice(start, start + 4).map(({ book }) => (
          <button
            className="deckBook"
            aria-pressed={b.id === book.id}
            key={book.id}
            onClick={() => pick(book.id)}
            title={book.title}
          >
            <Cover book={book} />
            <Caption book={book} />
          </button>
        ))}
      </div>
    </div>
  )
}
