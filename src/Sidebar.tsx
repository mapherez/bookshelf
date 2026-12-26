import type { Ref } from 'react'
import { active, statuses, type Book, type Bookcase, type Located, type Status } from './library'
import { Brand, Caption, Cover, Icon, statusIcons, Tool, type SymbolName } from './ui'
export type Scope = 'room' | 'All books' | Status
type Props = {
  syncState?: string
  menu: Ref<HTMLElement>
  hidden: boolean
  rooms: Bookcase[]
  selected?: string
  books: Located[]
  peek?: Book
  scope: Scope
  hasQuery: boolean
  folded: boolean
  go: (scope: Scope, id?: string) => void
  collapse: () => void
  dismiss: () => void
  panel: (name: 'newRoom' | 'backup') => void
}
export function Sidebar({
  menu,
  hidden,
  syncState,
  rooms,
  selected,
  books,
  peek,
  scope,
  hasQuery,
  folded,
  go,
  collapse,
  dismiss,
  panel,
}: Props) {
  const navItem = (
    text: string,
    icon: SymbolName,
    total: number,
    pressed: boolean,
    onClick: () => void,
  ) => (
    <button
      className="navitem"
      onClick={onClick}
      aria-label={text}
      key={text}
      title={text}
      aria-pressed={pressed && !hasQuery}
    >
      <Icon name={icon} />
      <span className="navname truncate">{text}</span>
      <span className="quantity">{total}</span>
    </button>
  )

  return (
    <aside
      className="navrail"
      id="library-menu"
      aria-label="Library navigation"
      ref={menu}
      inert={hidden}
      tabIndex={-1}
    >
      <div className="brandline">
        <Brand />
        <span className="wide">
          <Tool
            icon={folded ? 'PanelLeftOpen' : 'PanelLeftClose'}
            label={folded ? 'Expand sidebar' : 'Collapse sidebar'}
            onClick={collapse}
          />
        </span>
        <span className="narrow">
          <Tool label="Close menu" icon="X" onClick={dismiss} />
        </span>
      </div>
      <div className="links">
        {navItem('All books', 'LibraryBig', books.length, scope === 'All books', () =>
          go('All books'),
        )}
        <div className="navgroup">
          <div className="navtitle">
            <h2 className="caption">Bookcases</h2>
            <Tool
              icon="Plus"
              label="New bookcase"
              onClick={() => {
                panel('newRoom')
              }}
            />
          </div>
          {rooms.map((r) => (
            <div key={r.id}>
              {navItem(
                r.name,
                r.icon,
                active(r.shelves).reduce((a, s) => a + active(s.books).length, 0),
                scope === 'room' && selected === r.id,
                () => go('room', r.id),
              )}
            </div>
          ))}
        </div>
        <div className="navgroup">
          <h2 className="caption">Reading status</h2>
          {statuses
            .slice(1)
            .map((s, i) =>
              navItem(
                s,
                statusIcons[i + 1],
                books.filter((p) => p.book.status === s).length,
                scope === s,
                () => go(s),
              ),
            )}
        </div>
      </div>
      {peek && (
        <div className="peek">
          <div className="caption">Reading now</div>
          <button className="resume" title={peek.title} onClick={() => go('Reading')}>
            <Cover book={peek} />
            <Caption book={peek} />
            <Icon name="ChevronRight" />
          </button>
        </div>
      )}
      {syncState && (
        <button
          className="navitem cloudLink"
          title={syncState}
          onClick={() => panel('backup')}
          aria-label={syncState}
        >
          <Icon name="Cloud" />
          <span className="navname truncate">{syncState}</span>
        </button>
      )}
      <button
        className="navitem backupLink"
        title="Settings"
        aria-label="Settings"
        onClick={() => {
          panel('backup')
        }}
      >
        <Icon name="Settings" />
        <span className="navname">Settings</span>
      </button>
    </aside>
  )
}
