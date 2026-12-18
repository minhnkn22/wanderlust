import { chromium } from 'playwright'
import { existsSync, mkdirSync } from 'node:fs'
import assert from 'node:assert/strict'
const out = process.env.OUT || '../scratch/godot'
mkdirSync(out, { recursive: true })
const browser = await chromium.launch({
  executablePath:
    process.env.CHROMIUM_PATH ||
    (existsSync('/usr/bin/chromium') ? '/usr/bin/chromium' : undefined),
  args: ['--enable-unsafe-swiftshader', '--disable-dev-shm-usage'],
})
const page = await browser.newPage({ viewport: { width: 1280, height: 760 } })
page.setDefaultTimeout(80000)
const errors = []
page.on('pageerror', (e) => {
  errors.push(e)
  console.log(String(e))
})
page.on('console', (m) => {
  if (['warning', 'error', 'log'].includes(m.type()))
    console.log(m.text().slice(0, 240))
})
const shot = async (name) => {
  if (
    process.env.QUICK &&
    !['hotel', 'benchmark', 'walk', 'drive'].includes(name)
  )
    return
  await page.waitForTimeout(1000)
  console.log(
    name,
    await page.locator('output').allTextContents(),
    await page.evaluate(() => window.frameData),
  )
  await page.screenshot({ path: out + '/' + name + '.jpg', quality: 91 })
}
try {
  page.on('response', (r) => {
    if (r.url().includes('wasm')) console.log('runtime', r.status(), r.url())
  })
  await page.goto(process.env.URL || 'http://127.0.0.1:3000/compare/', {
    waitUntil: 'commit',
  })
  await page.waitForFunction(() => window.assetsReady)
  await page.waitForFunction(
    () =>
      [...document.querySelectorAll('output')].every((e) =>
        e.textContent.includes('FPS'),
      ),
    null,
    { timeout: 115000 },
  )

  await shot(process.env.SNAPSHOT || 'hotel')
  if (!process.env.TIMED_ONLY && !process.env.SNAPSHOT) {
    await page.keyboard.press('2')
    await shot('walk')
    await page.keyboard.down('w')
    await page.waitForFunction(() => +window.frameData.split(',')[14] > -6)
    await page.keyboard.up('w')
    await shot('move')
    await page.keyboard.press('3')
    await shot('drive')
    await page.keyboard.down('w')
    await page.waitForFunction(() => +window.frameData.split(',')[9] < 31)
    await page.keyboard.up('w')
    await page.keyboard.press('4')
    await shot('lobby')
    await page.keyboard.press('5')
    await shot('hill')
  }
  if (process.env.RUN) {
    await page.locator('#report').evaluate((e) => e.click())
    await page.locator('#run').evaluate((e) => e.click())
    await page.waitForSelector('dialog[open]', { timeout: 185000 })
    await shot('benchmark')
    console.log(await page.locator('table').innerText())
    assert.equal(await page.locator('#results tr').count(), 2)
    assert(!(await page.locator('#results').innerText()).includes('—'))
  }
  assert.equal(errors.length, 0)
} finally {
  await browser.close()
}
