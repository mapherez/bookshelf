import assert from 'node:assert/strict'

// Fixed EAN-13 modules. Feed pixels to the actual decoder via a synthetic camera.
const dune =
  '10101110110001001010011101000110011101001100101010110011010001001101100100010011001101110100101'
const product =
  '10100011010100111010111101111010001001011001101010100001010000101000010111010010000101100110101'
const otherBook =
  '10101110110010111011001100100110100001010001101010100111010100001000100100100011101001010000101'

export async function testScanner(phone, tap, screenshots) {
  const requests = []
  await phone.route('https://openlibrary.org/search.json*', (route) => {
    requests.push(new URL(route.request().url()).searchParams.get('q'))
    return route.fulfill({ json: { docs: [{ title: 'Dune', author_name: ['Frank Herbert'] }] } })
  })
  await phone.route('https://covers.openlibrary.org/b/isbn/9780441172719-L.jpg*', (route) =>
    route.fulfill({
      contentType: 'image/png',
      body: Buffer.from(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
        'base64',
      ),
    }),
  )
  await phone.evaluate(() => {
    const canvas = document.createElement('canvas')
    canvas.width = 640
    canvas.height = 480
    const ctx = canvas.getContext('2d')
    let bits = ''
    window.showBarcode = (bars) => {
      bits = bars
    }
    function draw() {
      ctx.fillStyle = '#fff'
      ctx.fillRect(0, 0, 640, 480)
      ctx.fillStyle = '#111'
      for (let i = 0; i < bits.length; i++) {
        if (bits[i] === '1') ctx.fillRect(82 + i * 5, 160, 5, 160)
      }
    }
    Object.defineProperty(navigator, 'mediaDevices', { value: {} })
    navigator.mediaDevices.getUserMedia = async (options) => {
      if (!options.video || options.audio) throw Error('Expected video only')
      const stream = canvas.captureStream(15)
      window.testTrack = stream.getVideoTracks()[0]
      const track = window.testTrack
      const refresh = () => {
        if (track.readyState === 'ended') return
        draw()
        requestAnimationFrame(refresh)
      }
      refresh()
      return stream
    }
  })
  const paint = (bits) => phone.evaluate((bars) => window.showBarcode(bars), bits)
  const stopped = () => phone.waitForFunction(() => window.testTrack?.readyState === 'ended')
  await tap('Add book')
  await paint(dune.slice(0, -10) + '1001000101') // Invalid check digit.
  await tap('Scan barcode')
  await phone.getByText('Fit the full barcode', { exact: false }).waitFor()
  await phone.waitForFunction(() => document.querySelector('video')?.currentTime > 0.4)
  if (screenshots) await phone.screenshot({ path: screenshots + '/scanner.png', scale: 'css' })
  await paint(product)
  await phone.getByText('This barcode is not an ISBN.', { exact: false }).waitFor()
  assert.deepEqual(requests, [])
  await paint(dune)
  await phone.getByLabel('Title', { exact: true }).waitFor()
  await stopped()
  assert.deepEqual(requests, ['isbn:9780441172719'])
  assert.equal(await phone.getByLabel('Author', { exact: true }).inputValue(), 'Frank Herbert')
  assert.equal(await phone.getByLabel('ISBN (optional)').inputValue(), '9780441172719')
  await phone.locator('.upload img[src^="data:image/png"]').waitFor()
  await tap('Close')
  await phone.context().setOffline(true)
  await tap('Add book')
  await paint(otherBook)
  await tap('Scan barcode')
  await phone.getByText('ISBN scanned.', { exact: false }).waitFor()
  await stopped()
  assert.equal(await phone.getByLabel('Look up a book').inputValue(), '9791234567896')
  assert.equal(requests.length, 1)
  await phone.context().setOffline(false)
  await tap('Close')
  await tap('Add book')
  await paint('')
  await tap('Scan barcode')
  await phone.waitForFunction(() => window.testTrack.readyState === 'live')
  await tap('Cancel scan')
  await stopped()
  await phone.evaluate(() => {
    navigator.mediaDevices.getUserMedia = async () => {
      throw new DOMException('Denied', 'NotAllowedError')
    }
  })
  await tap('Scan barcode')
  await phone.getByRole('alert').filter({ hasText: 'Camera access' }).waitFor()
  await phone.getByLabel('Look up a book').fill('9780441172719')
  await tap('Enter manually')
  assert.equal(await phone.getByLabel('ISBN (optional)').inputValue(), '9780441172719')
  await tap('Close')
  console.log(
    'Mobile barcode: EAN-13 decoding, non-book rejection, lookup, cleanup and camera denial passed',
  )
}
