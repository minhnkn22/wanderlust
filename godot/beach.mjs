// Sample the source simulation at the same entrances that own the dunes.
// A negative sentinel keeps non-walkable space separate from submerged floor.
import { chromium } from 'playwright'
import { createServer } from 'vite'
import { writeFileSync } from 'node:fs'
import { join } from 'node:path'
import { id, measuredCoast } from './coast.mjs'
import chapter from '../src/builder/malibu.json' with { type: 'json' }
const server = await createServer({
  server: { hmr: false, host: '127.0.0.1' },
  logLevel: 'error',
})
let browser
try {
  await server.listen()
  browser = await chromium.launch({
    channel: 'chromium',
    executablePath: process.env.CHROMIUM_PATH,
  })
  const page = await browser.newPage()
  page.on('pageerror', console.error)
  await measuredCoast(page)
  await page.route('**/src/play.js*', async (r) => {
    const response = await r.fetch()
    const body = (await response.text()).replace(
      'renderer.setAnimationLoop(frame)',
      `
   present=()=>{}
   window.shoreSamples=async (start,end)=>{
    const middle=(start+end)/2
    go('route',middle)
    parked={...p}
    for(let i=0;i<5;i++)frame(previous+100)
    await new Promise(resolve=>setTimeout(resolve,600))
    const values=[]
    for(let s=start;s<=end;s+=.5){
      const road=along(s)
      p.s=s
      for(let i=0;i<=280;i++){
       const {x,z}=worldAt(road,-7-i*.5,0)
       const ground=area.height(x,z)
       const ok=Number.isFinite(ground)&&surf(x,z)<=1.8&&valid(x,z,.27)
       values.push(ok?Math.round(ground*1000):-32768)
      }
    }
    return values
   }`,
    )
    await r.fulfill({ response, body })
  })
  await page.goto(server.resolvedUrls.local[0] + '?walk=malibu', {
    waitUntil: 'domcontentloaded',
    timeout: 120000,
  })
  await page.waitForFunction(() => window.shoreSamples, null, {
    timeout: 120000,
  })
  const bands = []
  for (const [start, last] of chapter.beaches) {
    const end = Math.min(last, 18000)
    if (start > end || start < 15100) continue
    const values = await page.evaluate(
      ([a, b]) => window.shoreSamples(a, b),
      [start, end],
    )
    if (
      !values.some((v) => v < -4000 && v > -8000) ||
      !values.every((v) => v >= -32768 && v <= 32767)
    )
      throw Error('Invalid beach ' + start)
    bands.push({ start, end, width: 281, coast: id, file: 'beach-' + start + '.bin' })
    writeFileSync(
      join(process.argv[2], bands.at(-1).file),
      new Uint8Array(Int16Array.from(values).buffer),
    )
    console.log('Beach', start, end, values.length)
  }
  writeFileSync(join(process.argv[2], 'beaches.json'), JSON.stringify(bands))
} finally {
  await browser?.close()
  await server.close()
}
