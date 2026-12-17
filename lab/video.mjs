import { chromium } from 'playwright'
import assert from 'node:assert/strict'
import { existsSync } from 'node:fs'
import { createServer } from 'vite'
const server = await createServer({
  server: { host: '127.0.0.1', port: 5271 },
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
  const page = await browser.newPage({ viewport: { width: 1280, height: 790 } })
  const errors = []
  page.on('pageerror', (e) => {
    console.log(e.message)
    errors.push(e.message)
  })
  await page.route('**/src/play.js*', async (route) => {
    const response = await route.fetch()
    await route.fulfill({
      response,
      body: (await response.text()).replace(
        'renderer.setAnimationLoop(frame)',
        '',
      ),
    })
  })
  await page.route('https://i.ytimg.com/**', (r) =>
    r.fulfill({ status: 200, body: '' }),
  )
  await page.route('https://www.youtube-nocookie.com/**', (r) =>
    r.fulfill({
      contentType: 'text/html',
      body: '<body style="background:#112335;color:white">Test video</body>',
    }),
  )
  await page.route('https://www.youtube.com/iframe_api', (r) =>
    r.fulfill({
      contentType: 'text/javascript',
      body: `window.YT={Player:class{constructor(f,o){window.widget=o.events}pauseVideo(){window.didPause=true} destroy(){}}};window.onYouTubeIframeAPIReady()`,
    }),
  )
  await page.goto(server.resolvedUrls.local[0] + '?app=youtube', {
    timeout: 90000,
  })
  page.setDefaultTimeout(8000)
  const $ = (s) => page.locator(s),
    click = (s) => $(s).first().click()
  const snap = async (name) => {
    if (process.env.SHOTS)
      await page.screenshot({ path: process.env.SHOTS + '/' + name + '.png' })
  }
  await page.waitForSelector('.tubeCard')
  await snap('home')
  await click('[aria-label^="Save "]')
  await click('#tubeNav button:text-is("Saved")')
  assert.equal(await $('.tubeCard').count(), 1)
  await $('#videoUrl').fill('Costa Rica')
  await click('#tube button[type=submit]')
  assert.equal(await $('.tubeCard').count(), 1)
  await click('.tubeCard > button')
  await page.waitForFunction(() => window.widget)
  const original = await $('#screen iframe').elementHandle()
  await click('#browseClips')
  await click('#tubeNav button:text-is("Music")')
  await click('.tubeCard>div button')
  assert.equal(await $('#videoQueue>div').count(), 1)
  assert(await $('#upNext').isVisible())
  await snap('watch')
  await click('#showQueue')
  await click('#popPlayer')
  const rect = () => $('#screen iframe').boundingBox()
  const first = await rect()
  const checkAspect = async (aspect) => {
    const r = await rect()
    assert(Math.abs(r.width / r.height - aspect) < 0.001)
  }
  await checkAspect(16 / 9)
  await page.keyboard.press('u')
  assert(await $('#deck').isHidden())
  assert.deepEqual(await rect(), first)
  await click('#wideVideo')
  await checkAspect(2.39)
  await snap('cinema')
  await click('#wideVideo')
  await checkAspect(16 / 9)
  await page.keyboard.press('u')
  assert(
    await original.evaluate(
      (n) => n === document.querySelector('#screen iframe'),
    ),
  )

  await click('#miniVideo')
  await checkAspect(16 / 9)
  assert((await rect()).width < first.width)
  assert(!(await page.evaluate(() => window.didPause)))
  await click('#videoEdge')
  assert.equal((await rect()).width, first.width)
  const drag = async (sel, x, y) => {
    const r = await $(sel).boundingBox(),
      a = r.x + r.width / 2,
      b = r.y + r.height / 2
    await page.mouse.move(a, b)
    await page.mouse.down()
    await page.mouse.move(a + x, b + y, { steps: 4 })
    await page.mouse.up()
  }
  await drag('#playerGrip span', -340, 135)
  await snap('pop')
  for (const side of ['e', 'w', 's', 'n', 'se', 'nw', 'ne', 'sw']) {
    const before = await rect()
    await drag(
      '.videoHandle.' + side,
      side.includes('w') ? -28 : side.includes('e') ? 28 : 0,
      side.includes('s') ? 16 : side.includes('n') ? -16 : 0,
    )
    const after = await rect()
    console.log(side, after.width, after.height)
    assert(after.width >= before.width + 24)
  }
  await page.mouse.move(21, 21)
  await page.waitForTimeout(250)
  assert.equal(
    await $('#playerGrip').evaluate((e) => getComputedStyle(e).opacity),
    '0',
  )
  await click('#dockPlayer')
  assert(
    await original.evaluate(
      (n) => n === document.querySelector('#screen iframe'),
    ),
  )
  await click('#split')
  await snap('split')
  await click('#popPlayer')
  await click('#miniVideo')
  await page.evaluate(() => window.widget.onStateChange({ data: 0 }))
  assert(await $('#videoEdge').isVisible())
  assert.equal(await $('#videoQueue>div').count(), 0)
  assert(!(await page.evaluate(() => window.didPause)))
  await click('#videoEdge')
  await click('#dockPlayer')
  await click('#closePlayer')
  // Reload the same UI with a simulated configured deployment and provider.
  await page.route('**/src/tubeLibrary.js*', async (route) => {
    const response = await route.fetch()
    await route.fulfill({
      response,
      body: (await response.text()).replace(
        'import.meta.env.VITE_YOUTUBE_CLIENT_ID',
        "'fixture.test'",
      ),
    })
  })
  await page.route('https://accounts.google.com/gsi/client', (r) =>
    r.fulfill({
      contentType: 'text/javascript',
      body: `window.google={accounts:{oauth2:{initTokenClient:o=>({requestAccessToken:()=>o.callback({access_token:'fixture',expires_in:120})}),revoke:()=>window.disconnected=true}}}`,
    }),
  )
  await page.route('https://www.googleapis.com/youtube/v3/**', (r) => {
    const req = r.request(),
      url = new URL(req.url())
    assert.equal(req.headers().authorization, 'Bearer fixture')
    const key = url.pathname.split('/').at(-1)
    const title = key + (url.searchParams.has('pageToken') ? ' more' : '')
    return r.fulfill({
      json: {
        items: [
          {
            id: key === 'search' ? { videoId: 'aqz-KE-bpKQ' } : 'aqz-KE-bpKQ',
            snippet: {
              title,
              resourceId: { channelId: 'UCfixture', videoId: 'aqz-KE-bpKQ' },
            },
          },
        ],
        nextPageToken: title === 'playlists' ? 'page2' : null,
      },
    })
  })
  await page.reload({ timeout: 90000 })
  await click('#connectTube')
  await click('button:text-is("Continue with Google")')
  await click('.moreClips')
  await click('strong:text-is("playlists more")')
  await $('strong:text-is("playlistItems")').waitFor()
  await click('button:text-is("Subscriptions")')
  await click('strong:text-is("subscriptions")')
  await $('strong:text-is("search")').waitFor()
  await click('button:text-is("Liked")')
  await $('strong:text-is("videos")').waitFor()
  await click('#connectTube')
  assert(
    await page.evaluate(
      () =>
        window.disconnected &&
        !JSON.stringify(localStorage).includes('fixture'),
    ),
  )
  assert.deepEqual(errors, [])
  console.log('Media checks passed')
} finally {
  await browser.close()
  await server.close()
}
