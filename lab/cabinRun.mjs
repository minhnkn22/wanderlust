import { chromium } from 'playwright'
import assert from 'node:assert/strict'
import { existsSync } from 'node:fs'
import { createServer } from 'vite'
const server = await createServer({
  server: { hmr: false, host: '127.0.0.1', port: 5437 },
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
  const page = await browser.newPage({
    viewport: { width: 1200, height: 760 },
  })
  page.setDefaultTimeout(210000)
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

 const draw=present
 present=()=>{}
 const step=(n=1)=>{for(let i=0;i<n;i++)frame(previous+100)}
 const hinge = ride.body.getObjectByName(ride.spec.doors.find(d=>d.side===-1).id)
 window.walkToDoor = () => {
   const from={x:p.x,z:p.z}
   for (let i=0;i<500;i++) {
     const walk=Math.hypot(from.x-p.x,from.z-p.z)
     step()
     if (transfer?.enter)
       return {walk,enter:true,engage:transfer.engage}
   }
   throw Error('Did not reach driver door: '+trip.footAssist+' '+parkedDistance())
 }
 window.seatDriver=()=>{
    let yaw=0
    for(let i=0;i<100&&transfer;i++) {
      step()
      yaw=Math.min(yaw,hinge.rotation.y)
    }
    return {yaw,closed:hinge.rotation.y===0,seated:!transfer&&!parked,assist:trip.auto}
 }
 window.showers=()=>{trip.weather=3}
 window.driveLab = (n, render) => {
   step(n)
   updateHUD()
   const feeds = []
   if (render) {
     renderer.info.autoReset = false
     renderer.info.reset()
     quality = 1
     resize()
     const set = renderer.setRenderTarget
     renderer.setRenderTarget = function(target,...args) {
       if (target && [145,113,320].includes(target.height)) feeds.push([target.width,target.height])
       return set.call(this,target,...args)
     }
     draw(scene,camera,1)
     renderer.setRenderTarget = set
   }
   return {rain:trip.rain,gear:trip.driveGear,speed:p.speed,mode:trip.wipers,angle:trip.bladeAngle,view,mirrors:trip.mirrors,feeds,calls:renderer.info.render.calls,triangles: renderer.info.render.triangles,error:renderer.getContext().getError()}
 }
 step(3)
 `,
      ),
    })
  })
  await page.goto(
    server.resolvedUrls.local[0] + '?district=sm&stop=bubueys&light=morning',
    { timeout: 120000 },
  )
  await page.waitForFunction(() => window.driveLab, null, { timeout: 120000 })
  const drive = async (n = 3, label = '') => {
    const record = await page.evaluate(
      ([n, label]) => window.driveLab(n, !!label),
      [n, label],
    )
    assert.equal(record.error, 0)
    if (label) {
      console.log(label, record)
      if (
        process.env.REVIEW &&
        (!process.env.CABIN_SHOT || process.env.CABIN_SHOT === label)
      )
        await page.screenshot({
          path: process.env.REVIEW + '/' + label + '.png',
        })
    }
    return record
  }
  await page.keyboard.press('g')
  const approach = await page.evaluate(() => window.walkToDoor())
  console.log('Walk from café', approach)
  assert(approach.walk > 1 && approach.enter && approach.engage)
  // Cancel the queued autopilot departure while the door swings open.
  await page.keyboard.press('g')
  const board = await page.evaluate(() => window.seatDriver())
  console.log('Driver door', board)
  assert(board.yaw < -1 && board.closed && board.seated && !board.assist)
  await page.keyboard.press('Tab')
  await page.click('#shiftRow [data-gear=R]')
  const start = await drive(4, 'reverse')
  assert.equal(start.gear, 'R')
  assert(await page.locator('#coastGuide').isHidden())
  assert.equal(start.speed, 0)
  assert(start.feeds.some(([w, h]) => w === 480 && h === 320))
  await page.keyboard.press('Tab')
  await page.click('#shiftRow [data-glass=left]')
  await page.locator('#mirrorYaw').fill('-5')
  const glass = await drive(4, 'mirror')
  assert.equal(glass.mirrors.left.yaw, -5)
  assert.equal(glass.mirrors.right.yaw, 0)
  assert(glass.feeds.some(([w, h]) => w === 256 && h === 145))
  await page.click('#finishMirror')
  await page.keyboard.down('s')
  assert((await drive(8)).speed < 0)
  await page.keyboard.up('s')
  await page.keyboard.down('Space')
  assert.equal((await drive(12)).gear, 'R')
  await page.keyboard.up('Space')
  await page.keyboard.down('w')
  assert.equal((await drive(4)).gear, 'D')
  await page.keyboard.up('w')
  await page.evaluate(() => window.showers())
  const shower = await drive(12)
  assert(shower.rain > 0.07 && shower.mode === 0)
  assert.notEqual((await drive(2)).angle, shower.angle)
  for (let k = 0; k < 5; k++) await page.keyboard.press('/')
  await page.keyboard.press('c')
  const outside = await drive(2)
  assert.equal(outside.mode, 5)
  assert.notEqual(outside.view, 3)
  assert.notEqual((await drive(2)).angle, outside.angle)
  await page.keyboard.press('Tab')
  await page.click('#views [data-view="3"]')
  const back = await drive(4, 'drive')
  assert.equal(back.view, 3)
  assert.equal(back.gear, 'D')
  assert(!back.feeds.some(([w, h]) => w === 480 && h === 320))
  assert.deepEqual(errors, [])
} finally {
  await browser.close()
  await server.close()
}
