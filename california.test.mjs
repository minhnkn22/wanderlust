import { driveFixture } from './lab/driveFixture.mjs'
import { driverSeat } from './src/cabinSystems.js'
import { chromium } from 'playwright'
import assert from 'node:assert/strict'
import { existsSync } from 'node:fs'
import { createServer } from 'vite'
const server = await createServer({
  server: { host: '127.0.0.1', port: 5185, hmr: false },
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
        ${driveFixture}
 const render=present;present=()=>{}
 window.go=go
 window.checkTransitions=()=>{
   trip.destination=null;trip.density=0;trip.charging=null;trip.limit=85
   go('route',15444);window.positionAt(8,0,0)
   heading=yaw=p.angle
   function frames(n){for(let j=0;j<n;j++)frame(previous+1000/60)}
   const pos=()=>[p.x,p.z,p.angle,p.speed]
   frames(2)
   const start=pos()
   pilot()
   if(!trip.auto||JSON.stringify(start)!==JSON.stringify(pos()))throw Error('Cruise moved immediately')
   frames(1)
   const first=Math.hypot(p.x-start[0],p.z-start[1])
   let mismatch=0,headingStep=0,drift=0
   for(let i=0;i<300;i++){
     const [x,z,a,s]=pos()
     frames(1)
     mismatch=Math.max(mismatch,Math.abs(Math.hypot(p.x-x,p.z-z)-(p.speed+s)/120))
     headingStep=Math.max(headingStep,Math.abs(p.angle-a))
     if(i===165){
       const before=pos()
       pilot()
       if(trip.auto||JSON.stringify(before)!==JSON.stringify(pos()))throw Error('Cruise release moved pose')
       frames(1)
       drift=Math.hypot(p.x-before[0],p.z-before[1])
       pilot()
     }
   }
   const lane=project(p.x,p.z,p.s).d
   disengage();go('route',15444);window.positionAt(8,0,0);frames(2)
   exit()
   if(!parked)throw Error('Door blocked in clear bay')
   keys.add('KeyW')
   frames(50)
   if(!transfer||window.hinge()>-.99)throw Error('Walking skipped door')
   keys.clear()
   frames(110)
   const [out]=localAt(parked,p)
   const car={...parked}
   window.positionAt(9.85,.14)
   frames(6)
   pack.ml=0;pack.water=1;store.use('water');frames(160)
   cabinControl(4);frames(85)
   const ml=pack.ml,burn=trip.cig.burn
   saveTrip();endSmoke(trip);pack.ml=0;loadTrip();frames(1)
   if(!parked||pack.ml!==ml||trip.cig?.burn<burn)throw Error('Lost partial items')
   exit()
   if(!transfer)throw Error('Approach unavailable')
   let maxX=-Infinity,clear=true,steps=0
   while(transfer&&steps++<600){
      frames(1)
      if(!transfer)break
      const [x,z]=localAt(car,avatar.root.position)
      if(window.hinge()<-.12)maxX=Math.max(x,maxX)
      if(transfer.elapsed<(transfer.approach?.span||0)&&Math.abs(x)<1.16&&Math.abs(z)<2.6)clear=false
   }
   if(parked||transfer||trip.cig.burn<=burn||pack.ml!==ml)throw Error('Boarding continuity')
   const entry=trip.cig.burn
   cabinControl(4)
   go('sm')
   exit();frames(155)
   const seats=[]
   for(const [x,z] of [[16.12,-4.2],[16.1,-36.04]]){
     Object.assign(p,{x,z});frames(8);interact();frames(120)
     seats.push(seated)
     stand();frames(120)
   }
   return {first,headingStep,mismatch,lane,drift,steps,out,maxX,clear,ml,burn,entry,seats}
 }

 window.driverAlignment=()=>{
   const alignments=[]
   for(const south of [true,false]){
     go('route',15339,south)
     for(const mode of [3,6,4,1,3,0]){
       view=mode
       frame(previous+17)
       if(mode===3||mode===4)continue
       const head=inside.root.getObjectByName('Driver')
       const at=ride.body.worldToLocal(head.getWorldPosition(new T.Vector3()))
       const forward=new T.Vector3(0,0,1).applyQuaternion(head.getWorldQuaternion(new T.Quaternion())).applyQuaternion(ride.body.getWorldQuaternion(new T.Quaternion()).invert())
       alignments.push({x:at.x,z:at.z,forward:forward.z})
     }
   }
   go('route',trailhead)
   frame(previous+17)
   return alignments
 }
 window.hinge=()=>ride.body.getObjectByName(ride.spec.doors.find(d=>d.side===-1).id).rotation.y
 window.cameraModeForTest=(v)=>{view=v;pitchView=orbit=intro=0;rig.reset()}
 window.occupant=()=>{
    const face=inside.root.getObjectByName('Driver')
    // The driver seen from outside: the chosen avatar once it has loaded, the built head until then.
    return {visible:(face.visible || inside.figure.shown) && inside.root.visible, seated:inside.root.parent===ride.body,walking:avatar.root.visible}
 }
 window.occupantSkinVisible=()=>avatar.skin.material.visible
 window.occupantAvatar=()=>!!avatar.root.getObjectByName('Bip01')
 window.legacyGarmentsVisible=()=>avatar.skin.children.filter(o=>o.isMesh&&o.visible&&o.layers.mask).length
 window.positionAt=(u,v,dir=Math.PI/2)=>{
  const a=along(nearestStop(p.s))
  p.x=a.x+u*Math.cos(a.angle)+v*Math.sin(a.angle)
  p.z=a.z-u*Math.sin(a.angle)+v*Math.cos(a.angle)
  p.angle=a.angle-dir
  p.s=project(p.x,p.z,a.s).s;gait.stop()
 }
 window.walkToCounter=()=>{
   function walkLocal(code,axis,target,sign){
      let travel=0
      const coords=()=>localAt(area.id==='route'?along(15444):{angle:0,x:0,z:0},p)
      keys.add(code)
      for(;travel<450&&(coords()[axis]-target)*sign<0;travel++)frame(previous+1000/60)
      keys.clear();gait.stop()
      if(travel===450)throw Error('No walking route '+code+' from '+JSON.stringify(coords()))
   }
   if(area.id==='route'){
     walkLocal('KeyW',1,-3.43,-1)
     walkLocal('KeyD',0,9.88,1)
     walkLocal('KeyS',1,0,1)
   }else{
     walkLocal('KeyW',1,-8,-1)
     walkLocal('KeyD',0,6.49,1)
   }
   aim(-Math.PI/2,0);frame(previous+100)
 }
 window.crossing=()=>{
  go('route',15444)
  window.positionAt(8,0,0)
  exit()
  window.positionAt(4.37,0,0)
  const t=traffic[1]
  t.enabled=true
  resetFlow(t,p.s-45,17)
  let gap=Infinity
  for(let i=0;i<300;i++){
    flow(.02);moveTraffic(.02)
    if(bodyAt(p.x,p.z,t.root,.27))throw Error('Walk-through')
    gap=Math.min(gap,p.s-t.d)
  }
  const speed=t.speed
  window.positionAt(6.9,0,0)
  for(let i=0;i<90;i++){flow(.02);moveTraffic(.02)}
  const resumed=t.speed
  // A last-second step at highway speed should trigger physical contact.
  resetFlow(t,p.s-3.2,32)
  moveTraffic(0)
  window.positionAt(4.37,0,0)
  flow(.02);moveTraffic(.02)
  const blocked=t.speed===0 && !bodyAt(p.x,p.z,t.root,.34)
  return {gap,speed,resumed,blocked}
 }
 window.duneMechanics=()=>{
    go('route',15360)
    trip.density=0
    const at=(s,d)=>{
      const q=along(s)
      Object.assign(p,{s,x:q.x-d*Math.cos(q.angle),z:q.z+d*Math.sin(q.angle),angle:q.angle+Math.PI/2,speed:0})
    }
    at(15360,26)
    heading=p.angle
    frame(previous+50)
    const bank=ride.root.rotation.x
    const lift=ride.root.position.y
    const z=ride.root.position.z
    keys.add('KeyW')
    for(let j=0;j<64;j++)frame(previous+50)
    keys.clear()
    const travel=Math.hypot(z-p.z,ride.root.position.x-along(15360).x+26*Math.cos(along(15360).angle))
    go('route',15334);exit();finishTransfer()
    at(15334,13.05)
    interact()
    for(let j=0;j<40;j++)frame(previous+50)
    const sat=!!seat?.beach&&seated===1
    interact()
    for(let j=0;j<40;j++)frame(previous+50)
    return {sat,stood:!seat,bank,lift,travel}
 }
 window.duneWalk=()=>{
   go('route',15360);trip.weather=1;trip.density=0
   exit();finishTransfer()
   const a=along(15360),c=Math.cos(a.angle),sn=Math.sin(a.angle)
   p.x=a.x-22*c;p.z=a.z+22*sn;p.angle=facing=a.angle+Math.PI/2
   gait.stop()
   const ground=[]
   // This harness replaces present(), so Three never gets its usual render
   // pass to propagate the terrain tiles' local origins into matrixWorld.
   area.group.traverse(obj=>{
     if(obj.name==='Terrain surface'){
       obj.updateWorldMatrix(true,false)
       ground.push(obj)
     }
   })
   const ray=new T.Raycaster(new T.Vector3(),new T.Vector3(0,-1,0))
   let peak=-100,clearance=1000,error=0,samples=0,crest=0
   for(const leg of [1,-1]){
    if(leg<0)p.angle+=Math.PI
    keys.add("KeyW")
    for(let i=0;i<390;i++){
      pitch=i>123&&i<166?.68:-.26
      frame(previous+50)
      const {x,y,z}=avatar.root.position
      const q=project(x,z,p.s)
      peak=Math.max(peak,y)
      if(y>.7)crest++
      if(i%3===0){
       ray.ray.origin.set(x,50,z)
       const hits=ray.intersectObjects(ground,false)
       if(!hits.length)throw Error('Missing sand mesh')
       samples++
       error=Math.max(error,Math.abs(y-.019-hits[0].point.y))
      }
      const cam=camera.position
      clearance=Math.min(clearance,cam.y-area.height(cam.x,cam.z))
      if(leg>0?q.d>36:q.d<22)break
    }
    keys.clear();gait.stop()
    if(leg>0&&project(p.x,p.z,p.s).d<36)throw Error('Blocked on the dune')
   }
   return {peak,clearance,error,crest,samples,returned:project(p.x,p.z,p.s).d}
 }
 window.toSurf=()=>{
   go('route',15330)
   trip.density=0;trip.weather=1
   exit();finishTransfer()
   function headAt(s,d){
      const a=along(s)
      p.angle=Math.atan2(p.x-a.x+Math.cos(a.angle)*d,p.z-a.z-Math.sin(a.angle)*d)
      gait.stop()
   }
   function walkFor(frames){
      keys.add('KeyW')
      for(let j=0;j<frames;j++)frame(previous+50)
      keys.clear()
      gait.stop()
   }
   headAt(15339,-6.2)
   walkFor(120)
   headAt(15339,65)
   // Stop for the existing wading checks at the former shoreline boundary.
   keys.add('KeyW')
   for(let j=0;j<1123&&surf(p.x,p.z)<.03;j++)frame(previous+50)
   keys.clear()
   gait.stop()
   let min=Infinity,max=-Infinity
   const q=surf(p.x,p.z)
   const footprints=scene.getObjectByName('Sand tracks').visible
   for(let j=0;j<150;j++){
     frame(previous+50)
     if(shoreFoot){
       min=Math.min(min,shoreFoot.depth)
       max=Math.max(max,shoreFoot.depth)
     }
   }
   const y=avatar.root.position.y,cam=camera.position.y
   walkFor(230)
   const swimming=!!shoreFoot?.swim
   headAt(15339,-6)
   // Stop on the road. A fixed number of frames can overshoot it
   // because speed through the wash varies with wave phase.
   keys.add('KeyW')
   for(let j=0;j<1650&&project(p.x,p.z,p.s).d>4;j++)frame(previous+50)
   keys.clear()
   gait.stop()
   return {min,max,q,swimming,footprints,y,cam,returned:project(p.x,p.z,p.s).d}
 }
 window.dipTest=highBeams
 window.atPier=(u=0,v=0)=>{
   const a=Math.atan2(107.41,194.59)
   Object.assign(p,{x:-16281.63+u*Math.cos(a)+v*Math.sin(a),z:-2922.66-u*Math.sin(a)+v*Math.cos(a),angle:Math.PI+a})
   gait.stop()
 }
 window.trip=trip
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
   let shoved=false,clearance=Infinity
   for(let i=0;i<85;i++){
     frame(previous+100)
     if(obstacle.pushed)shoved=true
     if(obstacle.enabled && obstacle.root.visible)clearance=Math.min(clearance,-clearanceHit(p,bumper(obstacle)))
   }
   keys.clear()
   const advance=p.s-700
   obstacle.desired=speed
   trip.density=2
   return {signals:[...signals],passed,minGap,shoved,clearance,advance}
 }
 window.testCoast=()=>{
    const t=newTrip(),v={...along(9),speed:0}
    engage(t,v)
    let serviceCount=0,turnCount=0,peak=0,plugs=0
    for(let i=0;i<990000&&turnCount<2;i++){
      const event=cruise(t,v,.1,3)
      peak=Math.max(peak,v.speed*2.237);if(event==='service'){serviceCount++;if(simulateBreak(t,v))plugs++}
      if(event==='turn')turnCount++
      tick(t,.1,v.speed,3,false)
      if(!Number.isFinite(v.x+v.z+v.s+v.angle)||t.tanks[3]<=0)throw Error('Route failed at '+v.s)
    }
    return {serviceCount,turnCount,peak,plugs,distance:t.mileage}
 }
 window.runCruise=(n)=>{
   for(let i=0;i<n;i++){
     frame(previous+100,true)
     if(trip.auto&&trip.water>70&&!transfer)break
   }
 }
 
 window.step=(n,draw)=>{
 for(let i=0;i<n;i++)frame(previous+1000/60)
 if(draw)render(scene,camera,1)
 return {...p,lookX:camera.rotation.x,lookY:camera.rotation.y,orbit,pitchView,seated,cars:traffic.filter(a=>a.root.visible).length,view,parked,pack,beam:scene.userData.beam.intensity,light:scene.userData.cabin.intensity,act:store.action?.kind,target:area.id==="route"&&parked?store.at(parked,model)?.text:"",area:area.id,trip,model,modal,time,morning,boost,visits,current:current?.name,paint:ride.coat.color.getHex(),calls:renderer.info.render.calls,triangles:renderer.info.render.triangles}
 }
 window.step(1,false)
 `,
      ),
    })
  })
  await page.route('https://i.ytimg.com/**', (r) =>
    r.fulfill({ status: 200, body: '' }),
  )
  // Software WebGL can spend more than 30s compiling shaders on a cold load.
  page.setDefaultNavigationTimeout(120000)
  await page.goto(server.resolvedUrls.local[0]+'?malibu')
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
  const first = await snap('sunset')
  assert.equal(first.model, 3)
  const occupant = () => page.evaluate(() => window.occupant())
  const driving = { visible: true, seated: true, walking: false }
  assert.deepEqual(await occupant(), driving)
  const directions = await page.evaluate(() => window.driverAlignment())
  console.log('Cockpit to exterior alignment', directions)
  assert(
    directions.length === 6 &&
      directions.every(
        (d) => d.x < -0.3 && Math.abs(d.z - driverSeat.eye[2]) < 0.08 && d.forward < -0.92,
      ),
  )
  await key('m')
  await key('f')
  await step(54)
  assert(await page.evaluate(() => window.hinge() < -1))
  await step(101)
  assert.equal(await page.evaluate(() => window.hinge()), 0)
  await snap('walker')
  const foot = await step(0)
  const gaze = await move('ArrowUp', 65)
  assert(gaze.lookX > 1 && gaze.x === foot.x && gaze.z === foot.z)
  await key('Home')
  assert.deepEqual(await occupant(), {
    visible: false,
    seated: false,
    walking: true,
  })
  await key('f')
  await step(55)
  assert(await page.evaluate(() => window.hinge() < -1))
  await step(101)
  assert.deepEqual(await occupant(), driving)
  for (const v of [1, 2, 3, 4, 5, 6, 0]) {
    await page.evaluate((n) => window.cameraModeForTest(n), v)
    const before = await step(1)
    const up = await move('ArrowUp', 74)
    assert(
      up.lookX > 1.09 && up.speed === 0 && up.view === v,
      'Up in camera ' + v,
    )
    const pan = await move('ArrowLeft', 184)
    assert(
      pan.lookY - before.lookY > 2 * Math.PI &&
        pan.angle === before.angle &&
        pan.speed === 0,
      'Pan ' + v,
    )
    const down = await move('ArrowDown', 150)
    assert(
      down.lookX < -1.15 && down.x === before.x && down.z === before.z,
      'Down ' + v,
    )
    await key('Home')
  }
  console.log('Free look in all camera modes')
  await key('8')
  await page.locator('#styleStudio[open] #editCar').click()
  await page.locator('#plateText').fill('pch-101')
  assert.equal(await page.locator('#plateText').inputValue(), 'PCH101')
  await page.locator('#options [title="Pacific blue"]').click()
  await page.locator('#discardStyle').click()
  assert.equal((await step()).paint, first.paint)
  await key('8')
  // Ready-made characters have no face options. The custom figure does.
  assert.equal(
    await page
      .locator('#options [data-character][aria-pressed=true]')
      .getAttribute('data-character'),
    'pf',
  )
  assert.equal(await page.locator('#options [data-style-option]').count(), 0)
  await page.locator('#options [data-character=pm]').click()
  await page.locator('#saveStyle').click()
  const savedStyle = () =>
    page.evaluate(() => JSON.parse(localStorage.getItem('coastline.style.v1')))
  assert.equal((await savedStyle()).character, 'pm')
  // Wait for the Rocketbox avatar to mount, then save again so dress() runs
  // with the same ready-made character; legacy garments must stay hidden.
  await page.waitForFunction(() => window.occupantAvatar())
  await key('8')
  await page.locator('#saveStyle').click()
  assert.equal(await page.evaluate(() => window.legacyGarmentsVisible()), 0)
  await key('8')
  await page.locator('#options [data-character=classic]').click()
  await page.locator('#options [title="Kai"]').click()
  await page.locator('#styleStudio[open] #editCar').click()
  await page.locator('#plateText').fill('pch 101')
  await page.locator('#saveStyle').click()
  assert.equal(await page.evaluate(() => window.occupantSkinVisible()), true)
  assert.equal(await page.evaluate(() => window.legacyGarmentsVisible()) > 0, true)
  const style = await savedStyle()
  assert.equal(style.character, 'classic')
  assert.equal(style.face, 3)
  assert.equal(style.plate, 'PCH 101')
  await key('8')
  await page.locator('#resetStyle').click()
  await page.locator('#saveStyle').click()
  assert.equal((await savedStyle()).character, 'pf')
  console.log('Driver, plate and paint save, cancel and reset')
  console.log('Driver exits and returns to Model Y')
  await page.locator('#satellite').click()
  assert.equal(
    await page.locator('#map').getAttribute('data-satellite'),
    'true',
  )
  await page.locator('#satellite').click()
  await page.locator('#wider').click()
  assert(Number(await page.locator('#map').getAttribute('data-zoom')) < 1)
  await key('x')
  await page.evaluate(() => document.activeElement.blur())
  assert(await page.locator('#deck.big').count())
  await step(10)
  if(!process.env.LOGIC_ONLY)await page.screenshot({
    animations: 'disabled',
    path: '/tmp/infotainment.png',
  })
  const click = (sel) => page.locator(sel).click()
  const shot = async (label) =>
    !process.env.LOGIC_ONLY && page.screenshot({ animations: 'disabled', path: '/tmp/' + label + '.png' })
  await click('[data-tab="6"]')
  await shot('appGrid')
  await click('[data-icon="5"]')
  await click('#split')
  await step(8)
  await shot('surfWeb')
  assert(await page.locator('#liveMap').isVisible())
  await page.route('https://example.org/**', (r) =>
    r.fulfill({ status: 200, contentType: 'text/html', body: 'Page' }),
  )
  await page.locator('#address').fill('https://example.org/california')
  await key('Enter')
  await page.waitForSelector('#pages iframe')
  await click('#bookmark')
  await click('#webTabs > button')
  assert.equal(await page.locator('.savedSite:visible').count(), 1)
  await click('#popBrowser')
  await click('#webMini')
  assert(await page.locator('#webEdge').isVisible())
  await click('#webEdge')
  await click('#webDock')
  await click('[data-tab="1"]')
  await click('[data-track="1"]')
  await click('#split')
  await step(14)
  await shot('musicMap')
  await click('#tuck')
  assert(await page.locator('#carEdge').isVisible())
  await click('#carEdge')
  await key('u')
  await click('#carEdge')
  await step()
  assert(await page.locator('#fm').isVisible())
  await key('u')
  await click('#split')
  await click('[data-tab="4"]')
  assert.equal(await page.locator('#board button').count(), 16)
  await page.locator('#board button').first().click()
  await page.locator('#reflex').click()
  await page.locator('#launch').click()
  await page.locator('#launch').click()
  assert.match(await page.locator('#launch').innerText(), /Too soon/)
  await page.locator('#pairs').click()
  await page.screenshot({ path: '/tmp/arcade.png' })
  await key('Escape')
  await key('n')
  await page.locator('[data-track="2"]').click()
  await page.locator('[data-track="0"]').click()
  await page.locator('[data-tab="3"]').click()
  assert.equal(await page.locator('.pane:visible').count(), 1)
  await page.locator('#density').selectOption({ label: 'Off' })
  assert.equal((await step()).cars, 0)
  await page.locator('#density').selectOption({ label: 'Light' })
  assert.equal((await step()).cars, 4)
  await page.locator('#density').selectOption({ label: 'Normal' })
  assert((await step()).cars > 4)
  await page.screenshot({ path: '/tmp/switches.png' })
  await page.locator('#more').click()
  assert.equal((await step()).trip.limit, 90)
  await key('-')
  assert.equal((await step()).trip.limit, 85)
  for (let i = 0; i < 16; i++) await key('=')
  assert.equal((await step()).trip.limit, 155)
  for (let i = 0; i < 14; i++) await key('-')
  await page.locator('#skyMode').selectOption({ label: 'Rain' })
  await page.locator('[data-tab="0"]').click()
  await key('x')
  await step(280)
  const wet = await snap('squall')
  assert(wet.trip.rain > 0.9)
  await key('c')
  await key('c')
  await key('c')
  await snap('wetglass')
  await key('c')
  await key('f')
  const onFoot = await step(160)
  assert.equal(onFoot.beam, 0)
  assert.equal(onFoot.light, 0)
  await key('f')
  await page.evaluate(() => (window.trip.weather = 1))
  await step(230)
  await page.locator('[data-tab="2"]').click()
  await page.locator('#phoneLinks').click()
  assert.equal(await page.locator('#phones svg').count(), 2)
  await page.locator('#phoneLinks').click()
  await page.locator('#videoUrl').fill('https://youtu.be/aqz-KE-bpKQ')
  await page.route('https://www.youtube-nocookie.com/**', (r) =>
    r.fulfill({ status: 200, body: 'embed requested' }),
  )
  await page.route('https://www.youtube.com/iframe_api', (r) =>
    r.fulfill({
      contentType: 'application/javascript',
      body: 'window.YT={Player:class{pauseVideo(){window.pausedByPip=true}destroy(){}}};window.onYouTubeIframeAPIReady()',
    }),
  )
  await page.route('https://i.ytimg.com/**', (r) =>
    r.fulfill({ status: 200, body: '' }),
  )
  await click('#enqueue')
  assert.equal(await page.locator('#videoQueue > div').count(), 1)
  await shot('newTube')
  await click('#clearVideos')
  await page.locator('#videoUrl').fill('https://youtu.be/aqz-KE-bpKQ')
  await click('#tube button[type=submit]')
  await page.waitForFunction(() => window.YT)
  assert.equal(
    await page.locator('#screen iframe').getAttribute('src'),
    'https://www.youtube-nocookie.com/embed/aqz-KE-bpKQ?autoplay=1&playsinline=1&enablejsapi=1&origin=' +
      encodeURIComponent(new URL(page.url()).origin),
  )
  const initialFrame = await page.locator('#screen iframe').elementHandle()
  await click('#split')
  assert(await page.locator('#liveMap').isVisible())
  await page.locator('#popPlayer').click()
  await click('#miniVideo')
  assert(!(await page.evaluate(() => window.pausedByPip)))
  assert(await page.locator('#screen iframe').isVisible())
  assert(await initialFrame.evaluate(f=>f.getBoundingClientRect().left>=innerWidth))
  await key('u')
  assert(await page.locator('#videoEdge').isVisible())
  assert(await initialFrame.evaluate(f=>f.getBoundingClientRect().left>=innerWidth))
  await click('#videoEdge')
  await key('u')
  assert(await initialFrame.evaluate(f=>f===document.querySelector('#screen iframe') && f.getBoundingClientRect().left<innerWidth))
  const grip = await page.locator('#playerGrip').boundingBox()
  await page.mouse.move(grip.x + 30, grip.y + 15)
  await page.mouse.down()
  await page.mouse.move(221, 141, { steps: 4 })
  await page.mouse.up()
  const after = await page.locator('#playerGrip').boundingBox()
  assert(Math.abs(after.x - 191) < 3)
  const corner = await page.locator('#videoResize').boundingBox()
  const previousSize = await page.locator('#screen iframe').boundingBox()
  await page.mouse.move(corner.x + 8, corner.y + 4)
  await page.mouse.down()
  await page.mouse.move(corner.x + 104, corner.y + 17, { steps: 5 })
  await page.mouse.up()
  const resized = await page.locator('#screen iframe').boundingBox()
  assert(resized.width > previousSize.width + 70)
  assert(Math.abs(resized.width / resized.height - 16 / 9) < 0.012)
  await page.mouse.move(50, 40)
  await page.waitForTimeout(300)
  assert.equal(
    await page
      .locator('#playerGrip')
      .evaluate((el) => getComputedStyle(el).opacity),
    '0',
  )
  assert(await page.locator('#liveMap').isVisible())
  await page.locator('#dockPlayer').click()
  assert(
    await initialFrame.evaluate(
      (n) => n === document.querySelector('#screen iframe'),
    ),
  )
  await click('#stashVideo')
  assert(await initialFrame.evaluate(f=>f.getBoundingClientRect().left>=innerWidth))
  await page.keyboard.press('Backquote')
  assert(!(await page.evaluate(()=>window.pausedByPip)))
  assert(await initialFrame.evaluate(f=>f.getBoundingClientRect().left<innerWidth))
  await click('#dockPlayer')
  await page.locator('[data-tab="0"]').click()
  await key('x')
  assert(await page.locator('#playerGrip').isVisible())
  await click('#endVideo')
  assert.equal(await page.locator('#screen iframe').count(), 0)
  for (let v = 1; v <= 3; v++) await key('c')
  await step(125)
  assert.equal((await snap('cockpit')).view, 3)
  await key('Tab')
  assert.deepEqual(
    await page.evaluate(() => {
      const car = { angle: 0, speed: 27, x: 0, z: 0 }
      const trip = { hour: 22, rain: 0, weather: 1, lamps: 0 }
      const auto = (z, changes = {}, walk = false) =>
        window.dipTest(
          car,
          [{ root: { visible: true, position: { x: 2, z } } }],
          { ...trip, ...changes },
          walk,
        )
      return [
        auto(17),
        auto(-58),
        auto(-170),
        auto(-170, { rain: 0.9 }),
        auto(-170, { hour: 12 }),
        auto(-58, { lamps: 2 }),
        auto(-58, { lamps: 2 }, true),
      ]
    }),
    [true, false, true, false, false, true, false],
  )
  await click('#beams')
  assert.equal((await step()).trip.lamps, 1)
  await key('5')
  assert.equal((await step()).trip.lamps, 2)
  await key('5')
  assert.equal((await step()).trip.lamps, 0)
  await click('[data-view="6"]')
  assert.equal((await step()).view, 6)
  await key('6')
  assert.equal((await step()).view, 0)
  await key('6')
  assert.equal((await step()).view, 6)
  await key('Tab')
  await click('[data-view="3"]')
  await click('#sweepMode')
  assert.equal((await step()).trip.wipers, 1)
  await key('/')
  assert.equal((await step()).trip.wipers, 2)
  await key('/')
  assert.equal((await step()).trip.wipers, 3)
  await key('/')
  assert.equal((await step()).trip.wipers, 4)
  await key('/')
  assert.equal((await step()).trip.wipers, 5)
  await key('/')
  assert.equal((await step()).trip.wipers, 0)
  await click('[data-cabin="5"]')
  assert((await step()).trip.dome)
  await click('[data-cabin="5"]')
  await click('[data-cabin="6"]')
  assert((await step()).trip.visor)
  await click('[data-cabin="6"]')
  await key('Tab')
  await page.mouse.move(970, 340)
  await page.mouse.down()
  await page.mouse.move(310, 40, { steps: 8 })
  await page.mouse.up()
  const looking = await step(120)
  assert(looking.orbit > Math.PI && looking.pitchView > 1)
  await key('Home')
  assert.equal((await step()).orbit, 0)
  await key('j')
  assert((await step(80)).trip.aperture > 0.95)
  await key('k')
  assert((await step(10)).trip.arm)
  await key('z')
  assert((await step(10)).trip.smoking)
  await snap('wrist')
  await key('z')
  await key('l')
  assert.equal((await step(10)).view, 4)
  await snap('outside')
  await key('j')
  assert.equal((await step()).view, 3)
  await key('c')
  await key('v')
  assert.equal((await step()).model, 3)
  assert.equal((await step()).modal, 'travel')
  assert((await page.locator('#summary').textContent()).includes('Swell'))
  await key('Escape')
  const crossing = await page.evaluate(() => window.crossing())
  console.log('Pedestrian crossing', crossing)
  assert(crossing.blocked)
  assert(crossing.gap > 3 && crossing.speed < 0.1 && crossing.resumed > 1)
  await page.evaluate(() => window.go('route', 15330))
  const wholeTrip = await page.evaluate(() => window.testCoast())
  console.log('Round trip simulation', wholeTrip)
  assert.equal(wholeTrip.turnCount, 2)
  assert(wholeTrip.peak > 84 && wholeTrip.peak < 86 && wholeTrip.plugs > 0)
  assert(wholeTrip.distance > 1450000)
  await key('Escape')
  await page.locator('#saveTrip').click()
  await page.locator('#resume').click()
  await page.evaluate(() => (window.trip.food = 8))
  await key('Escape')
  await page.locator('#loadTrip').click()
  assert((await step()).trip.food > 70)
  await key('b')
  await page.locator('[data-supply="water"]').click()
  const hydration = await step(40)
  assert.equal(hydration.view, 3)
  const opened = await step(116)
  console.log(
    'water state',
    opened.pack,
    hydration.trip.water,
    opened.trip.water,
  )
  assert(
    opened.trip.water - hydration.trip.water > 10 &&
      opened.pack.ml === 375 &&
      opened.pack.water === 3,
  )
  assert.equal((await step(6)).view, 0)
  await key('u')
  assert(
    await page
      .locator('#hud')
      .evaluate((el) => el.classList.contains('cinema')),
  )
  await key('u')
  await key('t')
  await page.locator('#search').fill('Malibu')
  await page.locator('#navigate').click()
  assert.equal((await step()).trip.destination.name, 'Malibu')
  await key('g')
  assert((await move('ArrowRight', 24)).trip.auto)
  await key('Home')
  const movingNorth = await step(176)
  assert(movingNorth.trip.auto && movingNorth.s > 15340)
  await key('x')
  await step(8)
  assert(await page.locator('#lanes').isVisible())
  await page.screenshot({ animations: 'disabled', path: '/tmp/assisted.png' })
  await key('x')
  await key('a')
  assert(!(await step()).trip.auto)
  await key('t')
  await page.locator('#search').fill('fuel')
  await page.locator('#autogo').click()
  const stopped = await step(1080)
  console.log('Station', stopped.s, stopped.speed, stopped.trip)
  assert(!stopped.trip.auto && stopped.speed === 0)
  await snap('chargingBay')
  await key('f')
  const landed = await step(156)
  const side =
    (landed.x - stopped.x) * Math.cos(stopped.angle) -
    (landed.z - stopped.z) * Math.sin(stopped.angle)
  assert(side < -1.5)
  await page.evaluate(() => window.walkToCounter())
  await key('e')
  const charging = await step(96)
  console.log('Charging', charging.act, charging.target)
  assert(charging.trip.charging && charging.trip.tanks[3] < 100)
  await snap('chargingNow')
  const inside = await move('w', 311)
  assert(inside.parked)
  const walked = Math.hypot(inside.x - stopped.x, inside.z - stopped.z)
  console.log(
    'Walked from bay',
    walked,
    inside.parked.x,
    inside.parked.z,
    inside.x,
    inside.z,
    inside.angle,
  )
  assert(walked > 8.8 && walked < 10.6)
  await snap('pacificCafe')
  const chips = await move('a', 169)
  console.log('Chips', chips.target, chips.x, chips.z, chips.angle)
  assert(chips.target.includes('chips'))
  await key('e')
  await step(60)
  const water = await move('d', 338)
  console.log('Water', water.target, water.x, water.z, water.angle)
  assert(water.target.includes('water'))
  await key('e')
  await step(65)
  await snap('cooler')
  await move('a', 169)
  await key('e')
  await page.locator('#ask').click()
  if (!process.env.LOGIC_ONLY)
    await page.screenshot({ path: '/tmp/checkout.png' })
  await click('[data-buy="coffee"]')
  await page.locator('#pay').click()
  const paid = await step(105)
  assert.equal(paid.pack.cash, 4250)
  assert.equal(paid.pack.sips, 3)
  await key('4')
  assert.equal((await step(190)).pack.sips, 2)
  assert.equal(paid.pack.food, 3)
  assert.equal(paid.pack.water, 4)
  await key('2')
  await step(60)
  await snap('sip')
  const waterLeft = await step(115)
  assert(waterLeft.pack.water === 4 && waterLeft.pack.ml === 250)
  await key('1')
  const ate = await step(190)
  assert.equal(ate.pack.food, 2)
  assert(ate.trip.tanks[3] === 100 && !ate.trip.charging)
  const door = await move('d', 236)
  assert(door.target.includes('restroom'))
  await key('e')
  assert((await step(210)).trip.comfort > 99)
  await move('a', 235)
  const back = await move('s', 311)
  console.log('Back', back.x, back.z, back.target)
  await key('f')
  assert(!(await step(510)).parked)
  await page.evaluate(() => (window.trip.hour = 22))
  await step(15)
  await snap('night')
  await key('g')
  await page.evaluate(() => {
    window.trip.water = 10
    window.runCruise(3000)
  })
  const serviced = await step()
  assert(serviced.trip.water > 70 && serviced.trip.auto)
  await key('g')
  await page.evaluate(() => {
    window.trip.hour = 17.4
    window.go('sm')
  })
  await snap('santa')
  await key('f')
  assert((await step()).parked)
  await step(155)
  await page.evaluate(() => {
    window.walkToCounter()
  })
  await snap('front')
  const caf = await move('w', 578)
  console.log(caf)
  assert.equal(caf.current, 'Dune Café')
  await snap('coffee')
  for (let i = 0; i < 3; i++) {
    if (i) {
      await move('s', 412)
      await move('a', 649)
      await move('w', 412)
    }
    await key('e')
    const at = await step()
    console.log(at.current, at.x, at.z)
    assert.equal(at.modal, 'shop')
    if (i === 0) {
      await page.locator('[data-menu="cold-brew"]').click()
      await page.locator('#payCafe').click()
    } else await page.locator('[data-choice="0"]').click()
    const result = await step(240)
    if (i === 0) {
      assert.equal(result.pack.sips, 2)
      await key('4')
      const sip = await step(185)
      assert.equal(sip.pack.sips, 1)
      assert(sip.boost > sip.time)
    }
    if (i === 1) assert.equal(result.paint, 0x129ecf)
    if (i === 2) assert(result.morning)
  }
  await key('r')
  assert(!(await step()).parked)
  await key('t')
  await page.locator('#search').fill('Santa Monica Pier')
  await page.screenshot({ path: '/tmp/localmap.png' })
  await page.locator('#navigate').click()
  assert((await step()).trip.nav.line.length > 4)
  await key('t')
  await page.locator('[data-stop="12"]').click()
  await page.screenshot({ path: '/tmp/travel.png' })
  await page.locator('#fast').click()
  const wharf = await snap('wharf')
  assert.equal(wharf.area, 'sf')
  await key('t')
  await page.locator('[data-stop="8"]').click()
  await page.locator('#fast').click()
  const road = await snap('sur')
  assert.equal(road.area, 'route')
  const moving = await move('w', 130)
  assert(moving.s > road.s + 10)
  await page.evaluate((s) => window.go('route', s - 11), wharf.s)
  assert.equal((await move('w', 180)).area, 'sf')
  await key('t')
  await page.locator('[data-stop="0"]').click()
  await page.locator('#fast').click()
  await key('t')
  await page.locator('#search').fill('Santa Monica Pier')
  await page.locator('#fast').click()
  await snap('pacific')
  await key('v')
  assert.equal((await step()).model, 3)
  await key('Escape')
  await page.evaluate(() => window.go('route', 15444))
  await key('f')
  await step(155)
  await page.evaluate(() => window.positionAt(16, 1))
  await key('e')
  const lowering = (await step(48)).seated
  assert(lowering > 0 && lowering < 1)
  assert.equal((await step(72)).seated, 1)
  await key('2')
  assert.equal((await step(55)).act, 'water')
  await step(107)
  await key('e')
  assert.equal((await step(120)).seated, 0)
  await page.evaluate(() => window.positionAt(13.54, -10.42))
  await move('w', 162)
  await key('z')
  assert((await step()).trip.smoking)
  await key('z')
  await key('e')
  await click('[data-hire="1"]')
  await click('#takeKeys')
  assert.equal((await step(35)).model, 3)
  const rented = await step(85)
  assert.equal(rented.model, 1)
  assert(rented.parked)
  assert.equal(rented.pack.cash, 2500)
  await key('f')
  assert((await step()).parked)
  await move('s', 188)
  await key('f')
  assert(!(await step()).parked)
  await key('y')
  assert.equal((await step()).view, 5)
  await step(65)
  await snap('roofline')
  await key('c')
  await key('f')
  await step(155)
  await page.evaluate(() => window.positionAt(17, -10.42))
  await key('e')
  await click('[data-hire="3"]')
  await click('#takeKeys')
  const returned = await step(118)
  assert.equal(returned.model, 3)
  assert.equal(returned.pack.cash, 2500)
  await key('r')
  assert.equal((await step()).trip.hasCup, true)
  await key('Escape')
  await click('#saveTrip')
  await click('#resume')
  await key('4')
  assert.equal((await step(180)).pack.sips, 0)
  await key('Escape')
  await click('#loadTrip')
  assert.equal((await step()).pack.sips, 1)
  const flow = await page.evaluate(() => window.testTraffic())
  console.log('Highway traffic with and without assist', flow)
  assert(flow.signals.includes(1) && flow.signals.includes(-1))
  assert(flow.passed && flow.minGap > 6)
  // Traffic recycles the displaced actor once it is 85 m behind the player.
  // Check actual body separation throughout contact instead of its respawn station.
  assert(flow.shoved && flow.clearance >= -1e-6 && flow.advance > 80)
  await key('[')
  assert.equal((await move('a', 3)).trip.signal, -1)
  await key('t')
  await page.locator('#search').fill('Malibu Pier')
  await page.locator('#fast').click()
  const pier = await step()
  assert(Math.abs(pier.s - 17698) < 1)
  await key('f')
  await step(155)
  await page.evaluate(() => window.atPier(1.36, 16))
  await step(9)
  await key('e')
  assert((await step()).visits['pier-Maya'])
  for (const side of [-1, 1]) {
    await page.evaluate((x) => window.atPier(x, 26), 3.85 * side)
    await key('e')
    assert.equal((await step(120)).seated, 1)
    await key('4')
    const cup = await step(185)
    assert.equal(cup.pack.sips, side < 0 ? 0 : 2)
    assert.equal(cup.pack.coffee, 1)
    await key('e')
    assert.equal((await step(120)).seated, 0)
  }
  await page.evaluate(() => window.atPier())
  await page.keyboard.down('Shift')
  const tip = await move('w', 2520)
  await page.keyboard.up('Shift')
  const deckLength = Math.hypot(tip.x + 16281.63, tip.z + 2922.66)
  console.log('Distance walked to pier railing', deckLength)
  assert(tip.parked && deckLength > 220 && deckLength < 222)
  assert.deepEqual(errors, [])
  const bank = await page.evaluate(() => window.duneMechanics())
  console.log('Dune driving and beach seat', bank)
  assert(
    bank.sat &&
      bank.stood &&
      bank.lift > 0.15 &&
      bank.bank > 0.05 &&
      bank.travel > 2,
  )
  const dune = await page.evaluate(() => window.duneWalk())
  console.log('Sand ridge round trip', dune)
  assert(
    dune.peak > 1.19 &&
      dune.crest > 10 &&
      dune.error < 0.001 &&
      dune.samples > 100 &&
      dune.clearance > 0.225 &&
      dune.returned < 22,
  )
  const tide = await page.evaluate(() => window.toSurf())
  console.log('Footpath to the surf and back', tide)
  assert(tide.q > -0.2 && tide.q <= 0.141 && tide.footprints)
  assert(
    tide.max > 0.25 &&
      tide.max - tide.min > 0.2 &&
      tide.y < -2.4 &&
      tide.cam > tide.y + 0.8,
  )
  assert(tide.swimming && tide.returned <= 4)
  assert.deepEqual(errors, [])
  const motion = await page.evaluate(() => window.checkTransitions())
  console.log('Cruise, driver-side approach, saves and indoor seating', motion)
  assert(
    motion.first < 0.001 &&
      motion.headingStep < 0.02 &&
      motion.mismatch < 1e-6 &&
      motion.drift < 0.32,
  )
  assert(Math.abs(motion.lane - 4.37) < 0.45)
  assert(
    motion.ml === 375 &&
      motion.out < -1.52 &&
      motion.maxX < 0 &&
      Number.isFinite(motion.maxX) &&
      motion.clear,
  )
  assert.deepEqual(motion.seats, [1, 1])
  assert.deepEqual(errors, [])
  console.log('California checks passed')
} finally {
  await browser.close()
  await server.close()
}
