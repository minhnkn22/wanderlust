import { chromium } from 'playwright'
import { createServer } from 'vite'
const server = await createServer({
  server: { host: '127.0.0.1', port: 5192 },
  logLevel: 'error',
})
await server.listen()
const browser = await chromium.launch({
  executablePath: '/usr/bin/chromium',
  args: ['--enable-unsafe-swiftshader', '--disable-dev-shm-usage'],
})
try {
  const page = await browser.newPage({ viewport: { width: 1360, height: 800 } })
  page.on('pageerror', (e) => console.log(e.stack))
  page.on('console', (m) => {
    if (m.type() === 'error' || m.type() === 'warning')
      console.log(m.text().slice(0, 1200))
  })
  await page.route('**/src/play.js*', async (route) => {
    const res = await route.fetch()
    await route.fulfill({
      response: res,
      body: (await res.text()).replace(
        'renderer.setAnimationLoop(frame)',
        `
window.snap=(s,h,v,o)=>{
 go('route',s)
 trip.hour=h;view=v;intro=o;orbit=0;
 frame(previous+16)
 return [renderer.info.render,renderer.info.memory]
}`,
      ),
    })
  })
  await page.goto(server.resolvedUrls.local[0])
  await page.waitForFunction(() => window.snap !== undefined, null, {
    timeout: 15000,
  })
  await page.evaluate(() => document.fonts.ready)
  await page.waitForTimeout(1450)
  for (const scene of process.argv.slice(2)) {
    const [label, s, h, v, o] = scene.split(',')
    console.log(
      label,
      await page.evaluate(
        (a) => window.snap(...a),
        [+s || 15330, +h || 17.4, +v || 0, o === undefined ? 0.205 : +o],
      ),
    )
    await page.screenshot({ path: '/tmp/' + label + '.png', timeout: 45000 })
  }
} finally {
  await browser.close()
  await server.close()
}
