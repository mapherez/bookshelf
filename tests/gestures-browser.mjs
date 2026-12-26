import assert from 'node:assert/strict'

// Use actual touch input so native scrolling and the browser's click synthesis
// compete with our gesture handling just as they do on a phone.
export async function testGestures(page, tap, shots) {
  const cdp = await page.context().newCDPSession(page)
  async function swipe(x, y, dx, dy, cancel = false) {
    const send = (type, fraction) =>
      cdp.send('Input.dispatchTouchEvent', {
        type,
        touchPoints: fraction == null ? [] : [{ x: x + dx * fraction, y: y + dy * fraction }],
      })
    await send('touchStart', 0)
    for (let i = 1; i <= 5; i++) await send('touchMove', i / 5)
    const bounds = await page
      .locator('dialog[open], .navrail')
      .evaluateAll((nodes) => nodes.at(-1).getBoundingClientRect().toJSON())
    await send(cancel ? 'touchCancel' : 'touchEnd')
    return bounds
  }
  const sidebar = page.getByRole('complementary', { name: 'Library navigation' })
  const dialog = page.getByRole('dialog')
  const closed = () => dialog.waitFor({ state: 'detached' })
  const waitMenu = (open) =>
    page.waitForFunction((open) => {
      const r = document.querySelector('.navrail').getBoundingClientRect()
      return open ? Math.abs(r.x) < 1 : r.right <= 1
    }, open)
  const drag = async (delta) => {
    const h = await dialog.locator('.drawerHead').boundingBox()
    return swipe(120, h.y + 24, 0, delta)
  }
  const focusCheck = async () => {
    assert.equal(
      await dialog
        .getByRole('button', { name: 'Close', exact: true })
        .evaluate((el) => el === document.activeElement),
      false,
    )
  }

  await swipe(26, 100, 85, 0, true)
  await waitMenu(false)
  const midway = await swipe(26, 100, 148, 0)
  assert.ok(midway.x < 0 && midway.right > 0)
  await waitMenu(true)
  await sidebar.waitFor()
  await swipe(235, 130, -184, 0)
  await waitMenu(false)
  await sidebar.waitFor({ state: 'hidden' })

  // A swipe back through the books should take precedence over opening the menu.
  const rack = page.locator('.rack').first()
  const row = await rack.boundingBox()
  await rack.evaluate((el) => {
    el.scrollLeft = 260
  })
  const before = await rack.evaluate((el) => el.scrollLeft)
  assert.ok(before > 100)
  await swipe(32, row.y + row.height / 2, 160, 0)
  await page.waitForFunction((left) => document.querySelector('.rack').scrollLeft < left, before)
  assert.equal(await sidebar.isVisible(), false)
  await rack.evaluate((el) => {
    el.scrollLeft = 0
  })

  await tap('Open menu')
  await waitMenu(true)
  await tap('Settings')
  await page.getByRole('dialog', { name: 'Settings' }).waitFor()
  await focusCheck()
  const original = await dialog.boundingBox()
  await drag(-80)
  await page.waitForFunction(
    (h) => document.querySelector('dialog').offsetHeight > h + 40,
    original.height,
  )
  await page.getByRole('button', { name: 'Collapse panel' }).waitFor()
  await swipe(96, 510, 0, -200)
  await page.waitForFunction(() => document.querySelector('dialog').scrollTop > 0)
  await page.evaluate(() => {
    document.querySelector('dialog').scrollTop = 0
  })
  await tap('Collapse panel')
  await page.waitForFunction(
    (h) => Math.abs(document.querySelector('dialog').offsetHeight - h) < 2,
    original.height,
  )
  await drag(192)
  await closed()

  await tap('Add book')
  await focusCheck()
  await page.keyboard.press('Tab')
  await page.keyboard.press('Tab')
  assert.ok(
    await dialog
      .getByRole('button', { name: 'Close', exact: true })
      .evaluate(
        (el) => el.matches(':focus-visible') && getComputedStyle(el).outlineStyle !== 'none',
      ),
  )
  await page.getByLabel('Look up a book').fill('Example title')
  await drag(-135)
  await page.waitForFunction(
    () => document.querySelector('dialog').offsetHeight > innerHeight * 0.9,
  )
  assert.equal(await page.getByLabel('Look up a book').inputValue(), 'Example title')
  if (shots) await page.screenshot({ path: shots + '/add-expanded.png' })
  await drag(180)
  await closed()
  await tap('Open menu')
  await waitMenu(true)
  await tap('Close menu')
  await waitMenu(false)
  await cdp.detach()
  console.log(
    'Touch: edge drag, cancellation, menu dismissal, Settings scroll, panel expansion, focus and swipe close passed',
  )
}
