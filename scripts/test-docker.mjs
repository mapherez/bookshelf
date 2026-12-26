import { execFileSync } from 'node:child_process'
import assert from 'node:assert/strict'
import { randomUUID } from 'node:crypto'
const id = 'bookshelf-test-' + randomUUID()
const client = '123-test.apps.googleusercontent.com'
function compose(...args) {
  return execFileSync(
    'docker',
    ['compose', '-p', id, '-f', 'compose.yaml', '-f', 'compose.local.yaml', ...args],
    {
      env: {
        ...process.env,
        APP_IMAGE_TAG: id,
        APP_PORT: '127.0.0.1:0',
        GOOGLE_DRIVE_CLIENT_ID: client,
      },
      encoding: 'utf8',
      stdio: ['ignore', 'pipe', 'inherit'],
    },
  )
}
try {
  compose('up', '--build', '--wait', '--wait-timeout', '90')
  const host = compose('port', 'app', '8080').trim()
  assert.match(host, /^127\.0\.0\.1:\d+$/)
  const get = async (path) => {
    const response = await fetch('http://' + host + path)
    assert.equal(response.status, 200, path)
    return response.text()
  }
  const index = await get('/')
  assert.match(index, /manifest.webmanifest/)
  assert.ok((await get('/runtime-config.js')).includes(client))
  assert.ok((await get('/sw.js')).includes('bookshelf-'))
  const manifest = JSON.parse(await get('/manifest.webmanifest'))
  for (const icon of manifest.icons) await get(icon.src)
  const bundle = index.match(/src="(\/assets\/[^"]+.js)"/)[1]
  assert.ok((await get(bundle)).length > 10000)
  for (const path of ['/.env', '/AUDIT/', '/src/main.tsx'])
    assert.equal((await fetch('http://' + host + path)).status, 404)
  console.log('Compose, runtime OAuth, static app and PWA assets passed.')
} finally {
  compose('down', '--rmi', 'all')
}
