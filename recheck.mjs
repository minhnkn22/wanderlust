import { chromium } from 'playwright'
import assert from 'node:assert/strict'
import { existsSync } from 'node:fs'
import { createServer } from 'vite'
const server = await createServer({
  server: { host: '127.0.0.1', port: 5193 },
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
  const page = await browser.newPage({ viewport: { width: 1220, height: 732 } })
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
 const render=present;present=()=>{if(captureNext)render(scene,camera,1)}
 window.stage=(angle,y,h,r=5.4)=>{
 window.setup=(c)=>{
  const a=p.angle+angle;
  c.position.set(p.x+Math.sin(a)*r,y,p.z+Math.cos(a)*r);
  c.lookAt(p.x,h,p.z);
  c.fov=35;c.updateProjectionMatrix()
 }
 }
 window.convoy=()=>{
 const local=traffic.filter(t=>t.root.visible);
 for(const [i,t] of local.entries()){
 t.root.visible=i<3
 if(i>=3)continue
 const a=p.angle,x=[-3.4,.08,-6][i],z=[-4,-11,-7][i]
 t.root.position.set(p.x+Math.cos(a)*x+Math.sin(a)*z,0,p.z-Math.sin(a)*x+Math.cos(a)*z)
 t.root.rotation.y=p.angle+(i===2?Math.PI:0)
 }
}
window.go=go;window.look=(a,b)=>{orbit=a;pitchView=b};window.pos=p;
 window.place=(u,v,dir=Math.PI/2)=>{
 const a=along(nearestStop(p.s))
 p.x=a.x+u*Math.cos(a.angle)+v*Math.sin(a.angle)
 p.z=a.z-u*Math.sin(a.angle)+v*Math.cos(a.angle)
 p.angle=a.angle-dir;facing=p.angle
 pitch=-.09;gait.stop()
}
window.pack=pack
window.trip=trip;window.blade=scene.userData.windshield;window.turn=(x)=>{steer=x}
 window.testTraffic=()=>{
   disengage()
   trip.destination=null
   trip.density=1
   trip.limit=85
   go('route',700)
   engage(trip,p)
   const signals=new Set()
   let minGap=Infinity
   for(let i=0;i<236;i++){
     frame(previous+100)
     signals.add(trip.signal)
     for(const v of traffic){
       if(!v.enabled||v.sign<0)continue
       if(Math.abs(driver.lane-v.lane)<2.06)minGap=Math.min(minGap,Math.abs(p.s-v.d))
     }
   }
   const passed=p.s>traffic[1].d && driver.lane===mainLane
   disengage()
   go('route',700)
   const obstacle=traffic[1],speed=obstacle.desired
   obstacle.desired=0
   keys.add("KeyW")
   for(let i=0;i<85;i++)frame(previous+100)
   keys.clear()
   const separation=obstacle.d-p.s
   obstacle.desired=speed
   trip.density=2
   return {signals:[...signals],passed,minGap,separation}
 }
 window.testCoast=()=>{
    const t=newTrip(),v={...along(9),speed:0}
    engage(t,v)
    let serviceCount=0,turnCount=0,peak=0,plugs=0
    for(let i=0;i<990000&&turnCount<2;i++){
      const event=cruise(t,v,.1,3)
      peak=Math.max(peak,v.speed*2.237);if(event==='service'){serviceCount++;if(t.charging)plugs++}
      if(event==='turn')turnCount++
      tick(t,.1,v.speed,3,false)
      if(!Number.isFinite(v.x+v.z+v.s+v.angle)||t.tanks[3]<=0)throw Error('Route failed at '+v.s)
    }
    return {serviceCount,turnCount,peak,plugs,distance:t.mileage}
 }
 window.runCruise=(n)=>{for(let i=0;i<n&&trip.auto;i++){cruise(trip,p,.1,model);tick(trip,.1,p.speed,model,false)}}
 
 window.step=(n,draw)=>{
 for(let i=0;i<n;i++)frame(previous+1000/60)
 if(draw){renderer.info.autoReset=false;renderer.info.reset();window.setup?.(camera);if(window.prime){for(let k=0;k<5;k++){scene.userData.time+=.08;scene.userData.capture(scene,camera,1)}window.prime=false}render(scene,camera,window.low?2:1)}
 return {...p,orbit,pitchView,cars:traffic.filter(a=>a.root.visible).length,view,parked,pack,beam:scene.userData.beam.intensity,light:scene.userData.cabin.intensity,act:store.action?.kind,target:area.id==="route"&&parked?store.at(parked,model)?.text:"",area:area.id,trip,model,modal,time,morning,boost,visits,current:current?.name,paint:ride.coat.color.getHex(),calls:renderer.info.render.calls,triangles:renderer.info.render.triangles}
 }
 window.trackRig=rig;window.step(1,false)
 `,
      ),
    })
  })
  await page.goto(server.resolvedUrls.local[0])
  page.setDefaultTimeout(65000)
  await page.waitForFunction(() => window.step !== undefined)
  await page.evaluate(() => document.fonts.ready)
  const step = (n = 6, draw = false) =>
    page.evaluate(([n, d]) => window.step(n, d), [n, draw])
  const snap = async (name) => {
    const draw =
      !process.env.LOGIC_ONLY &&
      (!process.env.SHOTS || process.env.SHOTS.split(',').includes(name))
    const p = await step(6, draw)
    console.log(name, p.area, p.x, p.z, p.s, p.current, p.calls, p.triangles)
    if (draw)
      await page.screenshot({ path: '/tmp/'+process.env.OUT+'_' + name + '.png', timeout: 118000 })
    return p
  }
  const key = (k) => page.keyboard.press(k)
  const move = async (k, n) => {
    await page.keyboard.down(k)
    const p = await step(n)
    await page.keyboard.up(k)
    return p
  }
  await page.waitForTimeout(800)
  await page.locator('#satellite').click()

  await step(24)


  await key('u')
  await key('l');await step(90);await snap('lean')
  await page.evaluate(()=>window.look(-2.16,-.17));await step(1);await snap('look')
  console.log(errors)
}finally{await browser.close();await server.close()}
