import { chromium } from 'playwright'
import assert from 'node:assert/strict'
import { existsSync } from 'node:fs'
import { createServer } from 'vite'
const server = await createServer({
  server: { host: '127.0.0.1', port: 5185 },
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
  const page = await browser.newPage({ viewport: { width: 1200, height: 760 } })
  const errors = []
  page.on('pageerror', (e) => {
    errors.push(e.message)
    console.log(e.stack)
  })
  page.on('console', (m) => {
    if (m.type() === 'error') {
      errors.push(m.text())
      console.log(m.text())
    }
  })
  await page.route('**/src/play.js*', async (route) => {
    const res = await route.fetch()
    await route.fulfill({
      response: res,
      body: (await res.text()).replace(
        'renderer.setAnimationLoop(frame)',
        `
 const render=renderer.render.bind(renderer)
 renderer.render=()=>{}
 window.go=go
 window.step=(n,draw)=>{
 for(let i=0;i<n;i++)frame(previous+1000/60)
 if(draw)render(scene,camera)
 return {...p,parked,area:area.id,model,modal,time,morning,boost,visits,current:current?.name,paint:ride.coat.color.getHex(),calls:renderer.info.render.calls,triangles:renderer.info.render.triangles}
 }
 window.step(1,true)
 `,
      ),
    })
  })
  await page.goto(server.resolvedUrls.local[0])
  await page.waitForFunction(() => window.step !== undefined)
  await page.evaluate(() => document.fonts.ready)
  const step = (n = 6, draw = false) =>
    page.evaluate(([n, d]) => window.step(n, d), [n, draw])
  const snap = async (name) => {
    const p = await step(6, true)
    console.log(name, p.area, p.x, p.z, p.s, p.current, p.calls, p.triangles)
    await page.screenshot({ path: '/tmp/' + name + '.png', timeout: 60000 })
    return p
  }
  const key = (k) => page.keyboard.press(k)
  const move = async (k, n) => {
    await page.keyboard.down(k)
    const p = await step(n)
    await page.keyboard.up(k)
    return p
  }
  await snap('vista')
  console.log(errors)
} finally {
  await browser.close()
  await server.close()
}
