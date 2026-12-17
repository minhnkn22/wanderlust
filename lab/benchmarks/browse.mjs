// Run against a local production server, or directly against the offline page.
import { blockStart } from '../../src/blockGraph.js'
import { chromium } from 'playwright'
import { existsSync } from 'node:fs'
import { resolve } from 'node:path'
import assert from 'node:assert/strict'
const url = new URL(
  'benchmarks.html',
  process.env.BUILD_URL || 'http://127.0.0.1:5173/',
)
const browser = await chromium.launch({
  executablePath:
    process.env.CHROMIUM_PATH ||
    (existsSync('/usr/bin/chromium') ? '/usr/bin/chromium' : undefined),
  args: ['--disable-dev-shm-usage'],
})
try {
  const page = await browser.newPage({
    viewport: { width: 1440, height: 940 },
  })
  const errors = []
  page.on('pageerror', (e) => errors.push(e.message))
  page.on('console', (m) => {
    if (m.type() === 'error') errors.push(m.text())
  })
  if (!process.env.BUILD_URL) {
    // Only the standalone document is available in this case. Every font,
    // game frame and credit must work with all secondary requests disabled.
    await page.route('**/*', (request) =>
      request.request().url().split('#')[0] === url.href
        ? request.fulfill({
            path: resolve('dist/benchmarks.html'),
            contentType: 'text/html',
          })
        : request.abort(),
    )
  }
  await page.goto(url.href + '#bixby')
  const picker = page.locator('#picker')
  assert.equal(await picker.inputValue(), 'bixby')
  const ready = () =>
    page.evaluate(async () => {
      for (const x of document.querySelectorAll('#before,#after,#real')) {
        if (x.closest('[hidden]')) continue
        await x.decode()
        if (x.naturalWidth < 100) throw Error('Missing image')
      }
      await document.fonts.ready
      return document.documentElement.scrollWidth - innerWidth
    })
  assert.equal(await ready(), 0)
  await page.click('[data-split="0"]')
  if (process.env.REVIEW)
    await page.screenshot({
      path: process.env.REVIEW + '/comparison.jpg',
      quality: 90,
    })
  for (const split of ['0', '100', '50']) {
    await page.click('[data-split="' + split + '"]')
    assert.equal(await page.locator('#wipe').inputValue(), split)
  }
  await page.focus('#wipe')
  await page.keyboard.press('ArrowRight')
  assert.equal(await page.locator('#wipe').inputValue(), '51')
  const credit = await page.locator('#source').getAttribute('href')
  await page.click('#nextPhoto')
  assert.notEqual(credit, await page.locator('#source').getAttribute('href'))
  for (const id of ['compare', 'reference']) {
    await page.click('#zoom' + id)
    assert.equal(await page.locator('#inspect[open] #' + id).count(), 1)
    await page.click('#close')
    await page.waitForSelector('#' + id + 'Mount #' + id)
  }
  await page.click('#next')
  assert.notEqual(await picker.inputValue(), 'bixby')
  await page.click('#back')
  assert.equal(await picker.inputValue(), 'bixby')
  const ids = await picker
    .locator('option')
    .evaluateAll((opts) => opts.map((o) => o.value))
  assert(ids.includes('oldTown') && ids.includes('oceanWest'))
  for (const width of [1440, 390]) {
    await page.setViewportSize({ width, height: 940 })
    for (const id of ids) {
      await picker.selectOption(id)
      assert.equal(await ready(), 0, id + ' at ' + width)
      assert.equal(await page.locator('#metrics tr').count(), 2)
      const game = new URL(await page.locator('#game').getAttribute('href'))
      if (/^bay(Row|Museum|Lovers|Shore|Light|Drive)$/.test(id))
        assert.ok(game.searchParams.has('monterey'),id)
      if (/^cliff[A-Z]/.test(id))
        assert.ok(game.searchParams.has('westcliff'), id)
      if (game.searchParams.has('block'))
        assert(blockStart(game.searchParams.get('block')), id)
      if (/^(paloma|saltline|canopy)(Front|Room|Window)$/.test(id))
        assert.equal(
          game.searchParams.get('coffee'),
          id.replace(/(Front|Room|Window)$/, ''),
        )
      if (id === 'oceanWest')
        assert.equal(game.searchParams.get('block'), 'lompoc-14~lompoc-7')
      if (id === 'ocean') assert.equal(game.searchParams.get('district'), 'sm')
      if (id === 'pismoLetters')
        assert.equal(game.searchParams.get('waterfront'), 'pismo')
      if (id === 'pier') assert(game.searchParams.has('dream'))
      if (id === 'bixby')
        assert(
          Math.abs(Number(game.searchParams.get('mile')) * 1609.344 - 503824) <
            0.1,
        )
      if (await page.locator('#place').isVisible()) {
        assert.match(
          await page.locator('#source').getAttribute('href'),
          /^https:\/\/commons\.wikimedia\.org\//,
        )
        assert(await page.locator('#angle').textContent())
      }
    }
  }
  assert.deepEqual(errors, [])
  console.log(
    ids.length +
      ' matched views, production links, mobile widths, keyboard slider, credits and full-size views passed',
  )
} finally {
  await browser.close()
}
