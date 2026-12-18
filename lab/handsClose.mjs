// node lab/handsClose.mjs <out dir> : close views of the held drink, for lab/people.md.
import { mkdirSync } from 'node:fs'
import { chromium } from 'playwright'
import { createServer } from 'vite'
const out = process.argv[2] || 'dist/review/hands'
mkdirSync(out, { recursive: true })
const server = await createServer({ server: { hmr: false, port: 5084, host: '127.0.0.1' }, logLevel: 'error' })
await server.listen()
const browser = await chromium.launch({
  executablePath: process.env.CHROMIUM_PATH || undefined,
  args: ['--enable-unsafe-swiftshader', '--disable-dev-shm-usage'],
})
const page = await browser.newPage({ viewport: { width: 700, height: 700 } })
const only = process.env.ONLY && new RegExp(process.env.ONLY)
try {
  for (const who of ['pf', 'pm'])
    for (const kind of ['coffee', 'water'])
      for (const [name, query, frame] of [
        ['carry', '', '1.2,0.42'],
        ['sip', '&act=0.52', '1.62,0.5'],
      ])
        for (const yaw of [-75, -20, 40]) {
          const id = `${who}-${kind}-${name}-${yaw}`
          if (only && !only.test(id)) continue
          for (const off of process.env.BEFORE ? [true, false] : [false]) {
            await page.goto(
              `${server.resolvedUrls.local[0]}?lab=rocketbox&set=player&one=1&as=${who}&carry=${kind}${query}&t=2.2&yaw=${yaw}&frame=${frame},${(-0.2 * Math.cos((yaw * Math.PI) / 180) + 0.25 * Math.sin((yaw * Math.PI) / 180)).toFixed(2)}${off ? '&hold=off&play=1' : ''}`,
            )
            await page.waitForFunction(() => document.documentElement.dataset.ready)
            if (off) await page.waitForTimeout(700)
            await page.screenshot({ path: `${out}/close-${off ? 'before' : 'after'}-${id}.png` })
          }
        }
} finally {
  await browser.close()
  await server.close()
}
