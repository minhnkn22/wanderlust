import { chromium } from 'playwright'
import { createServer } from 'vite'
import { existsSync, writeFileSync } from 'node:fs'
import assert from 'node:assert/strict'
const server = await createServer({
  server: { host: '127.0.0.1', port: 5286, hmr: false },
  logLevel: 'error',
})
await server.listen()
const browser = await chromium.launch({
  executablePath:
    process.env.CHROMIUM_PATH ||
    (existsSync('/usr/bin/chromium') ? '/usr/bin/chromium' : undefined),
  args: ['--enable-unsafe-swiftshader', '--disable-dev-shm-usage'],
})
try {
  const page = await browser.newPage()
  const errors = []
  page.on('pageerror', (e) => {
    console.error(e.stack)
    errors.push(e.message)
  })
  page.on('console', (m) => {
    if (m.type() === 'error') {
      console.error(m.text())
      errors.push(m.text())
    }
  })
  await page.route('**/canopy-review', (r) =>
    r.fulfill({
      contentType: 'text/html',
      body: '<!doctype html><body><script type="module" src="/lab/canopyScene.js"></script></body>',
    }),
  )
  await page.goto(server.resolvedUrls.local[0] + 'canopy-review', {
    timeout: 90000,
  })
  await page.waitForFunction(() => window.readyCanopy?.(), null, {
    timeout: 80000,
  })
  for (const [name, args] of Object.entries({
    palms: [0, 25, 7, 2],
    scrub: [50, 15, 3.1, 2],
    pine: [95, 21, 6.4, 2],
    close: [-3.2, 7, 9.5, 2],
  })) {
    const { image, ...meta } = await page.evaluate(
      (args) => window.canopy(...args),
      args,
    )
    assert.deepEqual(errors, [])
    assert.equal(meta.error, 0)
    assert(image.length > 13000)
    console.log(name, meta)
    if (process.env.REVIEW)
      writeFileSync(
        process.env.REVIEW + '/canopy-' + name + '.png',
        Buffer.from(image.split(',')[1], 'base64'),
      )
  }
} finally {
  await browser.close()
  await server.close()
}
