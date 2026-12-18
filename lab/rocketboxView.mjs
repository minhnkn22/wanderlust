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
  ['player', 'set=player&t=2.2&yaw=25'],
  ['player-head', 'set=player&t=2.2&yaw=15&shot=head'],
  ['player-classic', 'set=player&as=classic&t=2.2&yaw=25'],
  ['street-run', 'set=street&t=2.2&yaw=60&run=1'],
  ['street-sit-before', 'set=street&cast=off&t=2.2&yaw=55&sit=1'],
  ['street-sit', 'set=street&t=2.2&yaw=55&sit=1'],
  ['street-before', 'set=street&cast=off&t=2.2&yaw=25'],
  ['street-after', 'set=street&t=2.2&yaw=25'],
  ['street-before-side', 'set=street&cast=off&t=3.1&yaw=80'],
  ['street-after-side', 'set=street&t=3.1&yaw=80'],
  ['street-before-head', 'set=street&cast=off&t=2.2&yaw=15&shot=head'],
  ['street-after-head', 'set=street&t=2.2&yaw=15&shot=head'],
]) {
  await page.goto(base + '?lab=rocketbox&' + query, { timeout: 90000 })
  await page.waitForFunction(() => document.documentElement.dataset.ready, null, { timeout: 120000 })
  await page.screenshot({ path: `${out}/rocketbox-${name}.png` })
}
console.log('errors', errors)
await browser.close()
