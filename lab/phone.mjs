// The browser game played with fingers on an emulated phone: drive, steer while
// looking around, brake, get out, walk, get back in and hand over to self-drive.
// SITE=folder's address tests a built copy, OUT=folder keeps the pictures.
import assert from 'node:assert/strict'
import { chromium } from 'playwright'
let server
let site = process.env.SITE
if (!site) {
  const { createServer } = await import('vite')
  server = await createServer({
    server: { hmr: false, port: 5087, host: '127.0.0.1' },
    logLevel: 'error',
  })
  await server.listen()
  site = 'http://127.0.0.1:5087/'
}
const browser = await chromium.launch({
  executablePath: process.env.CHROMIUM_PATH || undefined,
  args:
    process.platform === 'darwin'
      ? ['--use-angle=metal', '--enable-gpu', '--ignore-gpu-blocklist']
      : ['--enable-unsafe-swiftshader', '--disable-dev-shm-usage'],
})
const errors = []
try {
  const context = await browser.newContext({
    viewport: { width: 844, height: 390 },
    deviceScaleFactor: 3,
    isMobile: true,
    hasTouch: true,
  })
  const page = await context.newPage()
  page.setDefaultTimeout(60000)
  page.on('pageerror', (e) => errors.push(e.message))
  await page.goto(site + '?pacific')
  await page.waitForFunction(() => document.querySelector('.fingers #stick'))
  await page.waitForTimeout(4000)
  let n = 0
  const picture = async (name) =>
    process.env.OUT &&
    page.screenshot({ path: `${process.env.OUT}/${++n}-${name}.png` })
  const cdp = await context.newCDPSession(page)
  const touch = (type, touchPoints) =>
    cdp.send('Input.dispatchTouchEvent', { type, touchPoints })
  const middle = async (id) => {
    const box = await (await page.$('#' + id)).boundingBox()
    assert(box, id + ' is not on the screen')
    return { x: box.x + box.width / 2, y: box.y + box.height / 2 }
  }
  const tap = async (id) => {
    await touch('touchStart', [{ ...(await middle(id)), id: 3 }])
    await touch('touchEnd', [])
  }
  const speed = () =>
    page.evaluate(() => Number(document.getElementById('speed').textContent))
  const onFoot = (yes) =>
    page.waitForFunction(
      (yes) => document.body.classList.contains('onFoot') === yes,
      yes,
    )
  // Nothing may lie on the controls, or under the thumb with them.
  const free = () =>
    page.evaluate(() =>
      [...document.querySelectorAll('#stick, #touchKeys button')]
        .filter((one) => one.checkVisibility())
        .map((one) => {
          const box = one.getBoundingClientRect()
          const x = box.x + box.width / 2
          const y = box.y + box.height / 2
          const top = document.elementFromPoint(x, y)
          return [one.id, one === top || one.contains(top)]
        }),
    )
  for (const [id, ok] of await free()) assert(ok, id + ' is covered')
  await picture('start')

  const s = await middle('stick')
  await touch('touchStart', [{ ...s, id: 1 }])
  await touch('touchMove', [{ x: s.x, y: s.y - 48, id: 1 }])
  await page.waitForFunction(
    () => Number(document.getElementById('speed').textContent) > 40,
  )
  // Both thumbs at once: the wheel a little to the right, the view to the left.
  const lean = { x: s.x + 9, y: s.y - 20, id: 1 }
  await touch('touchStart', [lean, { x: 520, y: 200, id: 2 }])
  for (let i = 1; i < 9; i++)
    await touch('touchMove', [lean, { x: 520 - i * 12, y: 200, id: 2 }])
  await page.waitForTimeout(600)
  await picture('steer-and-look')
  await touch('touchEnd', [])
  await touch('touchStart', [{ ...(await middle('touch-jump')), id: 3 }])
  await page.waitForFunction(
    () => document.getElementById('speed').textContent === '0',
  )
  await touch('touchEnd', [])
  await tap('touch-door')
  await onFoot(true)
  await page.waitForTimeout(3000)
  for (const [id, ok] of await free()) assert(ok, id + ' is covered on foot')
  await touch('touchStart', [{ ...s, id: 1 }])
  await touch('touchMove', [{ x: s.x, y: s.y - 48, id: 1 }])
  await page.waitForTimeout(1200)
  await picture('walk')
  await touch('touchMove', [{ x: s.x, y: s.y + 48, id: 1 }])
  await page.waitForTimeout(1200)
  await touch('touchEnd', [])
  await tap('touch-door')
  await onFoot(false)
  await page.waitForTimeout(3000)
  await tap('touch-pilot')
  await page.waitForFunction(
    () => Number(document.getElementById('speed').textContent) > 15,
  )
  await picture('self-drive')
  await page.setViewportSize({ width: 390, height: 844 })
  await page.waitForTimeout(800)
  for (const [id, ok] of await free()) assert(ok, id + ' is covered upright')
  await picture('upright')
  assert((await speed()) > 0)
  assert.deepEqual(errors, [])
  console.log('phone: drives, looks, brakes, walks and hands over by touch')
} finally {
  await browser.close()
  await server?.close()
}
