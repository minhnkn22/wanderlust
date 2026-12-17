import { chromium } from 'playwright'
import { existsSync, readFileSync } from 'node:fs'
import assert from 'node:assert/strict'
const rows = JSON.parse(readFileSync('dist/coverage.json'))
const browser = await chromium.launch({
  executablePath:
    process.env.CHROMIUM_PATH ||
    (existsSync('/usr/bin/chromium') ? '/usr/bin/chromium' : undefined),
})
try {
  const page = await browser.newPage()
  const errors = []
  page.on('pageerror', (e) => errors.push(e.message))
  page.setDefaultTimeout(120000)
  const origin = new URL(
    'coverage.html',
    process.env.BUILD_URL || 'http://127.0.0.1:3000/',
  ).href
  assert.ok(
    readFileSync('dist/coverage.html', 'utf8').includes(
      'href="./Wanderlust.html?mile=',
    ),
  )
  {
    await page.goto(origin)
    for (const width of [390, 1360]) {
      await page.setViewportSize({ width, height: 830 })
      assert.equal(await page.locator('article:visible').count(), rows.length)
      assert.equal(
        await page.locator('.shots a').count(),
        rows.flatMap((q) => q.frames).length,
      )
      assert.equal(
        await page.evaluate(
          () => document.documentElement.scrollWidth - innerWidth,
        ),
        0,
      )
      await page.check('input')
      assert.equal(
        await page.locator('article:visible').count(),
        rows.filter((q) => !q.frames.length).length,
      )
      await page.uncheck('input')
      const drive = await page
        .locator('[data-drive]')
        .first()
        .evaluate((a) => a.href)
      assert.equal(
        new URL(drive).pathname.endsWith('Wanderlust.html'),
        origin.startsWith('file:'),
      )
    }
    {
      await page.locator('a[href$="#bayRow"]').click()
      await page.waitForSelector('#picker option[value="bayRow"]',{state:'attached'})
      assert.equal(await page.locator('#picker').inputValue(), 'bayRow')
      const play = new URL(await page.locator('#game').getAttribute('href'))
      assert.ok(play.pathname.endsWith('/'))
      assert.equal(play.searchParams.get('monterey'), 'drive')
      assert.ok(
        await page.evaluate(async () => {
          const image = document.querySelector('#after')
          await image.decode()
          return image.naturalWidth >= 1000
        }),
      )
    }
    console.log(origin, 'widths, filters, links and counts passed')
  }
  assert.deepEqual(errors, [])
} finally {
  await browser.close()
}
