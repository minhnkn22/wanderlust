import { chromium } from 'playwright'
import { createServer } from 'vite'
import { existsSync } from 'node:fs'
import assert from 'node:assert/strict'
export async function habitatView(port, render) {
  const server = await createServer({
    server: { host: '127.0.0.1', port, hmr: false },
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
    const err = []
    const page = await browser.newPage({
      viewport: { width: 910, height: 512 },
    })
    page.on('pageerror', (error) => {
      err.push(error.message)
      console.error(error)
    })
    page.on('console', (m) => {
      if (m.type() === 'error') {
        err.push(m.text())
        console.error(m.text())
      }
    })
    await page.route('**/__study', (r) =>
      r.fulfill({
        contentType: 'text/html',
        body: '<body style="margin:0"></body>',
      }),
    )
    await page.goto(server.resolvedUrls.local[0] + '__study')
    await render(page)
    assert.deepEqual(err, [])
  } finally {
    await browser.close()
    await server.close()
  }
}
