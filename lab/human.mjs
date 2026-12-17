import assert from 'node:assert/strict'
import { mkdirSync } from 'node:fs'
import { chromium } from 'playwright'
const out = process.argv[3] || 'dist/review'
mkdirSync(out, { recursive: true })
const browser = await chromium.launch({
  executablePath: process.env.CHROMIUM_PATH || '/usr/bin/chromium',
  args: ['--enable-unsafe-swiftshader', '--disable-dev-shm-usage'],
})
try {
  const page = await browser.newPage({ viewport: { width: 1216, height: 792 } })
  const errors = []
  page.on('pageerror', (e) => errors.push(e.message))
  page.on('console', (msg) => {
    if (msg.type() === 'error') errors.push(msg.text())
  })
  await page.goto(
    new URL('?lab=human', process.argv[2] || 'http://localhost:5173/').href,
    { timeout: 90000 },
  )
  await page.waitForSelector('#mlplay', { timeout: 45000 })
  for (const [i, pct] of [
    [1, 4300],
    [2, 2000],
    [3, 5030],
    [4, 2760],
    [5, 4900],
    [6, 8500],
    [3, 5050],
  ]) {
    const values = await page.evaluate(
      async ([i, pct]) => {
        const $ = (s) => document.querySelector('#motion ' + s)
        $('#mltakes button:nth-child(' + i + ')').click()
        $('#mlbones').checked = i === 2
        $('#mlseat input').value = pct === 5050 ? 60 : 50
        $('#mltime').value = pct
        $('#mltime').dispatchEvent(new Event('input'))
        await new Promise((resolve) =>
          requestAnimationFrame(() => requestAnimationFrame(resolve)),
        )
        return Array.from(document.querySelectorAll('.mlstats output'), (v) =>
          parseFloat(v.textContent),
        )
      },
      [i, pct],
    )
    console.log(i, values)
    assert.deepEqual(errors, [])
    assert(values.every(Number.isFinite))
    if (i === 3)
      for (const h of values.slice(0, 2)) assert(Math.abs(h - 10.2) < 0.2)
    if (i < 3) assert(values.slice(4).every((d) => d < 4))
    if (pct !== 5050) await page.screenshot({ path: out + '/lab' + i + '.png' })
  }
  await page.keyboard.press('ArrowRight')
  await page.waitForFunction(
    () => +document.querySelector('#mltime').value > 5050,
  )
  assert.deepEqual(errors, [])
  console.log('Motion lab passed')
} finally {
  await browser.close()
}
