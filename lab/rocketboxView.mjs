// node lab/rocketboxView.mjs <base url> <out dir> : fixed views of the trial.
import { mkdirSync } from 'node:fs'
import { chromium } from 'playwright'
const base = process.argv[2] || 'http://localhost:5173/',
  out = process.argv[3] || 'dist/review'
mkdirSync(out, { recursive: true })
const browser = await chromium.launch({
  executablePath: process.env.CHROMIUM_PATH || '/usr/bin/chromium',
  args: ['--enable-unsafe-swiftshader', '--no-sandbox'],
})
const page = await browser.newPage({ viewport: { width: 1500, height: 760 } })
const errors = []
page.on('pageerror', (e) => errors.push(e.message))
for (const [name, query] of [
  ['idle', 'clip=idle&t=1.5'],
  ['idle-side', 'clip=idle&t=1.5&yaw=70'],
  ['walk', 'clip=walk&t=0.45&yaw=35'],
  ['head', 'clip=idle&t=1.5&shot=head&yaw=15'],
]) {
  await page.goto(base + '?lab=rocketbox&' + query, { timeout: 90000 })
  await page.waitForFunction(() => document.documentElement.dataset.ready, null, { timeout: 120000 })
  await page.screenshot({ path: `${out}/rocketbox-${name}.png` })
}
console.log('errors', errors)
await browser.close()
