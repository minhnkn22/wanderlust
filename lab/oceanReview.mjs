import assert from 'node:assert/strict'
import { existsSync, writeFileSync } from 'node:fs'
import { chromium } from 'playwright'
import { createServer } from 'vite'
const server = await createServer({
  server: { host: '127.0.0.1', port: 5267, hmr: false },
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
    errors.push(e.message)
    console.error(e.stack)
  })
  page.on('console', (m) => {
    if (m.type() === 'error') {
      errors.push(m.text())
      console.error(m.text())
    }
  })
  await page.route('**/ocean-review', (r) =>
    r.fulfill({
      contentType: 'text/html',
      body: '<!doctype html><body><script type="module" src="/lab/oceanScene.js"></script></body>',
    }),
  )
  await page.goto(server.resolvedUrls.local[0] + 'ocean-review', {
    timeout: 90000,
  })
  await page.waitForFunction(() => window.previewReady?.(), null, {
    timeout: 60000,
  })
  let old
  for (const [name, args] of Object.entries({
    night: [506700, 19.07, 300, 1, 1],
    sur: [503735, 14, 300, 1, 1],
    sand: [15502, 14, 300, 1, 1],
    wash: [15502, 14, 301.8, 1, 1],
    zuma: [32841, 14, 302, 1, 1],
    gold: [15502, 17.7, 304, 1, 1],
    storm: [691000, 16, 305, 2, 3],
  })) {
    const { image, ...meta } = await page.evaluate(
      (args) => window.frameOcean(...args),
      args,
    )
    console.log(name, meta)
    assert.equal(meta.gl, 0)
    assert(meta.rgb[2] > 8, 'blank sea')
    if (name === 'wash')
      assert(Math.abs(meta.rgb[0] - old) > 1, 'Expected motion')
    if (name === 'night')
      assert(
        meta.rgb[2] > meta.rgb[0] * 1.3 && meta.rgb[0] < 60,
        'night contamination',
      )
    if (name === 'zuma') assert.equal(meta.detail, 1)
    assert.equal(meta.fine, args[3] === 2 ? 0 : 1)
    assert.deepEqual(errors, [])
    old = meta.rgb[0]
    if (process.env.REVIEW)
      writeFileSync(
        process.env.REVIEW + '/sea-' + name + '.png',
        Buffer.from(image.split(',')[1], 'base64'),
      )
  }
} finally {
  await browser.close()
  await server.close()
}
