import { testGestures } from './gestures-browser.mjs'
import { testScanner } from './scan-browser.mjs'
import { testSync } from './drive-browser.mjs'
import { testLibrary } from './testLibrary.ts'
import { chromium } from 'playwright-core'
import { preview } from 'vite-plus'
import { mkdir } from 'node:fs/promises'
import path from 'node:path'
import assert from 'node:assert/strict'
const dir = path.resolve('AUDIT/react')
const screenshots = process.env.BOOKSHELF_SCREENSHOTS === '1'
await mkdir(dir, { recursive: true })
process.env.TMPDIR = dir
const server = await preview({ preview: { host: '127.0.0.1', port: 0, open: false } })
let browser
try {
  browser = await chromium.launch({
    channel: process.env.CHROME_CHANNEL || 'chrome',
    headless: true,
  })
  const context = await browser.newContext({ viewport: { width: 1365, height: 870 } })
  const page = await context.newPage()
  const errors = []
  page.setDefaultTimeout(4000)
  page.on('pageerror', (e) => {
    errors.push(e.message)
    console.error(e.message)
  })
  async function shot(name) {
    await page.waitForTimeout(140)
    if (screenshots) await page.screenshot({ path: path.join(dir, name + '.png') })
    const overflow = await page.evaluate(() =>
      [
        ...document.querySelectorAll(
          'button,.navrail,.shelfTitle,.titlebar,.entry,.field,dialog,.actions,.header,.phonebar,.readingState',
        ),
      ]
        .filter(
          (el) =>
            el.clientWidth &&
            !el.closest('.rack') &&
            (el.scrollWidth > el.clientWidth + 4 ||
              el.getBoundingClientRect().right > innerWidth + 2),
        )
        .map((e) => [e.className, e.clientWidth, e.scrollWidth]),
    )
    if (overflow.length) console.log(name, overflow.slice(0, 4))
  }
  const click = (name) => page.getByRole('button', { name, exact: true }).first().click()
  const pick = (key, value) =>
    page
      .locator('dialog')
      .getByRole('combobox', { name: key, exact: true })
      .selectOption({ label: value })
  const test = async (title) =>
    page.getByRole('heading', { name: title, exact: true }).first().waitFor()
  const screen = async (width) => page.setViewportSize({ width, height: 844 })
  await page.goto(server.resolvedUrls.local[0])
  async function importTestLibrary(target, library) {
    await target.getByRole('button', { name: 'Settings' }).click()
    target.once('dialog', (dialog) => dialog.accept())
    await target.locator('.backup input').setInputFiles({
      name: 'test.json',
      mimeType: 'application/json',
      buffer: Buffer.from(JSON.stringify(library)),
    })
    await target.getByRole('heading', { name: 'Living Room' }).waitFor()
  }
  await test('Create your first bookcase')
  await page.evaluate(async () => {
    await navigator.serviceWorker.ready
  })
  // Incognito profiles cannot install apps. Check a temporary, non-incognito profile.
  const installProfile = await chromium.launchPersistentContext('', {
    channel: process.env.CHROME_CHANNEL || 'chrome',
    headless: true,
  })
  try {
    const installPage = await installProfile.newPage()
    await installPage.goto(server.resolvedUrls.local[0])
    await installPage.evaluate(async () => {
      await navigator.serviceWorker.ready
    })
    const cdp = await installProfile.newCDPSession(installPage)
    const manifest = await cdp.send('Page.getAppManifest')
    assert.deepEqual(manifest.errors, [])
    assert.equal(JSON.parse(manifest.data).display, 'standalone')
    assert.deepEqual((await cdp.send('Page.getInstallabilityErrors')).installabilityErrors, [])
    console.log('Chrome installability and manifest passed')
  } finally {
    await installProfile.close()
  }
  await context.setOffline(true)
  await page.reload()
  await test('Create your first bookcase')
  assert.equal(await page.locator('.volume, .bookshelf').count(), 0)
  await page.locator('main').getByRole('button', { name: 'New bookcase' }).click()
  await page.getByLabel('Bookcase name').fill('My first bookcase')
  await click('Create bookcase')
  await test('My first bookcase')
  await page.reload()
  await test('My first bookcase')
  assert.equal(await page.locator('.volume').count(), 0)
  await context.setOffline(false)
  await importTestLibrary(page, testLibrary())
  await shot('desktop')
  const racks = page.locator('.rack')
  await racks
    .nth(0)
    .locator('.volume')
    .first()
    .dragTo(racks.nth(1).locator('.volume').first(), { targetPosition: { x: 4, y: 40 } })
  await racks.nth(1).locator('.marked[title^="Dune"]').waitFor()
  await racks
    .nth(1)
    .locator('.marked')
    .dragTo(racks.nth(0).locator('.volume').first(), { targetPosition: { x: 4, y: 40 } })
  await racks.nth(0).locator('.marked[title^="Dune"]').waitFor()
  await page.locator('.position').click()
  await click('Spines')
  await page.locator('.spine').first().waitFor()
  await shot('spines')
  await click('Switch to dark mode')
  await click('Covers')
  await page.locator('.volume').first().click()
  await shot('book')
  await click('Close')
  await click('Reading')
  await shot('reading')
  await click('Next book')
  await click('Living Room')
  await click('Grid')
  await shot('grid')
  await click('List')
  await shot('list')
  await click('Shelves')
  await click('Switch to light mode')
  await screen(390)
  await shot('mobile')
  await click('Open menu')
  await shot('menu')
  await click('Close menu')
  await click('Search books')
  await page.getByLabel('Search all books').fill('traveler')
  await page.locator('.entryStart').click()
  await shot('phoneBook')
  await click('Show on shelf')
  await page.locator('.marked').waitFor()
  await shot('located')
  assert.match(await page.locator('.marked').getAttribute('title'), /Traveler/)
  await page.locator('.marked').click()
  await page.locator('.detail select').selectOption({ label: 'Reading' })
  await click('Move')
  await shot('moving')
  await pick('Bookcase', 'Study')
  await pick('Shelf', 'Shelf 2')
  await pick('Position', '1 · First')
  await click('Save changes')
  await test('Study')
  await click('Add book')
  await click('Enter manually')
  await page.getByLabel('Title', { exact: true }).fill('Test Book')
  await page.getByLabel('Author', { exact: true }).fill('Test Author')
  await page.getByLabel('Notes').fill('A private note')
  await page.locator('input[type=file]').setInputFiles({
    name: 'cover.png',
    mimeType: 'image/png',
    buffer: Buffer.from(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
      'base64',
    ),
  })
  await page.locator('.upload img').waitFor()
  await shot('edit')
  await page.locator('dialog button.solid').click()
  await page.locator('[title="Test Book — Test Author"]').waitFor()
  await context.setOffline(true)
  await page.reload()
  await test('Study')
  await page.locator('[title="Test Book — Test Author"]').click()
  await page.getByText('A private note').waitFor()
  assert.match(await page.locator('.detail img').getAttribute('src'), /^data:image\/png/)
  await click('Edit book')
  await page.getByLabel('Title', { exact: true }).fill('Updated Book')
  await click('Save changes')
  await page.locator('[title="Updated Book — Test Author"]').click()
  page.once('dialog', (d) => d.accept())
  await click('Delete book')
  await page.locator('dialog').waitFor({ state: 'detached' })
  assert.equal(await page.locator('[title="Updated Book — Test Author"]').count(), 0)
  await click('Open menu')
  await click('New bookcase')
  await page.getByLabel('Bookcase name').fill('Guest Room')
  await shot('icons')
  await click('Castle')
  await click('Create bookcase')
  await test('Guest Room')
  await click('Add shelf')
  await click('Manage Shelf 4')
  await click('Move up')
  await click('Manage bookcase')
  await page.locator('dialog [aria-label="Castle"][aria-pressed=true]').waitFor()
  await click('Rocket')
  await page.getByLabel('Bookcase name').fill('Guest Office')
  await click('Save changes')
  await test('Guest Office')
  await click('Open menu')
  await click('Living Room')
  await screen(320)
  await shot('small')
  await click('List')
  await shot('smallList')
  await click('Reading')
  await shot('smallReading')
  await click('Open menu')
  await click('Settings')
  await shot('backup')
  await click('Manage covers')
  await page.getByText('Unused cover', { exact: true }).waitFor()
  page.once('dialog', (d) => d.accept())
  await click('Delete unused (1)')
  await page.getByText('0 local covers · 0 B').waitFor()
  await click('Back')
  const downloaded = page.waitForEvent('download')
  await click('Export backup')
  const file = await (await downloaded).path()
  await click('Close')
  await click('Open menu')
  await click('Settings')
  page.once('dialog', (d) => d.accept())
  await page.locator('.backup input').setInputFiles(file)
  await test('Living Room')
  await page.reload()
  await test('Living Room')
  await context.setOffline(false)
  await click('Open menu')
  await click('Guest Office')
  await click('Manage bookcase')
  await page.locator('dialog [aria-label="Rocket"][aria-pressed=true]').waitFor()
  await click('Close')
  await click('Add book')
  await click('Enter manually')
  await page.getByLabel('Title', { exact: true }).fill('URL Book')
  await page.getByLabel('Author', { exact: true }).fill('Someone')
  await click('Import from URL')
  await page.route('https://images.example/**', (route) =>
    route.request().url().endsWith('.png')
      ? route.fulfill({
          contentType: 'image/png',
          headers: { 'Access-Control-Allow-Origin': '*' },
          body: Buffer.from(
            'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
            'base64',
          ),
        })
      : route.fulfill({
          contentType: 'text/html',
          headers: { 'Access-Control-Allow-Origin': '*' },
          body: 'Not an image',
        }),
  )
  await page.getByLabel('Cover URL').fill('https://images.example/page')
  await click('Import cover')
  await page.locator('dialog [role=alert]').waitFor()
  await page.getByLabel('Cover URL').fill('https://images.example/image.png')
  await shot('url')
  await click('Import cover')
  await page.getByAltText('Selected cover').waitFor()
  await page.locator('dialog button.solid').click()
  await page.locator('[title="URL Book — Someone"]').waitFor()
  await context.setOffline(true)
  await page.reload()
  await page.locator('[title="URL Book — Someone"] img[src^="data:image/png"]').waitFor()
  await click('Open menu')
  await click('Settings')
  await click('Manage covers')
  await shot('coverManager')
  assert.equal(await page.locator('.files .danger').count(), 0)
  page.once('dialog', (d) => d.accept())
  await click('Delete cover for URL Book')
  await page.getByText('0 local covers · 0 B').waitFor()
  await click('Close')
  await page.reload()
  await page.locator('[title="URL Book — Someone"] .printed').waitFor()

  const big = testLibrary()
  const room = big.doc.libraryData.bookcases[0]
  big.doc.libraryData.bookcases = [room]
  big.settings.selected = room.id
  big.settings.view = 'grid'
  room.shelves = [room.shelves[0]]
  const shelf = room.shelves[0]
  shelf.books = Array.from({ length: 500 }, (_, i) => ({
    ...shelf.books[0],
    id: 'id' + i,
    title: 'Test ' + i,
    author: 'Example',
    position: i,
    status: 'Done',
    coverAssetId: 'image' + i,
  }))
  big.images = Object.fromEntries(
    shelf.books.map((b) => [
      b.coverAssetId,
      'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
    ]),
  )
  await click('Open menu')
  await click('Settings')
  page.once('dialog', (d) => d.accept())
  await page.locator('.backup input').setInputFiles({
    name: '500.json',
    mimeType: 'application/json',
    buffer: Buffer.from(JSON.stringify(big)),
  })
  for (const selector of ['.tile', '.entryStart']) {
    if (selector === '.entryStart') await click('List')
    const rows = page.locator(selector)
    await rows.first().locator('img').waitFor()
    assert.equal(await rows.count(), 500)
    assert.equal(await page.getByLabel('Next page').count(), 0)
    const counts = []
    for (const n of [0, 250, 499, 0]) {
      await rows.nth(n).scrollIntoViewIfNeeded()
      await rows.nth(n).locator('img').waitFor()
      if (n === 499) assert.equal(await rows.first().locator('img').count(), 0)
      counts.push(await page.locator('.collection img').count())
      assert.ok(counts.at(-1) < 100)
      if (n === 499) {
        await rows.nth(n).click()
        await test('Test 499')
        await click('Close')
      }
    }
    console.log(selector, '500 books, mounted covers at start/middle/end/start', counts)
  }
  await context.setOffline(false)
  const phone = await browser.newPage({
    viewport: { width: 320, height: 680 },
    hasTouch: true,
    isMobile: true,
  })
  phone.on('pageerror', (e) => errors.push(e.message))
  phone.setDefaultTimeout(4000)
  await phone.goto(server.resolvedUrls.local[0])
  const tap = (label) => phone.getByRole('button', { name: label, exact: true }).first().tap()
  await phone.getByRole('heading', { name: 'Create your first bookcase' }).waitFor()
  await tap('Open menu')
  await importTestLibrary(phone, testLibrary())
  await testGestures(phone, tap, screenshots ? dir : null)
  await tap('Open menu')
  await phone.locator('.navrail').getByRole('button', { name: 'Reading', exact: true }).tap()
  await phone
    .locator('.feature')
    .dispatchEvent('touchstart', { touches: [{ identifier: 1, clientX: 240, clientY: 200 }] })
  await phone
    .locator('.feature')
    .dispatchEvent('touchend', { changedTouches: [{ identifier: 1, clientX: 50, clientY: 200 }] })
  await phone.locator('.featuredText h2').filter({ hasText: 'Solaris' }).waitFor()
  await tap('Library')
  await tap('Next books on Shelf 1')
  await phone.waitForTimeout(600)
  assert.ok(
    await phone
      .locator('.rack')
      .first()
      .evaluate((r) => r.scrollLeft > 100),
  )
  if (screenshots) await phone.screenshot({ path: path.join(dir, 'touch.png') })
  await phone.route('https://openlibrary.org/search.json*', (route) =>
    route.fulfill({ json: { docs: [{ title: 'Test Result', author_name: ['Example'] }] } }),
  )
  await phone.route('https://covers.openlibrary.org/**', (route) => route.fulfill({ status: 404 }))
  await tap('Add book')
  await phone.getByLabel('Look up a book').fill('1234567890')
  await tap('Look up ISBN on Open Library')
  await phone.locator('dialog button.solid').tap()
  await phone.locator('[title="Test Result — Example"]').waitFor()
  await testScanner(phone, tap, screenshots ? dir : null)
  await testSync(browser, server.resolvedUrls.local[0], errors, screenshots ? dir : null)
  assert.deepEqual(errors, [])
  console.log('Desktop, mobile, shelf placement, editing, offline reload and empty library passed')
} finally {
  await browser?.close()
  await server.close()
}
