import { chromium } from 'playwright'
import { existsSync, readFileSync } from 'node:fs'
import assert from 'node:assert/strict'
import { createServer } from 'vite'
const server = await createServer({
  server: { host: '127.0.0.1', port: 5487 },
  logLevel: 'error',
})
await server.listen()
const b = await chromium.launch({
  executablePath:
    process.env.CHROMIUM_PATH ||
    (existsSync('/usr/bin/chromium') ? '/usr/bin/chromium' : undefined),
})
try {
  const p = await b.newPage()
  const errors = []
  p.on('pageerror', (err) => errors.push(err.message))
  const html = readFileSync('src/console.js', 'utf8')
    .split('<div class="pane" hidden id="video">')[1]
    .split('<div class="pane" hidden id="settings">')[0]
  await p.route('**/fixture', (r) =>
    r.fulfill({
      contentType: 'text/html',
      body: '<div id="meter"></div><canvas id="map"></canvas><div id="deck"><div id="video">' + html + '</div>',
    }),
  )
  await p.route('https://**/*', (r) =>
    r.fulfill({ contentType: 'text/html', body: '<p>Media fixture</p>' }),
  )
  await p.goto(server.resolvedUrls.local[0] + 'fixture')
  await p.evaluate(async () => {
    window.open = (url) => {
      window.lastPopup = url
    }
    const { player } = await import('/src/player.js')
    const tube = player(
      () => {},
      () => {},
      () => {},
    )
    tube.show()
  })
  await p.fill('#videoUrl', 'Malibu jazz & waves')
  await p.getByText('Full YouTube ↗', { exact: true }).click()
  assert.equal(
    await p.evaluate(() => window.lastPopup),
    'https://www.youtube.com/results?search_query=Malibu%20jazz%20%26%20waves',
  )
  await p.evaluate(() => {
    const dataTransfer = new DataTransfer()
    dataTransfer.setData('text/uri-list', 'https://youtu.be/aqz-KE-bpKQ')
    document
      .getElementById('video')
      .dispatchEvent(new DragEvent('drop', { dataTransfer, cancelable: true }))
  })
  assert.ok(
    (await p.locator('#screen iframe').getAttribute('src')).includes(
      '/embed/aqz-KE-bpKQ?',
    ),
  )
  assert.deepEqual(errors, [])
  console.log('YouTube browser search and drag-to-play passed')
} finally {
  await b.close()
  await server.close()
}
