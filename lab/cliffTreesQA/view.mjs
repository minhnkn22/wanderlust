import { createServer } from 'vite'
import { chromium } from 'playwright'
const server = await createServer({
  root: process.cwd(),
  server: { host: '127.0.0.1', port: 5777, hmr: false },
  logLevel: 'error',
})
await server.listen()
const browser = await chromium.launch({
  executablePath: process.env.CHROMIUM_PATH || '/usr/bin/chromium',
  args: ['--enable-unsafe-swiftshader', '--disable-dev-shm-usage'],
})
const bay = process.argv.includes('--bay')
try {
  const page = await browser.newPage({ viewport: { width: 1060, height: 640 } })
  page.on('pageerror', (e) => console.log(e.message))
  page.on('console', (m) => console.log(m.text().slice(0, 500)))
  await page.goto(
    'http://127.0.0.1:' +
      server.config.server.port +
      '/lab/cliffTreesQA/witness.html' +
      (bay ? '?bay' : ''),
  )
  await page.waitForFunction(() => window.render != null)
  await page.waitForTimeout(700)
  for (const [i, cam] of bay
    ? [
        [0, [8340, 6, 8375, 13]],
        [1, [8590, 7.4, 8597, 11]],
        [2, [9020, 5, 9055, 22]],
        [3, [9820, 4, 9870, -22]],
        [4, [10027, -4, 10065, -20]],
      ]
    : [
        [0, [880, 13, 1623, 844, 14, 1645]],
        [1, [349, 12, 1878, 347, 14, 1895]],
        [2, [837, 11.8, 1370, 895, 10, 1393]],
        [3, [-829, 11, 2018, -844, 12, 2033]],
        [4, [718, 12, 1869, 746, 15, 1850]],
      ]) {
    await page.evaluate((c) => window.render(...c), cam)
    await page.screenshot({
      path:
        (process.env.REVIEW || 'lab/cliffTreesQA/') +
        (bay ? 'bay' : 'test') +
        i +
        '.jpg',
    })
  }
} finally {
  await browser.close()
  await server.close()
}
