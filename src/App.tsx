import { useEffect, useEffectEvent, useRef, useState, type ReactNode } from 'react'
import { swipeMenu, trackSwipe } from './swipe'
import {
  active,
  bookcaseIcons,
  deleteCovers,
  type BookcaseIcon,
  inventory,
  matches,
  markDeleted,
  newRoom,
  now,
  placeBook,
  reindex,
  reorderShelf,
  stamp,
  uid,
  type Book,
  type Library,
  type Settings,
  type Status,
} from './library'
import { CoverManager } from './CoverManager'
import { Backup } from './Backup'
import { useLibrary } from './useLibrary'
import { BookEditor, Details, Lookup, type Suggestion } from './BookEditor'
import { Brand, count, Drawer, Icon, Images, Tool } from './ui'
import { Collection, Rack, Reading } from './Views'
const titles = {
  book: 'Book details',
  add: 'Add book',
  create: 'Add book',
  edit: 'Edit book',
  move: 'Move book',
  backup: 'Settings',
  covers: 'Manage covers',
  newRoom: 'New bookcase',
  room: 'Manage bookcase',
  shelf: 'Manage shelf',
}
type Panel = keyof typeof titles
import { Sidebar, type Scope } from './Sidebar'
const media = matchMedia('(prefers-color-scheme: dark)')

export default function App() {
  const data = useLibrary()
  if (!data.session)
    return (
      <div className="loading">
        {data.error ? (
          <>
            <p role="alert">{data.error}</p>
            <button onClick={() => location.reload()}>Reload</button>
          </>
        ) : (
          'Opening Bookshelf…'
        )}
      </div>
    )
  return <LibraryApp key={data.session.store.account} {...data} session={data.session} />
}

type Data = ReturnType<typeof useLibrary>
function LibraryApp({
  session: { library, store, auth, connectedNow },
  sync,
  change,
  replace,
  switchTo,
  error,
  setError,
}: Data & { session: NonNullable<Data['session']> }) {
  const { doc, settings } = library
  const rooms = active(doc.libraryData.bookcases),
    room = rooms.find((x) => x.id === settings.selected) ?? rooms[0]
  const rows = room ? active(room.shelves) : []
  const books = inventory(doc)
  const reading = books.filter((x) => x.book.status === 'Reading')
  const [scope, setScope] = useState<Scope>('room'),
    [query, setQuery] = useState(''),
    [search, setSearch] = useState(false)
  const [panel, setPanel] = useState<Panel | undefined>(connectedNow ? 'backup' : undefined),
    [selected, setSelected] = useState(''),
    [target, setTarget] = useState('')
  const [busy, setBusy] = useState(false),
    [nav, setNav] = useState(false),
    [systemDark, setDark] = useState(media.matches)
  const [highlight, setHighlight] = useState<string | null>(null),
    [hero, pick] = useState('')
  const [suggestion, setSuggestion] = useState<Suggestion>(),
    [altView, setAlt] = useState<'grid' | 'list'>(settings.view === 'list' ? 'list' : 'grid')
  const input = useRef<HTMLInputElement>(null),
    menu = useRef<HTMLElement>(null)
  const current = books.find((x) => x.book.id === selected)
  const shelfIndex = rows.findIndex((s) => s.id === target)
  const hasQuery = !!query.trim()
  const items = hasQuery
    ? books.filter((x) => matches(x.book, query))
    : scope === 'room'
      ? books.filter((x) => x.room === room)
      : scope === 'All books'
        ? books
        : books.filter((x) => x.book.status === scope)
  const title = hasQuery
    ? 'Search results'
    : scope === 'room'
      ? (room?.name ?? 'Library')
      : scope === 'Reading'
        ? 'Currently reading'
        : scope
  const view = hasQuery
    ? 'list'
    : scope === 'Reading'
      ? 'reading'
      : scope === 'room'
        ? settings.view
        : altView
  const dark = settings.theme === 'system' ? systemDark : settings.theme === 'dark'
  const peek = reading.find((x) => x.book.id === hero)?.book ?? reading[0]?.book
  const [small, setSmall] = useState(window.innerWidth < 660)
  const folded = !!settings.collapsed && !small
  const shell = useRef<HTMLDivElement>(null)
  const fold = useEffectEvent((collapsed: boolean) => {
    if (collapsed !== folded) void prefs({ collapsed })
  })
  useEffect(() => {
    const rail = menu.current
    if (panel || !shell.current || !rail) return
    if (small) return swipeMenu(shell.current, rail, nav, setNav)
    return trackSwipe(rail, 'x', () => ({
      end(dx) {
        if (Math.abs(dx) > 40) fold(dx < 0)
      },
    }))
  }, [nav, small, panel])
  useEffect(() => {
    const themeChange = () => setDark(media.matches)
    function resize() {
      setSmall(window.innerWidth < 660)
      if (window.innerWidth >= 660) setNav(false)
    }
    window.addEventListener('resize', resize)
    media.addEventListener('change', themeChange)
    return () => {
      window.removeEventListener('resize', resize)
      media.removeEventListener('change', themeChange)
    }
  }, [])
  useEffect(() => {
    function key(e: KeyboardEvent) {
      if (panel) return
      if (e.key === 'Escape') {
        setNav(false)
        setSearch(false)
        setQuery('')
        input.current?.blur()
      }
      if (
        e.key === '/' &&
        !e.metaKey &&
        !e.ctrlKey &&
        !e.altKey &&
        !(e.target instanceof HTMLInputElement)
      ) {
        e.preventDefault()
        setNav(false)
        setSearch(true)
        requestAnimationFrame(() => input.current?.focus())
      }
    }
    window.addEventListener('keydown', key)
    return () => window.removeEventListener('keydown', key)
  }, [panel])
  useEffect(() => {
    if (nav) menu.current?.focus({ preventScroll: true })
    else if (search) input.current?.focus()
  }, [nav, search])
  useEffect(() => {
    document.documentElement.style.colorScheme = dark ? 'dark' : 'light'
    document.title = title + ' · Bookshelf'
  }, [dark, title])
  function close() {
    if (!busy) {
      setPanel(undefined)
      setError('')
    }
  }
  function prefs(changes: Partial<Settings>) {
    return change((next) => Object.assign(next.settings, changes), false)
  }
  function go(next: Scope, id?: string) {
    setScope(next)
    setSearch(false)
    setQuery('')
    setNav(false)
    setHighlight(null)
    if (id) void prefs({ selected: id })
    window.scrollTo(0, 0)
  }
  function open(b: Book) {
    setSelected(b.id)
    setPanel('book')
  }
  function show(id: string, roomId: string) {
    setScope('room')
    setSearch(false)
    setQuery('')
    setHighlight(id)
    setPanel(undefined)
    if (settings.view !== 'shelves' || room?.id !== roomId)
      void prefs({ view: 'shelves', selected: roomId })
  }
  function add(id = '') {
    setTarget(id)
    setSuggestion(undefined)
    if (!rooms.length) {
      setPanel('newRoom')
      return
    }
    if (!rows.length && room) {
      void addShelf(true)
      return
    }
    setPanel('add')
  }
  async function saveBook(b: Book, dest: string, index: number, image?: string) {
    const roomId = rooms.find((r) => active(r.shelves).some((s) => s.id === dest))?.id
    if (!roomId) return
    const ok = await change((next) => {
      if (panel !== 'create' && !inventory(next.doc).some((item) => item.book.id === b.id))
        throw Error('This book has been removed on another device.')
      const updated = { ...b }
      if (image) {
        updated.coverAssetId = uid()
        next.images[updated.coverAssetId] = image
      }
      placeBook(next.doc, updated, dest, index)
      if (
        current?.book.id === b.id &&
        current.book.coverAssetId &&
        current.book.coverAssetId !== updated.coverAssetId
      ) {
        const old = current.book.coverAssetId
        const shared = next.doc.libraryData.bookcases.some((r) =>
          r.shelves.some((s) => s.books.some((x) => x.coverAssetId === old)),
        )
        if (!shared) delete next.images[old]
      }
      next.settings.selected = roomId
      next.settings.view = 'shelves'
    })
    if (ok) {
      if (b.status === 'Reading') pick(b.id)
      setHighlight(b.id)
      setPanel(undefined)
      setQuery('')
      setSearch(false)
      setScope('room')
    }
  }
  function status(b: Book, s: Status) {
    void change((next) => {
      const loc = inventory(next.doc).find((x) => x.book.id === b.id)!
      loc.book.status = s
      stamp(loc.book, next.doc)
    })
    if (s === 'Reading') pick(b.id)
  }
  function mutateRoom(fn: (next: Library, r: typeof room) => void) {
    return change((next) => {
      const r = active(next.doc.libraryData.bookcases).find((x) => x.id === room.id)
      if (!r) throw Error('This bookcase has been removed on another device.')
      fn(next, r)
    })
  }
  async function addShelf(startBook = false) {
    const id = uid()
    if (
      await mutateRoom((_, r) =>
        r.shelves.push({
          id,
          updatedAt: now(),
          position: rows.length,
          rank: (rows.at(-1)?.rank ?? -1) + 1,
          books: [],
        }),
      )
    ) {
      setPanel(startBook ? 'add' : undefined)
      setTarget(id)
      if (!startBook)
        requestAnimationFrame(() =>
          document.querySelector('.bookshelf:last-child')?.scrollIntoView({ block: 'nearest' }),
        )
    }
  }
  async function remove(kind: 'room' | 'shelf' | 'book') {
    const label =
      kind === 'room'
        ? room.name + ' and all its books'
        : kind === 'shelf'
          ? 'Shelf ' + (shelfIndex + 1) + ' and all its books'
          : current?.book.title
    if (!confirm('Delete ' + label + '?')) return
    const ok = await change((next) => {
      const loc = inventory(next.doc).find((x) => x.book.id === selected)
      const r =
        kind === 'book' ? loc!.room : next.doc.libraryData.bookcases.find((x) => x.id === room.id)!
      const shelf = kind === 'book' ? loc!.shelf : r.shelves.find((x) => x.id === target)
      const entry = kind === 'room' ? r : kind === 'shelf' ? shelf! : loc!.book
      markDeleted(entry, next.doc)
      if (kind === 'book') reindex(shelf!.books)
      if (kind === 'shelf') reindex(r.shelves)
    })
    if (ok) close()
  }
  async function saveRoom(name: string, n: number, icon: BookcaseIcon) {
    if (panel === 'newRoom') {
      const fresh = newRoom(name, n, icon)
      if (
        await change((next) => {
          next.doc.libraryData.bookcases.push(fresh)
          next.settings.selected = fresh.id
          next.settings.view = 'shelves'
        })
      ) {
        go('room')
        close()
      }
    } else if (
      await mutateRoom((next, r) => {
        Object.assign(r, { name, icon })
        stamp(r, next.doc)
      })
    )
      close()
  }
  const addButton = (
    <button className="solid" onClick={() => add()}>
      <Icon name="Plus" />
      Add book
    </button>
  )
  function drawer() {
    if (
      (panel === 'room' && room?.id !== target) ||
      (panel === 'shelf' && shelfIndex === -1) ||
      ((panel === 'book' || panel === 'edit' || panel === 'move') && !current) ||
      ((panel === 'create' || panel === 'add') && !rooms.some((r) => active(r.shelves).length))
    )
      return (
        <Drawer title={titles[panel]} close={close} key="unavailable">
          <p role="status">
            This item is no longer available. Close this panel to see the updated library.
          </p>
        </Drawer>
      )
    let body: ReactNode
    const back =
      panel === 'covers'
        ? () => setPanel('backup')
        : panel === 'move' || panel === 'edit'
          ? () => setPanel('book')
          : panel === 'create'
            ? () => setPanel('add')
            : undefined
    switch (panel) {
      case 'book':
        if (!current) return null
        body = (
          <Details
            item={current}
            status={(s) => status(current.book, s)}
            action={(kind) => {
              if (kind === 'locate') show(current.book.id, current.room.id)
              else if (kind === 'delete') void remove('book')
              else setPanel(kind)
            }}
          />
        )
        break
      case 'add':
        body = (
          <Lookup
            choose={(s) => {
              setSuggestion(s)
              setPanel('create')
            }}
          />
        )
        break
      case 'create':
      case 'edit':
      case 'move':
        body = (
          <BookEditor
            initial={panel === 'create' ? suggestion : undefined}
            target={target}
            rooms={rooms.filter((r) => active(r.shelves).length)}
            room={room}
            item={panel === 'create' ? undefined : current}
            moving={panel === 'move'}
            cancel={back!}
            save={saveBook}
          />
        )
        break
      case 'room':
      case 'newRoom':
        body = (
          <RoomForm
            name={panel === 'room' ? room.name : undefined}
            initialIcon={panel === 'room' ? room.icon : 'LibraryBig'}
            save={saveRoom}
            remove={() => remove('room')}
            add={() => addShelf()}
          />
        )
        break
      case 'shelf':
        body = (
          <div className="manage">
            <h3>
              Shelf {shelfIndex + 1} · {count(active(rows[shelfIndex].books).length)}
            </h3>
            <button className="solid" onClick={() => add(target)}>
              <Icon name="Plus" />
              Add book here
            </button>
            {[-1, 1].map((dir) => (
              <button
                key={dir}
                className="secondary"
                disabled={!rows[shelfIndex + dir]}
                onClick={async () => {
                  if (await mutateRoom((next, r) => reorderShelf(next.doc, r, target, dir))) close()
                }}
              >
                <Icon name={dir === 1 ? 'ArrowDown' : 'ArrowUp'} />
                Move {dir === 1 ? 'down' : 'up'}
              </button>
            ))}
            <button className="secondary danger" onClick={() => remove('shelf')}>
              <Icon name="Trash2" />
              Delete shelf
            </button>
          </div>
        )
        break
      case 'covers':
        body = (
          <CoverManager
            library={library}
            remove={(ids) => change((next) => deleteCovers(next, ids))}
          />
        )
        break
      case 'backup':
        body = (
          <Backup
            manageCovers={() => setPanel('covers')}
            account={store.account}
            auth={auth}
            sync={sync}
            switchTo={switchTo}
            library={library}
            replace={async (l) => {
              await replace(l)
              go('room')
            }}
            dirty={setBusy}
            close={close}
          />
        )
        break
      default:
        return null
    }
    return (
      <Drawer title={titles[panel]} back={back} close={close} key={panel}>
        {error && <p role="alert">{error}</p>}
        {body}
      </Drawer>
    )
  }
  const viewButtons =
    scope === 'room' ? (['shelves', 'grid', 'list'] as const) : (['grid', 'list'] as const)
  return (
    <Images.Provider value={library.images}>
      <div className="app">
        <div className="frame">
          <div ref={shell} className={'shell' + (folded ? ' fold' : '') + (nav ? ' showNav' : '')}>
            <Sidebar
              menu={menu}
              hidden={small && !nav}
              syncState={store.account === 'guest' ? undefined : sync.state}
              rooms={rooms}
              selected={room?.id}
              books={books}
              peek={view === 'reading' ? undefined : peek}
              scope={scope}
              hasQuery={hasQuery}
              folded={folded}
              go={go}
              collapse={() => prefs({ collapsed: !folded })}
              dismiss={() => setNav(false)}
              panel={(p) => {
                setNav(false)
                setPanel(p)
              }}
            />
            {small && <div className="dimmer" aria-hidden="true" onClick={() => setNav(false)} />}
            <div className="work" inert={nav && small}>
              <header className={'header' + (search || hasQuery ? ' finding' : '')}>
                <span className="hamb narrow">
                  <Tool
                    icon="Menu"
                    label="Open menu"
                    aria-controls="library-menu"
                    aria-expanded={nav}
                    onClick={() => setNav(true)}
                  />
                </span>
                <Brand />
                <div className="find">
                  <Icon name="Search" />
                  <input
                    ref={input}
                    aria-label="Search all books"
                    placeholder="Search title, author or ISBN"
                    value={query}
                    onChange={(e) => {
                      setHighlight(null)
                      setQuery(e.target.value)
                    }}
                    onKeyDown={(e) => {
                      if (e.key === 'Enter' && hasQuery && items.length) open(items[0].book)
                    }}
                  />
                  {search || hasQuery ? (
                    <Tool
                      label="Close search"
                      icon="X"
                      className="clear"
                      onClick={() => {
                        setSearch(false)
                        setQuery('')
                      }}
                    />
                  ) : (
                    <kbd>/</kbd>
                  )}
                </div>
                <span className="mag narrow">
                  <Tool icon="Search" label="Search books" onClick={() => setSearch(true)} />
                </span>
                <Tool
                  icon={dark ? 'Sun' : 'Moon'}
                  label={dark ? 'Switch to light mode' : 'Switch to dark mode'}
                  onClick={() => prefs({ theme: dark ? 'light' : 'dark' })}
                />
                {addButton}
              </header>
              <main className="surface">
                {error && !panel && (
                  <p role="alert">
                    {error} <button onClick={() => location.reload()}>Reload</button>
                  </p>
                )}
                <div className={'titlebar' + (view === 'shelves' && room ? ' withShelves' : '')}>
                  <div className="pageTitle">
                    <h1 aria-label={title}>
                      {title}
                      {room && scope === 'room' && !hasQuery && (
                        <Tool
                          icon="MoreHorizontal"
                          label="Manage bookcase"
                          onClick={() => {
                            setTarget(room.id)
                            setPanel('room')
                          }}
                        />
                      )}
                    </h1>
                    <p>
                      {count(items.length)}
                      {scope === 'room' && !hasQuery
                        ? ' · ' + rows.length + (rows.length === 1 ? ' shelf' : ' shelves')
                        : ''}
                    </p>
                  </div>
                  {view === 'shelves' && room && (
                    <div className="format" role="group" aria-label="Shelf display">
                      {(['cover', 'spine'] as const).map((f) => (
                        <button
                          key={f}
                          className="formatOption"
                          aria-pressed={settings.displayMode === f}
                          onClick={() => prefs({ displayMode: f })}
                        >
                          {f === 'cover' ? 'Covers' : 'Spines'}
                        </button>
                      ))}
                    </div>
                  )}
                  {!hasQuery && view !== 'reading' && room && (
                    <div className="switch" role="group" aria-label="View">
                      {viewButtons.map((v) => (
                        <Tool
                          key={v}
                          label={{ shelves: 'Shelves', grid: 'Grid', list: 'List' }[v]}
                          icon={
                            v === 'shelves' ? 'LibraryBig' : v === 'grid' ? 'LayoutGrid' : 'List'
                          }
                          className="choice"
                          aria-pressed={view === v}
                          onClick={() => {
                            if (v !== 'shelves') setAlt(v)
                            if (scope === 'room') void prefs({ view: v })
                            setHighlight(null)
                          }}
                        />
                      ))}
                    </div>
                  )}
                </div>
                {view === 'shelves' && room ? (
                  <div className="shelving">
                    {rows.map((s, i) => (
                      <Rack
                        key={s.id}
                        shelf={s}
                        number={i + 1}
                        spines={settings.displayMode === 'spine'}
                        highlight={highlight}
                        clear={() => setHighlight(null)}
                        open={open}
                        add={() => add(s.id)}
                        manage={() => {
                          setTarget(s.id)
                          setPanel('shelf')
                        }}
                        move={(id, n) => {
                          const entry = books.find((x) => x.book.id === id)
                          if (entry) void saveBook(entry.book, s.id, n)
                        }}
                      />
                    ))}
                    <button className="manual addShelf" onClick={() => addShelf()}>
                      <Icon name="Plus" />
                      Add shelf
                    </button>
                  </div>
                ) : !items.length ? (
                  <div className="empty">
                    <Icon name={hasQuery ? 'Search' : 'LibraryBig'} />
                    <h2>
                      {hasQuery
                        ? 'No matching books'
                        : !room
                          ? 'Create your first bookcase'
                          : 'No books here yet'}
                    </h2>
                    {hasQuery ? (
                      <button
                        className="secondary"
                        onClick={() => {
                          setQuery('')
                          setSearch(false)
                        }}
                      >
                        Clear search
                      </button>
                    ) : !room ? (
                      <button className="solid" onClick={() => setPanel('newRoom')}>
                        New bookcase
                      </button>
                    ) : scope === 'room' || scope === 'All books' ? (
                      addButton
                    ) : (
                      <button className="secondary" onClick={() => go('All books')}>
                        Browse all books
                      </button>
                    )}
                  </div>
                ) : view === 'reading' ? (
                  <Reading items={items} hero={hero} pick={pick} open={open} />
                ) : (
                  <Collection
                    key={scope + room?.id + query + view}
                    items={items}
                    grid={view === 'grid'}
                    open={open}
                    setStatus={status}
                  />
                )}
              </main>
              <div className="phonebar">
                <button
                  className="footlink"
                  aria-pressed={view !== 'reading'}
                  onClick={() => go('room')}
                >
                  <Icon name="LibraryBig" />
                  Library
                </button>
                {addButton}
                <button
                  className="footlink"
                  aria-pressed={view === 'reading'}
                  onClick={() => go('Reading')}
                >
                  <Icon name="BookOpen" />
                  Reading
                </button>
              </div>
            </div>
          </div>
          {drawer()}
        </div>
      </div>
    </Images.Provider>
  )
}

function RoomForm({
  initialIcon,
  name,
  save,
  remove,
  add,
}: {
  name?: string
  initialIcon: BookcaseIcon
  save: (name: string, n: number, icon: BookcaseIcon) => void
  remove: () => void
  add: () => void
}) {
  const [icon, setIcon] = useState(initialIcon)
  const [value, setValue] = useState(name ?? ''),
    [n, setN] = useState(3)
  return (
    <form
      className="manage"
      onSubmit={(e) => {
        e.preventDefault()
        if (value.trim()) save(value.trim(), n, icon)
      }}
    >
      <label className="field">
        Bookcase name
        <input autoFocus required value={value} onChange={(e) => setValue(e.target.value)} />
      </label>
      <div className="field">
        Bookcase icon
        <div className="iconPicker" role="group" aria-label="Bookcase icon">
          {(Object.keys(bookcaseIcons) as BookcaseIcon[]).map((key) => (
            <Tool
              key={key}
              icon={key}
              label={bookcaseIcons[key]}
              aria-pressed={key === icon}
              onClick={() => setIcon(key)}
            />
          ))}
        </div>
      </div>
      {name === undefined && (
        <label className="field">
          Shelves
          <input
            type="number"
            min={1}
            max={100}
            required
            value={n || ''}
            onChange={(e) => setN(Number(e.target.value))}
          />
        </label>
      )}
      <button className="solid" disabled={!value.trim()}>
        {name === undefined ? 'Create bookcase' : 'Save changes'}
      </button>
      {name !== undefined && (
        <>
          <button type="button" className="secondary" onClick={add}>
            <Icon name="Plus" />
            Add shelf
          </button>
          <button type="button" className="secondary danger" onClick={remove}>
            <Icon name="Trash2" />
            Delete bookcase
          </button>
        </>
      )}
    </form>
  )
}
