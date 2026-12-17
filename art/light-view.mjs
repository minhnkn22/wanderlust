// Deterministic scene capture, independent of the saved driver settings.
import { createServer } from 'vite'
import { chromium } from 'playwright'
import { readFileSync, existsSync, mkdirSync, writeFileSync } from 'node:fs'
import assert from 'node:assert/strict'
const out = process.argv[2] || 'dist/light-test'
mkdirSync(out, { recursive: true })
const cases = {
  raggedDrive: [406029, 16.9, 1, 0, 0],
  simeon: [428000, 21.5, 1, 0, 0],
  canyon: [409177, 21.5, 1, 0, 0],
  canyon2: [410043, 21.5, 1, 0, 0],
  canyon3: [414341, 21.5, 1, 0, 0],
  bluff: [406147, 17.38, 1, 0, 0],
  raggedLook: [406128, 17.22, 1, 0, 0],
  creekTable: [18566, 17.12, 1, 0, 0],
  smTable: [0, 16.88, 1, 0, 0],
  creekJunction: [18566, 16.8, 1, 0, 0],
  creekInland: [18566, 16.8, 1, 0, 0],
  creekReturn: [18566, 16.8, 1, 0, 0],
  creekServe: [18566, 17.13, 1, 0, 0],
  creekHost: [18566, 17.13, 1, 0, 0],
  creekCounter: [18566, 17.13, 1, 0, 0],
  creekPatio: [18566, 17.13, 1, 0, 0],
  creekDelivery: [18566, 16.55, 1, 0, 0],
  smOutlet: [0, 16, 1, 0, 0],
  creekMall: [18566, 17.13, 1, 0, 0],
  smMall: [0, 15.8, 1, 0, 0],
  creekBarber: [18566, 15, 1, 0, 0],
  smBoutique: [0, 15, 1, 0, 0],
  creekWalk: [18566, 17.13, 1, 0, 0],
  smHost: [0, 17.13, 1, 0, 0],
  sfCounter: [0, 17.13, 1, 0, 0],
  creekGold: [18566, 17.36, 1, 0, 0],
  creekNight: [18566, 19.1, 1, 0, 0],
  creekCafe: [18566, 17.13, 1, 0, 0],
  creekCross: [18566, 17.22, 1, 0, 0],
  creekStreet: [18566, 16.6, 1, 0, 0],
  smStreet: [0, 16.6, 1, 0, 0],
  sfStreet: [0, 16.6, 1, 0, 0],
  dreamStart: [17698, 17.22, 1, 0, 0],
  barista: [
    17698,
    16.92,
    1,
    0,
    -1.6,
    1,
    196,
    8.02,
    false,
    false,
    0,
    1.56,
    -0.075,
  ],
  west: [17698, 17.57, 1, 0, -1.54, 1, 211, 8.0, false, false, 0, 1.56, -0.062],
  dusk: [17698, 18.25, 1, 0, 0, 1, 174, 7.67, false, false, 0, 1.68, 0.041],
  dolphin: [
    17698,
    17.48,
    1,
    0,
    -1.58,
    1,
    214,
    8.02,
    false,
    false,
    0,
    1.27,
    -0.042,
  ],
  sunsetSeat: [17698, 17.56, 1, 0, 0, 1, null, 8.2],

  pierWalk: [17698, 17.26, 1, 0, 0, 1, 174, 5.1, false, false, 0, 1.67, 0.052],
  pierNight: [
    17698,
    18.23,
    1,
    0,
    0.14,
    1,
    179,
    5.1,
    false,
    false,
    0,
    1.61,
    0.075,
  ],
  espresso: [
    17698,
    16.83,
    1,
    0,
    -1.29,
    1,
    194.5,
    5.1,
    false,
    false,
    0,
    1.64,
    0.014,
  ],
  pacific: [
    17698,
    17.48,
    1,
    0,
    0.62,
    1,
    206,
    5.1,
    false,
    false,
    0,
    1.57,
    -0.075,
  ],
  twin: [
    17698,
    16.8,
    1,
    0,
    Math.PI - 0.45,
    1,
    216,
    5.1,
    false,
    false,
    0,
    1.57,
    0.102,
  ],

  counter: [15444, 16.8, 1, 0, 0],
  cooler: [15444, 16.8, 1, 0, 0],
  tables: [15444, 16.8, 1, 0, 0],
  lobby: [15444, 16.8, 1, 0, 0],
  boutique: [15444, 16.8, 1, 0, 0],
  waterfront: [15444, 16.8, 1, 0, 0],
  bottle: [15339, 16, 1, 3, 0],
  lighter: [15339, 16, 1, 3, 0],
  brew: [15444, 16.8, 1, 0, 0],
  waterwalk: [15444, 16.8, 1, 0, 0],
  smokefoot: [15444, 16.8, 1, 0, 0],
  unlatched: [15330, 16.64, 1, 0, 0],
  passenger: [15444, 15.2, 1, 0, 0],
  coldBrew: [17698, 16.64, 1, 0, 0],
  stepping: [15330, 16.64, 1, 0, 0],
  outside: [15330, 16.64, 1, 0, 0],
  dash: [15330, 14.7, 1, 3, -0.59],
  helm: [15330, 16, 1, 3, 0],
  pools: [26074.256, 14.5, 1, 0, 0, 1, null, 14.7],
  pools2: [26090.25, 14.5, 1, 0, 0, 1, null, 15.1],
  ventura: [23050, 15, 1, 0, 0, 1, null, 5.1],
  wetRoad: [23737, 15, 3, 0, 0, 1, null, 13.5],
  driver: [15330, 15.73, 1, 6, -1.94, 1, null, 3.8],
  open: [15330, 15.73, 1, 6, -1.59, 1, null, 3.8],
  pearl: [15330, 15.9, 1, 6, 2.29, 1, null, 4.8],
  tail: [15330, 17.54, 1, 6, 0.74, 1, null, 2.85],
  profile: [15330, 14.7, 1, 6, 1.46, 1, null, 5.9],
  trail: [15332, 16, 1, 0, 0.12, 1, 47, 4.27, true, true],
  portrait: [15332, 16, 1, 0, 0.43, 1, 47, 3.26, true],
  reverse: [15444, 16.8, 1, 3, -0.56, 1, null, 5.4, false, false, -0.24],
  leap: [15332, 17.28, 1, 0, 0.2, 1, 45, 5.4, true, true],
  landing: [15332, 17.28, 1, 0, 0.2, 1, 45, 5.4, true, true],
  sprint: [15332, 16, 1, 0, 0.2, 1, 45, 5.4, true, true],
  strand: [15332, 15.7, 1, 0, 0.64, 1, 50, 2.8],
  cove: [15332, 16.35, 1, 0, 0.39, 1, 48, 5.25],
  dunes: [15350, 17.53, 1, 0, 0.59, 1, 49, 5.25],
  jetty: [17698, 14.4, 1, 0, 1.21, 1, 82, 6.3],
  squall: [15332, 15, 3, 0, 0.46, 1, 50, 5.3],
  stroll: [15332, 16, 1, 0, 0.5, 1, 53, 5.25, true],
  pace: [15332, 16, 1, 0, 0.35, 1, 53, 5.25, true, true],
  prints: [15332, 16, 1, 0, 0.08, 1, 49, 4.38, true, true],
  returnWalk: [15332, 17.1, 1, 0, -0.5, 1, 51, 4.6, true, true],
  budget: [15332, 16, 1, 0, 0.48, 2, 49, 4],
  ebb: [15332, 15.7, 1, 0, 0.64, 1, 50, 5.74],
  villas: [15637, 15.9, 1, 0, -0.69],
  bay: [15755, 16.3, 1, 0, 0.71],
  shore: [15345, 15.4, 1, 0, 0.31],
  drive: [15584, 16.2, 1, 3, -0.28],
  town: [15710, 19.2, 1, 0, -0.4],
  grove: [15327, 16.1, 1, 0, -0.45],
  sunset: [15330, 17.54, 1, 0, 0.19],
  day: [15580, 13.5, 1, 0, -0.34],
  rain: [15330, 17.45, 3, 3, 0],
  ocean: [15330, 17.57, 1, 4, 0.9],
  night: [15386, 21, 3, 0, 0.01],
  cabin: [15330, 17.53, 1, 3, 0],
  coast: [15990, 15.2, 1, 0, 1.08],
  light: [15330, 17.54, 1, 0, 0.19, 2],
  fog: [15330, 8, 2, 0, 0.19],
}
const profile = process.env.LAB_PROFILE
  ? JSON.parse(readFileSync(process.env.LAB_PROFILE, 'utf8'))
  : null
if (profile)
  for (const [key, [offset, ...camera]] of Object.entries(profile.shots))
    cases[key] = [profile.start + offset, ...camera]
const server = await createServer({
  server: { host: '127.0.0.1', port: 5213 },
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
  const page = await browser.newPage({ viewport: { width: 1152, height: 648 } })
  const errors = []
  page.setDefaultTimeout(150000)
  page.on('pageerror', (e) => {
    errors.push(e.message)
    console.log(e.stack)
  })
  page.on('console', (m) => {
    if (m.type() === 'error') {
      errors.push(m.text())
      console.log(m.text().slice(0, 2400))
    }
  })
  await page.addInitScript(() => {
    let n = 122
    Math.random = () =>
      (n = (Math.imul(1664525, n) + 1013904223) >>> 0) / 4294967296
  })
  await page.route('**/src/play.js*', async (route) => {
    const response = await route.fetch()
    await route.fulfill({
      response,
      body: (await response.text()).replace(
        'renderer.setAnimationLoop(frame)',
        `
   const draw=present; present=()=>{}
   let vantage
   window.prepareView=([[s,h,weather,v,theta,mode=1,dist,stamp,foot,moving,down,height,tilt],name])=>{
     endSmoke(trip);camera.clearViewOffset()
     const districtView=name.match(/^(.+)(Street|Junction|Inland|Return|Mall|Barber|Boutique|Outlet|Delivery|Table|Gold|Night|Cafe|Cross|Host|Counter|Serve|Patio|Walk)$/)
     if(districtView){
       go(districtView[1])
       trip.weather=weather;trip.density=0;trip.graphics=mode
       const shop=area.plan.venues.find(v=>v.kind==='cafe')||area.plan.venues[0]
       const viewName=districtView[2]
       const unit=area.plan.shops.find(v=>v.kind===viewName.toLowerCase())
       if(viewName==='Table'){
        const spot=name==='smTable'?shop.seats[0]:area.plan.street?.patios[0]?.seats[0]||shop.seats[0]
        parked={...p};Object.assign(p,{x:spot.x-.86,z:spot.z})
        interact();store.dine(shop.menu.filter(r=>['latte','club'].includes(r.id)),15,shop,seat)
        for(let j=0;j<Math.floor((store.action.duration-.85)*20);j++)frame(previous+50)
       }
       if(viewName==='Delivery'){
        parked={...p};pack.job=offer(area.plan,shop,pack)
        const [x,z]=area.plan.mall.front
        Object.assign(p,{x:x+5.8,z:z+2,angle:Math.PI/2});facing=p.angle
       }
       if(['Junction','Inland','Return'].includes(viewName))Object.assign(p,{x:3,z:120})
       if(unit)Object.assign(p,{x:unit.x-1,z:unit.z})
       if(['Host','Counter','Serve'].includes(viewName)){
         parked={...p}
         Object.assign(p,{x:shop.counter.x-1.28,z:shop.z,angle:-Math.PI/2})
         facing=p.angle
       }
       if(viewName==='Serve'){
         store.counter('coffee',shop.name,shop.uid)
         for(let j=0;j<20;j++)frame(previous+50)
       }
       for(let j=0;j<34;j++){trip.hour=h;frame(previous+1000/60)}
       vantage=()=>{
          ride.root.visible=false
          camera.position.set(shop.x-19,2.4,shop.z+12)
          camera.lookAt(shop.x,4.5,shop.z-4)
          if(districtView[2]==='Cafe'){
           camera.position.set(shop.x-6.1,1.6,shop.z+5.32)
           camera.lookAt(shop.x-.65,2.15,shop.z+.32)
          }
          if(districtView[2]==='Cross'){
           camera.position.set(shop.x-2.6,1.6,shop.z+3.41)
           camera.lookAt(shop.x-10,2.75,shop.z-17)
          }
          camera.fov=56
          avatar.root.visible=false
          if(viewName==='Host'){
            camera.position.set(shop.clerk.x-1.62,1.68,shop.z+.17)
            camera.lookAt(shop.clerk.x,1.65,shop.z)
            camera.fov=29
          }else if(viewName==='Serve'){
            camera.position.set(shop.counter.x-1.89,1.61,shop.z-.38)
            camera.lookAt(shop.clerk.x-.16,1.39,shop.z-.12)
            camera.fov=31
          }else if(viewName==='Counter'){
            camera.position.set(shop.counter.x-3.81,1.56,shop.z+.8)
            camera.lookAt(shop.counter.x+.71,1.52,shop.z)
          }else if(viewName==='Patio'){
            camera.position.set(shop.x-4.57,1.46,shop.z+1.48)
            camera.lookAt(shop.x-1.26,1.06,shop.z+3.48)
          }else if(viewName==='Walk'){
            camera.position.set(shop.x-3.74,1.56,shop.z+3.15)
            camera.lookAt(shop.x-4.74,1.39,shop.z-4.34)
          }
          if(viewName==='Table'){const spot=seat.table;avatar.root.visible=true;camera.position.set(spot.x+(name==='smTable'?2.4:-2.5),1.63,spot.z+1.41);camera.lookAt(spot.x,1.16,spot.z-.32);camera.fov=51}
          if(viewName==='Delivery'){avatar.root.visible=true;camera.position.set(p.x+3.35,1.55,p.z+1.69);camera.lookAt(p.x-1,1.16,p.z-.58);camera.fov=48}
          if(viewName==='Junction'){camera.position.set(21,3.1,139);camera.lookAt(-7,1.5,129)}
          if(viewName==='Inland'){camera.position.set(4.5,2.2,140);camera.lookAt(2,1.1,91)}
          if(viewName==='Return'){camera.position.set(-1,2.1,117);camera.lookAt(1,1.2,144)}
          if(viewName==="Mall"){const [x,z]=area.plan.mall.front;camera.position.set(x+9,1.73,z+8);camera.lookAt(x,2.47,z+2)}
          if(unit){camera.position.set(unit.x+.54,1.55,unit.z+.46);camera.lookAt(unit.x-5,1.61,unit.z-.46);camera.fov=69}
          camera.updateProjectionMatrix()
       }
       return
     }
     go('route',s)
     trip.weather=weather;trip.density=1;trip.graphics=mode
     trip.lean=v===4;trip.windowOpen=trip.lean
     if(name==='seatleft'||name==='seatright'){
       // The previous camera stores a world-space rotation on the cabin.
       // Reproduce switching to a body-relative view while facing south.
       go('route',s,true)
       view=3
       frame(previous+1000/60)
     }
     view=v;pitchView=down??(name==='helm'?-.39:name==='dash'?-.23:0)
     if(v===6){
        rig.reset()
        rig.rotate((.68-theta)/.005, (name==='driver'||name==='open'?-.058:-.113)/.004)
        if(name==='open'||name==='driver'||name==='seatleft'||name==='seatright'){
          rig.zoom(-250);rig.zoom(-250)
          trip.windowOpen=name==='open'||name==='seatleft'
        }
     }
     if(['sprint','leap','landing'].includes(name))keys.add("ShiftLeft")
     const q=along(s)
     const beach=s!==17698
     const ux=beach?q.x-dist*Math.cos(q.angle):-16281.63+.483*dist
     const uz=beach?q.z+dist*Math.sin(q.angle):-2922.66+.875*dist
     if(!beach && dist && !foot){exit();finishTransfer();p.x=ux;p.z=uz;p.angle=facing=Math.PI+.504+theta}
     if(foot){exit();finishTransfer();p.x=ux;p.z=uz;p.angle=facing=q.angle+theta;pitch=-.27}
     if(moving)keys.add("KeyW")
     vantage=dist&&!foot?()=>{
        ride.root.visible=false;avatar.root.visible=false
        camera.position.set(ux,height??(beach?(dist===50?-.37:.74):2.92),uz)
        camera.rotation.set(tilt??(beach?-.20:-.37),beach?q.angle+theta:Math.PI+.504+theta,0,'YXZ')
        camera.fov=62;camera.updateProjectionMatrix()
        light(camera.position,time,trip.hour,{...p,trip,time,walking:true,coastline:q})
     }:null
     if(name==='dolphin')vantage=()=>{
       avatar.root.visible=false
       const a=pierPoint(-16.24,214)
       camera.position.set(a.x,1.61,a.z)
       camera.rotation.set(-.071,a.angle-1.56,0,'YXZ')
       camera.fov=17;camera.updateProjectionMatrix()
     }
     const frames=v===6?80:moving?123:weather===1?28:187
     if(stamp)time=stamp-frames/60
     for(let i=0;i<frames;i++){
       trip.hour=h
       if(v<3)intro=theta;else orbit=theta
       frame(previous+1000/60)
     }
     if(name==='dreamStart'){startDream();for(let i=0;i<28;i++)frame(previous+1000/60)}
     if(name==='barista'){
        Object.assign(p,pierPoint(-2.8,196))
        store.counter('coffee','Daybreak')
        for(let i=0;i<94;i++)frame(previous+1000/60)
        vantage=()=>{
          avatar.root.visible=false
          const a=pierPoint(-1.82,196)
          camera.position.set(a.x,1.59,a.z)
          camera.rotation.set(-.077,a.angle-Math.PI/2,0,'YXZ')
          camera.fov=54;camera.updateProjectionMatrix()
        }
     }
     if(name==='sunsetSeat'){
       exit();finishTransfer()
       Object.assign(p,pierPoint(-13.72,214))
       interact()
       for(let j=0;j<54;j++)frame(previous+1000/60)
       pitch=-.07
     }
     if(name==='reverse'){
       keys.add('KeyS');keys.add('KeyD')
       for(let i=0;i<19;i++)frame(previous+1000/60)
       keys.clear()
     }
     if(name==='leap'||name==='landing'){
       spring.press()
       for(let i=0;i<(name==='leap'?23:49);i++)frame(previous+1000/60)
     }
     if(['counter','cooler','tables','lobby','boutique','waterfront','brew','waterwalk','smokefoot'].includes(name)){
       const city={lobby:-40,boutique:-24,waterfront:-8}[name]
       if(city) go('sm')
       exit();finishTransfer()
       const station=city?{x:0,z:city,angle:0}:along(15444)
       function local(u,y,v){
         const {x,z,angle}=station
         return new T.Vector3(x+u*Math.cos(angle)+v*Math.sin(angle),y,z+v*Math.cos(angle)-u*Math.sin(angle))
       }
       const point=local(city?16:name==='cooler'?18.81:16.7,0,name==='cooler'?4.11:.1)
       Object.assign(p,{x:point.x,z:point.z,angle:station.angle-Math.PI/2})
       facing=p.angle
       const pose={
        tables:[[17.46,1.52,-.04],[15.73,1.29,4.06]],
        counter:[[15.19,1.6,-.92],[19.96,1.52,.28]],
        cooler:[[17.42,1.67,1.32],[19.94,1.36,4.51]],
        lobby:[[15.06,1.66,-1.1],[21.38,1.4,1.84]],
        boutique:[[15.16,1.55,.41],[20.12,1.36,2.54]],
        waterfront:[[15.66,1.52,.1],[21.03,1.43,-1.98]],
       }[name]
       for(let i=0;i<60;i++)frame(previous+1000/60)
       if(name==='brew'){pack.coffee=1;pack.sips=3;store.use('coffee')}
       if(name==='waterwalk')store.use('water')
       if(name==='smokefoot')cabinControl(4)
       const steps=name==='brew'?84:name==='waterwalk'?48:name==='smokefoot'?62:1
       for(let j=0;j<steps;j++)frame(previous+1000/60)
       vantage=()=>{
         if(pose) avatar.root.visible=false
         const [eye,aim]=pose||[[17.85,1.59,1.04],[16.89,1.329,.12]]
         camera.position.copy(local(...eye));camera.lookAt(local(...aim));camera.fov=pose?64:34;camera.updateProjectionMatrix()
       }
     }
     if(name==='bottle'||name==='lighter'){
       if(name==='bottle')store.use('water');else cabinControl(4)
       pitchView=-.19
       for(let j=0;j<(name==='bottle'?48:62);j++)frame(previous+1000/60)
     }
     if(name==='coldBrew'){
       exit();finishTransfer()
       const a=Math.atan2(107.41,194.59)
       pack.coffee=1;pack.sips=3
       Object.assign(p,{x:-16281.63+3.85*Math.cos(a)+26*Math.sin(a),z:-2922.66-3.85*Math.sin(a)+26*Math.cos(a),angle:Math.PI+a})
       interact()
       for(let j=0;j<58;j++)frame(previous+1000/60)
       p.angle=a+3.21;pitch=-.13
       store.use('coffee')
       for(let j=0;j<72;j++)frame(previous+1000/60)
     }
     if(name==='raggedLook'){const a=along(406148);vantage=()=>{ride.root.visible=false;const eye=worldAt(a,-5,8),at=worldAt(a,-15,-1);camera.position.set(eye.x,2.7,eye.z);camera.lookAt(at.x,1.47,at.z);camera.fov=61;camera.updateProjectionMatrix()}}
     if(name==='bluff'){const a=along(406148);vantage=()=>{ride.root.visible=false;const eye=worldAt(a,-87.75,30.2),at=worldAt(a,-95,24);camera.position.set(eye.x,2.35,eye.z);camera.lookAt(at.x,1.74,at.z);camera.fov=64;camera.updateProjectionMatrix()}}
     if(name==='grip')vantage=()=>camera.setViewOffset(1152,648,262,110,304,171)
     const stage={unlatched:46,stepping:76,outside:106,passenger:89}[name]
     if(stage){exit();for(let j=0;j<stage;j++)frame(previous+1000/60)}
   }
   window.shoot=()=>{
     frame(previous+1000/60)
     if(vantage)vantage()
     keys.delete('ShiftLeft')
     keys.delete("KeyW")
     renderer.info.autoReset=false;renderer.info.reset()
     draw(scene,camera,trip.graphics)
     const gl=renderer.getContext()
     const pixels=new Uint8Array(16)
     gl.readPixels(12,12,2,2,gl.RGBA,gl.UNSIGNED_BYTE,pixels)
     return {calls:renderer.info.render.calls,triangles:renderer.info.render.triangles,err:gl.getError(),data:renderer.domElement.toDataURL()}
   }
   `,
      ),
    })
  })
  if (process.env.CUSTOM_DRIVER) {
    await page.addInitScript(() =>
      localStorage.setItem(
        'coastline.style.v1',
        JSON.stringify({
          face: 1,
          hair: 3,
          shades: true,
          plate: 'PCH 101',
          dark: true,
          jacket: '#b2402c',
          denim: '#282936',
          paint: [null, null, null, '#25527c'],
        }),
      ),
    )
  }
  // Software WebGL can spend more than 30s compiling shaders on a cold load.
  page.setDefaultNavigationTimeout(120000)
  await page.goto(server.resolvedUrls.local[0] + '?malibu')
  await page.waitForFunction(() => !!window.shoot)
  await page.evaluate(() => document.fonts.ready)
  await page.waitForTimeout(1100)
  const selected = process.argv.slice(3)
  for (const name of selected.length
    ? selected
    : profile
      ? Object.keys(profile.shots)
      : ['sunset', 'day', 'rain']) {
    await page.evaluate((args) => window.prepareView(args), [cases[name], name])
    await page.waitForTimeout(450)
    if (process.env.CHECK_SEQUENCE && name === 'sunset') {
      for (let n = 0; n < 2; n++) {
        const { err } = await page.evaluate(() => window.shoot())
        assert.equal(err, 0)
      }
    }
    const { data, ...stats } = await page.evaluate(() => window.shoot())
    writeFileSync(
      out + '/' + name + '.json',
      JSON.stringify({ camera: cases[name], ...stats }),
    )
    console.log(name, stats)
    assert.equal(stats.err, 0)
    assert.deepEqual(errors, [])
    writeFileSync(
      out + '/' + name + '.png',
      Buffer.from(data.split(',')[1], 'base64'),
    )
  }
} finally {
  await browser.close()
  await server.close()
}
