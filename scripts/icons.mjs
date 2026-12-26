import { chromium } from 'playwright-core'
import { readFile } from 'node:fs/promises'
const svg = await readFile('public/mark.svg', 'utf8')
const browser = await chromium.launch({ channel: process.env.CHROME_CHANNEL || 'chrome' })
try {
  for (const [name, size, kind] of [
    ['icon-192', 192, 'any'],
    ['icon-512', 512, 'any'],
    ['maskable-512', 512, 'maskable'],
    ['apple-touch-icon', 180, 'apple'],
  ]) {
    const page = await browser.newPage({ viewport: { width: size, height: size } })
    await page.setContent('<style>body{margin:0}svg{display:block;width:100%}</style>' + svg)
    await page.evaluate((kind) => {
      if (kind !== 'any') document.querySelector('svg > rect').removeAttribute('rx')
      if (kind === 'maskable')
        document.querySelector('use').setAttribute('transform', 'translate(26 26) scale(.9)')
    }, kind)
    await page.screenshot({ path: 'public/' + name + '.png', omitBackground: true })
    await page.close()
  }
} finally {
  await browser.close()
}
