import {
  createContext,
  useContext,
  useEffect,
  useRef,
  useState,
  type CSSProperties,
  type ReactNode,
  type ButtonHTMLAttributes,
} from 'react'
import {
  Plus,
  Search,
  Moon,
  Sun,
  X,
  PanelLeftOpen,
  PanelLeftClose,
  Menu,
  BookOpen,
  Bookmark,
  CircleCheck,
  Minus,
  ArrowRight,
  ArrowLeft,
  ChevronLeft,
  ChevronRight,
  ChevronDown,
  LayoutGrid,
  List,
  LibraryBig,
  House,
  Armchair,
  Coffee,
  CookingPot,
  Briefcase,
  GraduationCap,
  Baby,
  Gamepad2,
  Heart,
  Star,
  Trees,
  Rocket,
  Mountain,
  Castle,
  Globe,
  Link2,
  Sofa,
  LampDesk,
  BedDouble,
  MapPin,
  Barcode,
  ArrowRightLeft,
  Settings,
  MoreHorizontal,
  Pencil,
  Trash2,
  ArrowUp,
  ArrowDown,
  ImagePlus,
  Check,
  Download,
  Upload,
  Cloud,
  HardDrive,
  BookPlus,
} from 'lucide-react'
import { statuses, type Book, type Status } from './library'
const icons = {
  Plus,
  Search,
  Moon,
  Sun,
  X,
  PanelLeftOpen,
  PanelLeftClose,
  Menu,
  BookOpen,
  Bookmark,
  CircleCheck,
  Minus,
  ArrowRight,
  ArrowLeft,
  ChevronLeft,
  ChevronRight,
  ChevronDown,
  LayoutGrid,
  List,
  LibraryBig,
  House,
  Armchair,
  Coffee,
  CookingPot,
  Briefcase,
  GraduationCap,
  Baby,
  Gamepad2,
  Heart,
  Star,
  Trees,
  Rocket,
  Mountain,
  Castle,
  Globe,
  Link2,
  Sofa,
  LampDesk,
  BedDouble,
  MapPin,
  Barcode,
  ArrowRightLeft,
  Settings,
  MoreHorizontal,
  Pencil,
  Trash2,
  ArrowUp,
  ArrowDown,
  ImagePlus,
  Check,
  Download,
  Upload,
  Cloud,
  HardDrive,
  BookPlus,
}
export type SymbolName = keyof typeof icons
export function Icon({ name }: { name: SymbolName }) {
  const Glyph = icons[name]
  return <Glyph aria-hidden className="symbol" size={17} />
}
export function Tool({
  icon,
  label,
  className = 'square',
  ...props
}: ButtonHTMLAttributes<HTMLButtonElement> & { icon: SymbolName; label: string }) {
  return (
    <button type="button" className={className} aria-label={label} title={label} {...props}>
      <Icon name={icon} />
    </button>
  )
}
export const statusIcons: SymbolName[] = ['Minus', 'Bookmark', 'BookOpen', 'CircleCheck']
export function StatusField({
  status,
  onChange,
  title,
}: {
  status: Status
  onChange: (s: Status) => void
  title: string
}) {
  const i = statuses.indexOf(status)
  return (
    <label className={'statePicker state' + i}>
      <Icon name={statusIcons[i]} />
      <span>{status}</span>
      <Icon name="ChevronDown" />
      <select
        aria-label={'Reading status of ' + title}
        value={status}
        onChange={(e) => onChange(e.target.value as Status)}
      >
        {statuses.map((s) => (
          <option key={s}>{s}</option>
        ))}
      </select>
    </label>
  )
}
export const count = (n: number) => n + ' book' + (n === 1 ? '' : 's')
export const CSS = (style: Record<string, string | number>) => style as CSSProperties
export const Images = createContext<Record<string, string>>({})
const palette = [
  ['#edbd76', '#372423'],
  ['#182d32', '#f3d9aa'],
  ['#b72e26', '#fff0d6'],
  ['#9dccdd', '#122f55'],
  ['#f5e9d8', '#1f4255'],
  ['#362a34', '#e4c387'],
  ['#dfd5ba', '#25272a'],
  ['#26334e', '#e4dbbd'],
  ['#074f4b', '#ffda91'],
  ['#e4542b', '#271c1b'],
  ['#d1d6c9', '#273c3e'],
  ['#33404d', '#fff3d4'],
] as const
export function art(b: Pick<Book, 'title' | 'author'>) {
  const hash = Array.from(b.title + b.author).reduce((n, c) => (n * 31 + c.charCodeAt(0)) >>> 0, 0)
  const index = hash % palette.length
  const [cloth, ink] = palette[index]
  return { index, cloth, ink }
}
type CoverProps = { book: Pick<Book, 'title' | 'author' | 'coverAssetId'> }
export function Cover({ book }: CoverProps) {
  return (
    <span className="cover" aria-hidden>
      <CoverArt book={book} />
    </span>
  )
}
export function CoverArt({ book: b }: CoverProps) {
  const { index, cloth, ink } = art(b)
  const images = useContext(Images)
  const src =
    b.coverAssetId && Object.hasOwn(images, b.coverAssetId) ? images[b.coverAssetId] : undefined
  const [failed, setFailed] = useState('')
  return src && src !== failed ? (
    <img
      loading="lazy"
      decoding="async"
      draggable={false}
      src={src}
      className="art"
      onError={() => setFailed(src)}
      alt=""
    />
  ) : (
    <span className={'printed design' + (index % 3)} style={{ backgroundColor: cloth, color: ink }}>
      <b>{b.title}</b>
      <i />
      <span>{b.author}</span>
    </span>
  )
}
export function Backdrop({ book: b }: { book: Book }) {
  const { index, cloth, ink } = art(b)
  return (
    <div className="heroArt">
      <svg className="art" viewBox="0 0 540 310" preserveAspectRatio="xMidYMid slice" aria-hidden>
        {index === 0 ? (
          <>
            <circle cx="115" cy="113" r="79" fill="#f3a05d" />
            <path d="M-25 129Q61 191 166 171T595 105V330H-25Z" fill="#df8a51" />
            <path d="M0 204Q122 214 203 174T574 236V330H0Z" fill="#c76638" />
            <path d="M0 290Q88 209 216 246T532 189V330H0Z" fill="#8f3928" />
            <path d="M0 295Q97 229 192 269T561 223V330H0Z" fill="#552526" />
          </>
        ) : (
          <>
            <circle cx="182" cy="162" r="132" fill={cloth} />
            <circle cx="104" cy="116" r="67" fill={ink} />
            <g transform="rotate(-27 200 150)">
              {Array.from({ length: 15 }, (_, i) => (
                <ellipse
                  key={i}
                  cx="188"
                  cy="150"
                  rx={152 + i * 10}
                  ry={27 + i * 8}
                  stroke={i < 6 ? ink : cloth}
                  strokeWidth="2"
                  fill="none"
                />
              ))}
            </g>
          </>
        )}
      </svg>
    </div>
  )
}
export function poster(b: Book) {
  const { cloth, index } = art(b)
  return CSS({
    '--cloth': cloth,
    '--poster':
      index === 0
        ? 'light-dark(#f5d5a9,#492d23)'
        : `light-dark(color-mix(in srgb,${cloth} 32%,#fff8ed),color-mix(in srgb,${cloth} 25%,#101418))`,
    '--poster-ink': index === 0 ? 'light-dark(#442519,#ffe6c3)' : 'light-dark(#1d252c,#fff0d9)',
  })
}
export function Caption({ book }: { book: Pick<Book, 'title' | 'author'> }) {
  return (
    <span className="identity">
      <b className="truncate">{book.title}</b>
      <span className="truncate">{book.author}</span>
    </span>
  )
}
export function Brand() {
  return (
    <div className="brand">
      <svg className="logo" viewBox="0 0 30 30" aria-hidden="true" fill="currentColor">
        <rect x="1" y="5" width="6" height="22" rx="1.4" />
        <rect x="9.5" y="2" width="6" height="25" rx="1.4" />
        <rect x="18" y="6" width="6" height="22" rx="1.4" transform="rotate(-14 18 6)" />
        <path d="M2 9h4M10.5 22h4M21 12l4-1" stroke="var(--nav)" strokeWidth="1.3" />
      </svg>
      <span>Bookshelf</span>
    </div>
  )
}
export function Drawer({
  title,
  back,
  close,
  children,
}: {
  title: string
  back?: () => void
  close: () => void
  children: ReactNode
}) {
  const ref = useRef<HTMLDialogElement>(null)
  const touch = useRef(0)
  useEffect(() => {
    const dialog = ref.current!
    dialog.showModal()
    return () => dialog.close()
  }, [])
  return (
    <dialog
      className="drawer"
      ref={ref}
      aria-label={title}
      onCancel={(e) => {
        e.preventDefault()
        close()
      }}
      onClick={(e) => {
        if (e.target === ref.current) {
          const r = e.currentTarget.getBoundingClientRect()
          if (e.clientX < r.left || e.clientY < r.top) close()
        }
      }}
    >
      <div
        className="drawerHead"
        onTouchStart={(e) => (touch.current = e.touches[0].clientY)}
        onTouchEnd={(e) => {
          if (e.changedTouches[0].clientY - touch.current > 65) close()
        }}
      >
        {back && <Tool icon="ArrowLeft" label="Back" onClick={back} />}
        <h2>{title}</h2>
        <Tool icon="X" label="Close" onClick={close} />
      </div>
      {children}
    </dialog>
  )
}
