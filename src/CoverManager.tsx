import { useState } from 'react'
import { coverUsage, type Library } from './library'
import { count, Icon, Tool } from './ui'

function bytes(data: string) {
  const size = data.length - data.indexOf(',') - 1
  return (size * 3) / 4 - (data.endsWith('==') ? 2 : data.endsWith('=') ? 1 : 0)
}
function size(n: number) {
  if (n < 1024) return n + ' B'
  if (n < 1024 ** 2) return Math.round(n / 1024) + ' KB'
  return (n / 1024 ** 2).toFixed(1) + ' MB'
}
export function CoverManager({
  library,
  remove,
}: {
  library: Library
  remove: (ids: Set<string>) => Promise<boolean>
}) {
  const [busy, setBusy] = useState(false)
  const usage = coverUsage(library.doc)
  const files = Object.entries(library.images)
    .map(([id, data]) => ({
      id,
      data,
      books: usage.get(id) ?? [],
      length: bytes(data),
    }))
    .sort((a, b) => a.books.length - b.books.length || b.length - a.length)
  const unused = files.filter((f) => !f.books.length)
  async function erase(selected: typeof files) {
    const books = selected.flatMap((f) => f.books)
    const question = books.length
      ? 'Delete this local cover? ' +
        count(books.length) +
        ' will switch to the default cover. The books will stay in your library.'
      : 'Delete ' +
        selected.length +
        ' unused cover' +
        (selected.length === 1 ? '' : 's') +
        ' from this device?'
    if (!confirm(question)) return
    setBusy(true)
    try {
      await remove(new Set(selected.map((f) => f.id)))
    } finally {
      setBusy(false)
    }
  }
  return (
    <div className="manage files">
      <div>
        <h3>
          {files.length} local {files.length === 1 ? 'cover' : 'covers'} ·{' '}
          {size(files.reduce((sum, f) => sum + f.length, 0))}
        </h3>
        <p>Only imported images in this library are shown. Generated covers use no image files.</p>
      </div>
      {!!unused.length && (
        <button className="secondary danger" disabled={busy} onClick={() => erase(unused)}>
          <Icon name="Trash2" /> Delete unused ({unused.length})
        </button>
      )}
      {files.map((f, i) => {
        const title = f.books.map((b) => b.title).join(', ') || 'Unused cover'
        return (
          <div key={f.id} className="coverFile">
            <img loading="lazy" decoding="async" alt="" src={f.data} />
            <div>
              <b>{title}</b>
              <p>
                {f.data.slice(11, f.data.indexOf(';')).toUpperCase()} · {size(f.length)}
              </p>
            </div>
            <Tool
              icon="Trash2"
              label={
                f.books.length ? 'Delete cover for ' + title : 'Delete unused cover ' + (i + 1)
              }
              disabled={busy}
              onClick={() => erase([f])}
            />
          </div>
        )
      })}
    </div>
  )
}
