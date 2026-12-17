import { createServer } from 'vite'
import { existsSync } from 'node:fs'
import { chromium } from 'playwright'
import assert from 'node:assert/strict'
const browser = await chromium.launch({
  executablePath:
    process.env.CHROMIUM_PATH ||
    (existsSync('/usr/bin/chromium') ? '/usr/bin/chromium' : undefined),
  args: ['--enable-unsafe-swiftshader', '--disable-dev-shm-usage'],
})
const server = await createServer({
  server: { hmr:false, host: '127.0.0.1', port: 5173 },
  logLevel: 'error',
})
await server.listen()
try {
  const page = await browser.newPage({ viewport: { width: 1200, height: 760 } })
  const errors = []
  page.on('pageerror', (e) => errors.push(e.message))
  page.on('console', (m) => {
    if (m.type() === 'error') errors.push(m.text())
  })
  // Inject a manual clock to make the driving tests deterministic on software WebGL.
  await page.route('**/src/main.js*', async (route) => {
    const res = await route.fetch()
    const src = await res.text()
    await route.fulfill({
      response: res,
      body: src.replace(
        'renderer.setAnimationLoop(frame)',
        `
    const render=renderer.render.bind(renderer)
    renderer.render=()=>{}
    window.step=(frames,draw)=>{
      for(let i=0;i<frames;i++)frame(previous+1000/60)
      if(draw)render(scene,camera)
      return {...player,selection,paused,mode,meshes:scene.children.length,info:{...renderer.info.render}}
    }
    window.teleport=(x,z,a)=>{Object.assign(player,{x,z,angle:a,speed:0});heading=camAngle=a;intro=steering=0}
    window.step(1,true)
  `,
      ),
    })
  })
  // Software WebGL can spend more than 30s compiling shaders on a cold load.
  page.setDefaultNavigationTimeout(120000)
  await page.goto(server.resolvedUrls.local[0] + '?classic')
  await page.waitForFunction(() => !!window.step)
  const step = async (n = 1, draw = false) =>
    page.evaluate(([n, d]) => window.step(n, d), [n, draw])
  const snap = async (name) => {
    console.log(name, await step(4, true))
    await page.screenshot({ path: '/tmp/' + name + '.png', timeout: 60000 })
  }
  const go = async (x, z, a) =>
    page.evaluate((args) => window.teleport(...args), [x, z, a])
  await page.evaluate(() => document.fonts.ready)
  await snap('coast')
  await page.keyboard.down('w')
  const driving = await step(120)
  assert(driving.z < -12 && driving.speed > 13)
  await page.keyboard.down('d')
  assert((await step(28)).angle < -0.2)
  await page.keyboard.up('d')
  await page.keyboard.up('w')
  await page.keyboard.down('Space')
  assert((await step(90)).speed === 0)
  await page.keyboard.up('Space')
  await page.keyboard.down('s')
  assert((await step(20)).speed < 0)
  await page.keyboard.up('s')
  await page.keyboard.press('r')
  await page.keyboard.press('v')
  assert((await step()).selection === 0)
  await page.keyboard.press('c')
  await go(32, -77, -Math.PI / 2)
  await snap('town')
  await page.keyboard.press('v')
  await page.keyboard.press('c')
  await go(-22, 12, 1.08)
  await snap('beach')
  await page.keyboard.down('w')
  await step(92)
  await page.keyboard.up('w')
  assert(
    await page.evaluate(
      () => document.querySelector('#speed').textContent !== '0',
    ),
  )
  await page.keyboard.press('m')
  await page.keyboard.press('h')
  await page.keyboard.press('Escape')
  assert((await step()).paused)
  await page.locator('#resume').click()
  assert(!(await step()).paused)
  await page.keyboard.press('c')
  await go(80, 30, 0)
  await page.keyboard.down('w')
  const output = await step(2900)
  console.log(output)
  assert(output.z < -1000)
  assert(output.meshes === driving.meshes)
  assert.deepEqual(errors, [])
  console.log('Checks passed')
} finally {
  await server.close()
  await browser.close()
}
