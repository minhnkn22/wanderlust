import { chromium } from 'playwright'
import { createServer } from 'vite'
const server = await createServer({
  server: { hmr: false, port: 5076, host: '127.0.0.1' },
  logLevel: 'error',
})
await server.listen()
const b = await chromium.launch({
  executablePath: process.env.CHROMIUM_PATH || '/usr/bin/chromium',
  args: ['--enable-unsafe-swiftshader', '--disable-dev-shm-usage'],
})
try {
  const p = await b.newPage({ viewport: { width: 1300, height: 810 } })
  p.setDefaultTimeout(210000)
  p.on('console', (m) => {
    if (m.type() === 'error') console.log(m.text().slice(0, 2500))
  })
  const errors = []
  p.on('pageerror', (e) => errors.push(e.stack))
  await p.route('**/src/play.js*', async (r) => {
    const response = await r.fetch()
    await r.fulfill({
      response,
      body: (await response.text()).replace(
        'renderer.setAnimationLoop(frame)',
        'window.check=()=>{return {model,modal}};',
      ),
    })
  })
  await p.addInitScript(() => addEventListener('castready', () => (window.castReady = true)))
  await p.goto(server.resolvedUrls.local[0], { waitUntil: 'commit' })
  await p.waitForFunction(() => !!window.check)
  await p.waitForTimeout(1300)
  await p.waitForSelector('#styleStudio[open]')
  const snap = async (name) => {
    await p.evaluate(
      () =>
        new Promise((r) =>
          requestAnimationFrame(() => requestAnimationFrame(r)),
        ),
    )
    await p.waitForTimeout(330)
    if (process.env.REVIEW)
      await p.screenshot({ path: process.env.REVIEW + '/' + name + '.png' })
    console.log(
      name,
      await p.locator('#styleCanvas').evaluate((c) => ({ ...c.dataset })),
    )
  }
  // The default is a ready-made character with no hair, face or clothes
  // options; the generated figure and its options are one choice away.
  await p.waitForFunction(() => !!window.castReady)
  await snap('character')
  const start = await p.evaluate(() => ({
    chosen: document.querySelector('[data-character][aria-pressed=true]')?.dataset.character,
    options: document.querySelectorAll('#options [data-name]').length,
    note: !!document.querySelector('#fixedLook'),
  }))
  if (start.chosen !== 'p08' || start.options || !start.note)
    throw Error('Default character is not the ready-made traveller: ' + JSON.stringify(start))
  await p.locator('[data-character=classic]').click()
  for (const [name, gender] of [
    ['man', 2],
    ['woman', 1],
  ]) {
    await p
      .locator('[data-name=gender][data-style-option="' + gender + '"]')
      .click()
    const faceIds = await p
      .locator('.picker-face button')
      .evaluateAll((buttons) =>
        buttons.map((b) => Number(b.dataset.styleOption)),
      )
    const expected = gender === 2 ? [4, 3, 1] : [5, 0, 2]
    if (String(faceIds) !== String(expected)) throw Error('Mixed face presets')
    await snap(name)
    for (const [i, a] of ['1.570796', '3.141593', '0'].entries()) {
      await p.click('[data-angle="' + a + '"]')
      if (i < 2) await snap(name + (i ? 'Back' : 'Profile'))
    }
    await p.locator('#zoomStyle').click()
    await snap(name + 'Body')
    await p.click('[data-angle="1.570796"]')
    await snap(name + 'Side')
    await p.click('[data-style-tab="2"]')
    await p.click('[data-name=top][data-style-option="5"]')
    await p.click('[data-name=jacket][data-style-option="#c8b6a3"]')
    await snap(name + 'Tank')
    if (name === 'man') {
      await snap('wardrobe')
      await p.click('[data-style-tab="1"]')
      await p.click('[data-angle="0"]')
      await snap('cuts')
      const bounds = await p
        .locator('.picker-hair button i')
        .first()
        .boundingBox()
      if (bounds.height < 52 || Math.abs(bounds.width - bounds.height) > 1)
        throw Error('Style thumbnail squashed')
    }
    await p.click('[data-angle="0"]')
    await p.click('[data-style-tab="0"]')
    if ((await p.locator('#zoomStyle').textContent()) !== 'Full length')
      await p.click('#zoomStyle')
  }
  await p.locator('#saveStyle').click()
  if (!(await p.locator('#styleStudio').isVisible()))
    throw Error('blank accepted')
  await p.locator('#characterName').fill('Mira')
  await p.locator('[data-style-tab="3"]').click()
  await p.locator('[data-trait="0"]').fill('84')
  await snap('sculpt')
  await p.locator('#saveStyle').click()
  await p.waitForSelector('#prologue')
  let save = await p.evaluate(() =>
    JSON.parse(localStorage.getItem('coastline.style.v1')),
  )
  if (
    save.sculpt[0] !== 84 ||
    save.characterName !== 'Mira' ||
    save.plate !== 'FRANK'
  )
    throw Error(JSON.stringify(save))
  console.log('Created Mira, preserved FRANK')
  await p.keyboard.press('Enter')
  await p.keyboard.press('m')
  if ((await p.locator('#audio').getAttribute('aria-pressed')) !== 'false')
    throw Error('did not mute')
  await p.keyboard.press('m')
  await p.keyboard.press('t')
  await p.click('#chapter')
  await snap('guide')
  await p.reload({ waitUntil: 'commit' })
  await p.waitForFunction(() => !!window.check)
  if (await p.locator('#styleStudio[open],#prologue').count())
    throw Error('repeat')
  await p.keyboard.press('8')
  await p.waitForSelector('#styleStudio[open]')
  if ((await p.locator('#characterName').inputValue()) !== 'Mira')
    throw Error('wrong save')
  await p.click('[data-style-tab="1"]')
  await p.click('[data-name=hair][data-style-option="6"]')
  await p.click('[data-style-tab="2"]')
  await p.click('[data-name=top][data-style-option="3"]')
  await p.click('[data-name=shades][data-style-option="1"]')
  if (
    (await p.locator('#saveStyle').isDisabled()) ||
    /visit|salon|barber/i.test(await p.locator('#styleStudio').innerText())
  )
    throw Error('Locked creator')
  await p.click('#saveStyle')
  const saved = await p.evaluate(() =>
    JSON.parse(localStorage.getItem('coastline.style.v1')),
  )
  if (saved.hair !== 6 || saved.top !== 3 || !saved.shades)
    throw Error('Changed look not applied')
  if (errors.length) throw Error(errors.join('\n'))
  console.log('Resume and sound passed')
} finally {
  await b.close()
  await server.close()
}
