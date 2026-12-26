import { readdir, readFile, writeFile } from 'node:fs/promises'
import { createHash } from 'node:crypto'
const files = (await readdir('dist', { recursive: true, withFileTypes: true })).filter(
  (f) => f.isFile() && f.name !== 'sw.js',
)
const resources = []
const hash = createHash('sha256')
for (const f of files) {
  const path = f.parentPath + '/' + f.name
  resources.push(path.slice(4).replaceAll('\\', '/'))
  hash.update(path).update(await readFile(path))
}
const worker = await readFile('scripts/worker.js', 'utf8')
await writeFile(
  'dist/sw.js',
  'const version="bookshelf-' +
    hash.update(worker).digest('hex').slice(0, 16) +
    '", resources=' +
    JSON.stringify(resources) +
    ';\n' +
    worker,
)
