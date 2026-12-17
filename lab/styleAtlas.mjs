// Rebuild the selector thumbnails from the actual Three.js preview. Pose and
// clothing are chosen only for this contact sheet. Never load it as an avatar.
import { chromium } from 'playwright'
import { createServer } from 'vite'
import { writeFileSync } from 'node:fs'
const server = await createServer({
  server: { hmr: false, host: '127.0.0.1', port: 5082 },
  logLevel: 'error',
})
await server.listen()
const browser = await chromium.launch({
  executablePath: process.env.CHROMIUM_PATH || '/usr/bin/chromium',
  args: ['--enable-unsafe-swiftshader', '--disable-dev-shm-usage'],
})
try {
  const p = await browser.newPage({ viewport: { width: 1300, height: 810 } })
  p.on('pageerror', (e) => console.error(e.message))
  await p.route('**/src/play.js*', (r) =>
    r.fulfill({
      contentType: 'text/javascript',
      body: `
 import {studio} from '/src/studio.js'
 import * as T from '/node_modules/three/build/three.module.js'
 const renderer=new T.WebGLRenderer({antialias:true})
 renderer.setSize(700,520)
 renderer.toneMapping=T.ACESFilmicToneMapping
 renderer.toneMappingExposure=1.1
 const cars=Array.from({length:4},()=>({coat:{color:new T.Color()}}))
 studio(renderer,cars,()=>0,()=>{}, {cash:0})(null,true)
 `,
    }),
  )
  await p.goto(server.resolvedUrls.local[0])
  await p.waitForSelector('#styleStudio[open]', { timeout: 40000 })
  await p.waitForTimeout(1100)
  const url = await p.evaluate(async () => {
    const atlas = document.createElement('canvas'),
      w = 136
    atlas.width = w * 7
    atlas.height = w * 5
    const ctx = atlas.getContext('2d'),
      view = document.querySelector('#styleCanvas')
    const tick = () =>
      new Promise((r) => requestAnimationFrame(() => requestAnimationFrame(r)))
    const click = (q) => document.querySelector(q).click()
    const tab = (i) => click('[data-style-tab="' + i + '"]')
    const set = (name, i) =>
      click('[data-name="' + name + '"][data-style-option="' + i + '"]')
    for (const [row, prop] of [
      'face',
      'hair',
      'top',
      'hair',
      'top',
    ].entries()) {
      const j = row > 2 ? row - 2 : row
      for (let i = 0; i < (j === 1 ? 7 : 6); i++) {
        tab(0)
        set('gender', (row === 0 ? [0, 2, 5].includes(i) : row >= 3) ? 1 : 2)
        tab(j)
        set(prop, i)
        if (j === 2) set('jacket', '#3b755c')
        await tick()
        const h = view.height * (j === 2 ? 0.39 : 0.69),
          w0 =
            (h * view.clientHeight * view.width) /
            (view.clientWidth * view.height)
        ctx.drawImage(
          view,
          (view.width - w0) / 2,
          view.height * (j === 2 ? 0.228 : 0.08),
          w0,
          h,
          i * w,
          row * w,
          w,
          w,
        )
      }
    }
    return atlas.toDataURL('image/webp', 0.9)
  })
  writeFileSync(
    'src/assets/styleAtlas.webp',
    Buffer.from(url.split(',')[1], 'base64'),
  )
} finally {
  await browser.close()
  await server.close()
}
