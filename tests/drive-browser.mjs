import assert from 'node:assert/strict'
import { testLibrary } from './testLibrary.ts'

export async function testSync(browser, address, errors, shots) {
  const files = new Map()
  let writes = 0
  let unauthorized = false
  async function connect(mobile) {
    const context = await browser.newContext({
      viewport: { width: mobile ? 375 : 1240, height: 812 },
    })
    const page = await context.newPage()
    page.on('pageerror', (error) => errors.push(error.message))
    page.setDefaultTimeout(7500)
    await context.route('**/runtime-config.js', (route) =>
      route.fulfill({
        contentType: 'text/javascript',
        body: 'window.bookshelfClientId = "test.apps.googleusercontent.com"',
      }),
    )
    await context.route('https://accounts.google.com/**', (route) =>
      route.fulfill({
        contentType: 'text/javascript',
        body: `window.google={accounts:{oauth2:{initTokenClient:({callback,scope})=>({
        requestAccessToken:()=>callback({scope,access_token:"test-token",expires_in:3600})
      })}}}`,
      }),
    )
    await context.route('https://openidconnect.googleapis.com/**', (route) =>
      route.fulfill({ json: { sub: 'fake-id', email: 'reader@example.com' } }),
    )
    await context.route('https://www.googleapis.com/**', (route) => {
      const req = route.request()
      const url = new URL(req.url())
      assert.equal(req.headers().authorization, 'Bearer test-token')
      if (unauthorized) return route.fulfill({ status: 401 })
      const q = url.searchParams.get('q')
      if (q) {
        assert.equal(url.searchParams.get('spaces'), 'appDataFolder')
        const id = q.split("'")[3]
        const file = files.get(id)
        return route.fulfill({ json: { files: file ? [{ id, version: file.version }] : [] } })
      }
      let id = decodeURIComponent(url.pathname.split('/').at(-1))
      if (req.method() === 'GET')
        return route.fulfill({ body: files.get(id).bytes, contentType: files.get(id).type })
      let bytes = req.postDataBuffer()
      let type = req.headers()['content-type']
      if (req.method() === 'POST') {
        const boundary = type.split('boundary=')[1]
        const parts = bytes.toString('latin1').split('--' + boundary)
        const meta = JSON.parse(parts[1].split('\r\n\r\n')[1])
        assert.deepEqual(meta.parents, ['appDataFolder'])
        id = meta.name
        type = meta.mimeType
        bytes = Buffer.from(parts[2].slice(parts[2].indexOf('\r\n\r\n') + 4, -2), 'latin1')
      }
      const version = String(++writes)
      files.set(id, { version, bytes, type })
      return route.fulfill({ json: { id, version } })
    })
    await page.goto(address)
    const click = (name) => page.getByRole('button', { name, exact: true }).first().click()
    async function settings() {
      if (mobile) await click('Open menu')
      await click('Library & backup')
    }
    const synced = () => page.locator('.syncCard strong').filter({ hasText: 'Synced' }).waitFor()
    await settings()
    if (!mobile) {
      const guest = testLibrary()
      guest.doc.libraryData.bookcases[0].shelves[0].books[0].coverAssetId = 'test-cover'
      guest.images['test-cover'] =
        'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII='
      page.once('dialog', (d) => d.accept())
      await page.locator('.backup input[type=file]').setInputFiles({
        name: 'guest.json',
        mimeType: 'application/json',
        buffer: Buffer.from(JSON.stringify(guest)),
      })
      await page.getByRole('heading', { name: 'Living Room' }).waitFor()
      await settings()
    }
    await click('Connect Google Drive')
    await synced()
    return { page, context, settings, click, synced }
  }
  const pc = await connect(false)
  const read = () => JSON.parse(files.get('library.json').bytes.toString())
  assert.equal(writes, 0, 'connecting an empty account must not upload guest data or empty files')
  pc.page.once('dialog', (d) => d.accept())
  await pc.click('Merge guest library')
  await pc.page.locator('.cloudLink').filter({ hasText: 'Changes pending' }).waitFor()
  await pc.page.locator('.cloudLink').filter({ hasText: 'Synced' }).waitFor({ timeout: 11000 })
  assert.equal(read().libraryData.bookcases.length, 2)
  const before = writes
  const phone = await connect(true)
  assert.equal(writes, before)
  if (shots) await phone.page.screenshot({ path: shots + '/sync.png' })
  await phone.click('Close')
  const book = phone.page.locator('.volume[title^="Dune"]')
  await book.locator('img[src^="data:image/png"]').waitFor()
  await phone.context.setOffline(true)
  await book.click()
  await phone.page.locator('.detail select').selectOption({ label: 'Done' })
  await phone.click('Close')
  await phone.page.reload()
  await book.waitFor()
  await phone.settings()
  await phone.page.locator('.syncCard').getByText('Offline').waitFor()
  await phone.context.setOffline(false)
  await phone.synced()
  assert.equal(
    read()
      .libraryData.bookcases.flatMap((r) => r.shelves.flatMap((s) => s.books))
      .find((b) => b.title === 'Dune').status,
    'Done',
  )
  await pc.page.reload()
  await pc.page.locator('.cloudLink').filter({ hasText: 'Synced' }).waitFor()
  await pc.page.locator('.volume[title^="Dune"]').click()
  assert.equal(await pc.page.locator('.detail select').inputValue(), 'Done')
  await pc.click('Close')
  unauthorized = true
  await phone.click('Sync now')
  await phone.page.getByRole('button', { name: 'Reconnect to Google Drive' }).waitFor()
  unauthorized = false
  await phone.click('Reconnect to Google Drive')
  await phone.synced()
  // The controlled switch reflects the committed IndexedDB setting.
  const toggle = phone.page.getByRole('checkbox', { name: 'Sync automatically' })
  await toggle.click()
  const manual = () =>
    phone.page.locator('.syncCard strong').filter({ hasText: 'Auto-sync off' }).waitFor()
  await manual()
  assert.equal(await toggle.isChecked(), false)
  const beforeRestore = writes
  phone.page.once('dialog', (d) => d.accept())
  await phone.click('Restore previous Drive backup')
  await phone.page.locator('.backup').waitFor({ state: 'hidden' })
  await book.click()
  assert.equal(await phone.page.locator('.detail select').inputValue(), 'Reading')
  await phone.click('Close')
  await phone.settings()
  await phone.page.locator('.syncCard').getByText('Changes pending').waitFor()
  assert.equal(writes, beforeRestore)
  await phone.click('Sync now')
  await manual()
  assert.equal(read().libraryData.bookcases[0].shelves[0].books[0].status, 'Reading')
  await phone.click('Disconnect and return to guest')
  await phone.page.getByText('Create your first bookcase').waitFor()
  await pc.settings()
  await pc.click('Disconnect and return to guest')
  await pc.page.locator('.volume[title^="Dune"]').click()
  assert.equal(await pc.page.locator('.detail select').inputValue(), 'Reading')
  await pc.context.close()
  await phone.context.close()
  console.log(
    'Isolated browsers: Drive simulation, guest opt-in, auto-push, covers, offline edits, refresh, reauthorization, previous backup, manual sync and logout passed',
  )
}
