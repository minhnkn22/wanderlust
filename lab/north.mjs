import { bushFixture } from './bushFixture.mjs'
import { driveFixture } from './driveFixture.mjs'
import { chromium } from 'playwright'
import assert from 'node:assert/strict'
import { existsSync } from 'node:fs'
import { createServer } from 'vite'
const server = await createServer({
  server: { hmr: false, host: '127.0.0.1', port: 5363 },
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
    viewport: { width: +(process.env.FRAME_W || 1200), height: +(process.env.FRAME_H || 760) },
  })
  page.setDefaultTimeout(145000)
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
        ${bushFixture}

 const draw=present
 present=()=>{}
 const step=(n=1)=>{for(let i=0;i<n;i++)frame(previous+100)}
 window.statusTrip=()=>({action:store.action?.kind,energy:trip.energy,assist:trip.footAssist,spot:area.plan?.locate(p.x,p.z)?.venue?.name,counter:area.plan?.locate(p.x,p.z)?.counter,id:area.id,x:p.x,z:p.z,s:p.s,angle:p.angle,speed:p.speed,auto:trip.auto,car:parked,goal:trip.destination?.name,end:pack.tripEnd,blocked:!valid(p.x,p.z,.27),town:town?.status,stuck:town?.reroutes,d:town?.d,transfer:!!transfer})
 window.simulate=(n,mode)=>{
   if(mode==='hotel'){const d=places.find(v=>v.venue==='sf/golden-gate');jump('sf',length);trip.energy=14;choose(d,true)}
   if(mode==='exterior'){jump('sf',length,false,false,'sf/golden-gate');p.x-=10;trip.hour=15.25;trip.weather=1;pitch=.18}
   if(mode==='avenue'){jump('route',45);trip.hour=8.9}
   if(mode==='merge'){jump('route',180);trip.hour=8.9}
   if(mode==='end'){const d=places.find(q=>q.finish);jump('route',length-520);trip.density=1;trip.tanks[3]=85;choose(d,true)}
   if(mode==='back'){choose(places[0],true)}
   if(mode==='origin'){jump('route',420,true);choose(places[0],true)}
   if(mode==='gate'){const d=places.find(q=>q.finish);jump(d.id);Object.assign(p,{x:-854,z:4811,angle:2.86});choose(d,true)}
   if(mode==='finish'){jump('sf',length,false,false,undefined,places.find(v=>v.finish));trip.hour=17.16;trip.weather=1}
   if(mode?.startsWith('ridge')){jump('route',Number(mode.slice(5)));trip.hour=16.65;trip.weather=1}
   if(mode==='night'){jump('route',428000);trip.hour=21.45}
   const positions=[]
   for(let i=0;i<n;i++){
    step()
    if(i%500===499)positions.push([i,area.id,Math.round(p.x),Math.round(p.z),Math.round(p.s),town?.reroutes])
    if(mode==='out'&&area.id==='route'&&p.s>125)break
    if(mode==='back'&&area.id==='route'&&p.s<length-110)break
    if(mode==='hotel'&&!trip.auto&&!transfer&&!footPilot)break; if(mode!=='hotel'&&mode&&!trip.auto)break
   }
   return {positions,...window.statusTrip()}
 }
 // Exercise the actual start and local traffic. Then isolate the cruise
 // controller for the full road without paying for every streamed mesh.
 window.passUnder=(spec)=>{
    const {start,end,side}=spec
    pacificDrive({title:'Clearance',start:start-125,marker:'San Luis Obispo',hour:14})
    trip.weather=3
    trip.density=0
    let frames=0,inside=0,clear=100,car=100,rendered=false
    while(p.s<end+46 && frames++<600){
      step()
      const eye=project(camera.position.x,camera.position.z,p.s)
      const q=project(p.x,p.z,p.s)
      if(q.s>=start&&q.s<end){
        car=Math.min(car,q.side*side*q.d,spec.width-q.side*side*q.d)
        if(!rendered&&p.s>start+55){
          if(trip.rain<.5 || scene.userData.rain!==0) throw Error('Bad tunnel rain transition')
          draw(scene,camera,1)
          if(renderer.getContext().getError())throw Error('Tunnel draw failed')
          rendered=true
        }
      }
      if(eye.s<start||eye.s>=end)continue
      inside++
      const u=eye.d*side*eye.side
      const clearance=headroom(spec,u)-camera.position.y+ridge.height(eye.s)+area.group.position.y
      clear=Math.min(clear,u,spec.width-u,clearance)
    }
    return {frames,inside,clear,car,rendered,rain:scene.userData.rain,at:p.s,auto:trip.auto}
 }
 window.coastRun=()=>{
  const start=p.s, target=trip.destination?.s, dir=trip.dir
  if(!trip.auto||dir!==Math.sign(target-start)||normalStart)throw Error('Travel preset failed')
  step(72)
  const opening=(p.s-start)*dir
  let peak=0,steps=0,peakStation,retreat=0,event,servicePad=null
  const visits=[]
  while(trip.auto && steps++<145000){
   const old=p.s
   event=cruise(trip,p,.04,3)
   tick(trip,.04,p.speed,3,false,routeClock(p.speed))
   if((p.s-old)*dir<-.05)retreat++
   const off=project(p.x,p.z,p.s).d
   if(event==='service'){
     visits.push(p.s)
     servicePad=p.s
     simulateBreak(trip,p)
     continue
   }
   if(off>peak&&Math.abs((trip.breakAt??target)-p.s)>38&&(servicePad===null||Math.abs(servicePad-p.s)>38)){peak=off;peakStation=p.s}
   if(event)break
  }
  return {start,target,dir,opening,visits,peak,peakStation,steps,retreat,event,end:p.s,tank:trip.tanks[3]}
 }
 window.driveSpine=()=>{
  let breaks=0,steps=0,minimum=100
  const dt=.04
  while(p.s<length-520&&++steps<1100000){
   const event=cruise(trip,p,dt,3)
   if(event==='service'){simulateBreak(trip,p);breaks++}
   tick(trip,dt,p.speed,3,false)
   minimum=Math.min(minimum,trip.tanks[3])
   if(!trip.auto||minimum<=0)break
  }
  return {s:p.s,minimum,breaks,steps,left:length-p.s}
 }
 window.driving={maxTown:0,restored:0,waits:{},recoveries:[],parking:false,reverse:false,guest:false}
 window.tripGear=(n)=>{
   step(n);updateHUD();return {boardMeters:pack.boardMeters,swim:shoreFoot?.swim,offset:shoreFoot?.offset,ride:outing.ride,cast:outing.cast,catch:pack.releases,name:customize.snapshot().characterName,time,modal}
 }
 window.readStamps=()=>JSON.parse(localStorage.getItem(progressKey)).stamps
 window.resumeBreakfast=()=>{
   checkpoints()
   const index=milestones.findIndex(m=>m.rule==='order')
   const b=document.querySelectorAll('#stamps li button')[index]
   if(b.textContent!=='Start here')throw Error('Breakfast not unlocked')
   const cash=pack.cash
   b.click()
   const v=area.plan.venues.find(v=>v.uid===itinerary.firstStop.venue)
   if(!parked||!parkedIn(v,parked)||cash!==pack.cash)throw Error('Bad breakfast return')
   const bay=placed(v,-v.court.depth-2.83,v.court.bays.at(-1))
   const q=placed(v,-v.court.depth-2.83-3.6,v.court.bays.at(-1))
   const pushed=area.pushCar({...q,angle:v.yaw-Math.PI/2,speed:3})
   return {pushed,inside:area.blocked(bay.x,bay.z,.12)}
 }
 window.trialContact=()=>{
   jump('route',15480)
   const car=traffic[1]
   Object.assign(car,{enabled:true,sign:1,local:null})
   resetFlow(car,p.s+5.02,0)
   moveTraffic(0)
   const pose={...p}
   Object.assign(p,worldAt(p,0,-.42),{speed:5})
   moveTraffic(.025,pose)
   if(!car.pushed||p.speed<3||clearanceHit(p,bumper(car))>0)throw Error('Driver did not push the car clear')
   const stopped={...p,speed:0};Object.assign(p,stopped)
   for(let i=0;i<30;i++)moveTraffic(.025,stopped)
   if(p.x!==stopped.x||p.z!==stopped.z)throw Error('Dragged by traffic')
 }

 window.morning=(n)=>{
 for(let k=0;k<n;k++){
 step()
 window.driving.needs=[trip.food,trip.water,trip.comfort,trip.energy]
 if(store.action?.kind==='rest' && area.plan?.locate(p.x,p.z)?.counter)
   window.driving.restroom=area.plan.locate(p.x,p.z).venue.uid
 if(town?.slot)window.driving[town.reverse?'reverse':'parking']=true
 if(parked&&footPilot?.meal&&parkedIn(footPilot.meal,parked))window.driving.guest=true
 if(town)window.driving.maxTown=Math.max(window.driving.maxTown,p.speed/.44704)
 if(town?.status==='restored')window.driving.restored++
 if(town?.stop&&p.speed<.18){
   const key=town.stop.street
   window.driving.waits[key]=(window.driving.waits[key]||0)+1
 }
 if(town?.rescue&&!window.rescuing){
  window.driving.recoveries.push([Math.round(p.x),Math.round(p.z),town.status,area.avenues?.fleet.filter(v=>v&&Math.hypot(v.x-p.x,v.z-p.z)<11).map(v=>[Math.round(v.x),Math.round(v.z),Math.round(v.speed),Math.round(v.path.at(-1).d-v.d)])])
 }
 window.rescuing=town?.rescue
 if(area.id==='route'||(seat&&seated>.99&&store.action?.delivery&&!window.sitting)){if(area.id!=='route'&&!seat?.patio)throw Error('Breakfast should be outdoors');window.sitting=true;break}
 }
 return [area.id,Math.round(p.x*10)/10,Math.round(p.z*10)/10,trip.destination?.name,trip.footAssist,!!parked,trip.auto,!!seat,store.action?.kind,pack.cash,town?.status,town?.reroutes,!!transfer,pack.receipt,footPilot?.retries]
 }
 // A separate, bounded replay of the last shop and the full-speed town clock.
 window.townNeeds=()=>{
   jump('route',length-3500)
   Object.assign(trip,{food:41,water:28,comfort:47,energy:33})
   Object.assign(pack,{food:0,water:0,ml:0,meal:0,bites:0,coffee:0,sips:0,cash:1500})
   const credit=pack.roadPay||0, seen=new Set()
   choose(journeyEnd,true)
   const needs=()=>[trip.food,trip.water,trip.comfort,trip.energy]
   let min=100
   for(let i=0;i<10000&&!pack.tripEnd;i++){
     step()
     min=Math.min(min,...needs())
     if(store.action)seen.add(store.action.kind)
     if(!pack.tripEnd&&trip.destination!==journeyEnd)throw Error('Lost the onward pin')
   }
   return {arrived:!!pack.tripEnd,needs:needs(),min,seen:[...seen],paid:1500+(pack.roadPay||0)-credit-pack.cash}
 }
 window.previewLot=()=>{jump('sm',0,false,false,itinerary.firstStop.venue);p.x+=2.9;pitch=.08;step(20)}
 window.returnVisit=()=>{
   step(36)
   if(!seat?.table)throw Error('No seat at café')
   const id=seat.table.uid
   tableMenu()
   document.querySelector('[data-menu="flat-white"]').click()
   el('payCafe').click()
   step(350)
   if(pack.cafes?.[id]?.orders!==1)throw Error('Missing completed purchase')
   saveTrip()
   pack.cafes={}
   loadTrip()
   tableMenu()
   el('usual').click()
   const label=el('lines').textContent
   close()
   const target=area.plan.venues.find(v=>v.uid===id).seats[3]
   seat=null
   seated=0
   Object.assign(p,placed({...target,yaw:Math.PI},-.98,0))
   step(9)
   updateHUD()
   if(!pedestrian?.local||chair())throw Error('Missing local at reserved seat')
   return {name:pedestrian.name,label}
 }
 window.backgroundCheck=async()=>{
   // Supply a visibility signal in the fixed-step test harness. Real browser
   // throttling and media policies remain outside of simulation control.
   previous=performance.now()
   const hidden=async()=>{
      const before=trip.hour
      Object.defineProperty(document,'hidden',{configurable:true,value:true})
      document.dispatchEvent(new Event('visibilitychange'))
      await new Promise(resolve=>setTimeout(resolve,650))
      delete document.hidden
      document.dispatchEvent(new Event('visibilitychange'))
      return {elapsed:trip.hour-before,auto:trip.auto,modal}
   }
   const playing=await hidden()
   pause()
   const paused=await hidden()
   close()
   return {playing,paused}
 }
 window.patioMenu=()=>{
  step(30)
  if(!seat?.patio)throw Error('No seat on terrace')
  trip.destination={...places.find(q=>q.venue===itinerary.firstStop.venue),onward:true}
  tableMenu()
  const click=q=>document.querySelector(q).click()
  click('[data-menu="brekkie"]')
  click('[data-course="5"]')
  click('[data-menu="chagaccino"]')
  click('[data-tip="15"]')
  return {total:el('payCafe').textContent,count:document.querySelectorAll('[data-menu]').length}
 }
 window.tasting=()=>{
   el('payCafe').click()
   step(340)
   if (!seat?.order)throw Error('Missing order')
   cameraMode()
   step(3)
   return seat.order.map(v=>[v.item,v.presentation])
 }
 window.tasteCoffee=()=>{cameraMode();store.use('coffee');step(16);return store.action?.pct}
 window.patioCheck=()=>{
  const cash=pack.cash
  el('payCafe').click()
  step(12)
  if(pack.cash!==cash||!trip.destination?.onward)throw Error('Early credit')
  let count=0,min=Infinity,waiter,previous,forward=0, travel=0
  for(let i=0;i<335;i++){
    step()
    if(!waiter)waiter=scene.getObjectByName('Table server')
    if(waiter?.visible&&seat?.order?.length&&waiter.parent){
      const hip=waiter.getObjectByProperty('isSkinnedMesh',true)?.skeleton.bones[0]
      if(!hip)throw Error('Server skeleton missing')
      count++
      const q=waiter.position
      if(previous){
        const dx=q.x-previous.x,dz=q.z-previous.z
        travel+=Math.hypot(dx,dz)
        forward+=dx*Math.sin(waiter.rotation.y)+dz*Math.cos(waiter.rotation.y)
      }
      previous=q.clone()
      min=Math.min(min,hip.getWorldPosition(new T.Vector3()).y)
    }
  }
  if(travel<3||forward<travel*.93)throw Error("Return direction "+forward+" / "+travel)
  if(count<5||!(min>.72))throw Error('Invalid return walk '+count+' samples at '+min)
  if(!seat||!trip.destination?.finish||cash-pack.cash!==2013)throw Error('Manual breakfast not credited')
  store.use('coffee')
  step(55)
  saveTrip()
  loadTrip()
  if(!seat||pack.sips!==2||!trip.destination?.finish)throw Error('Lost terrace save')
  pilot();step(400)
  return {min,count,forward,travel,goal:trip.destination?.name,riding:!parked,sips:pack.sips,charged:cash-pack.cash,orders:pack.cafes[itinerary.firstStop.venue].orders}
 }
 window.framing=([venue,eye,target,hour])=>{
   const v=area.plan.venues.find(v=>v.id===venue)
   arriveAtShop(area.plan,v)
   trip.hour=hour;trip.weather=1;trip.density=0
   const at=([u,y,z])=>{const q=placed(v,u,z);return new T.Vector3(q.x,y,q.z)}
   step(32)
   window.composition=()=>{camera.position.copy(at(eye));camera.lookAt(at(target));camera.updateMatrixWorld()}
 }
 window.walkDeck=n=>{
   for(let i=0;i<n&&footPilot;i++)step()
   return {...window.statusTrip(),stops:footPilot?.stops?.length,table:seat?.table?.uid,hour:trip.hour}
 }
 window.gold=(id,mode)=>{
 const stop=chapterStops.find(q=>q.id===id)
 const r=trailAt(stop.station)
 if(mode==='start'||mode==='view'){
 disengage();trip.destination=trip.nav=null;trailPreview(stop,mode==='view')
 step(6)
 }
 if(mode==='approach'){jump('route',r.station-285);choose(stop.target,true);step(3)}
 if(mode==='exit'){exit();step(30)}
 if(mode==='go')pilot()
 if(mode==='rest'){trip.energy=12;interact();step(55)}
 if(mode==='more'||mode==='go'){
 for(let i=0;i<350&&footPilot;i++)step()
 }
 return {x:p.x,z:p.z,s:p.s,walk:footPilot?.stops?.length,goal:footPilot?.stops?.[0],height:area.height(p.x,p.z),end:trailDistance(p,r.points.at(-1)),back:parked&&trailDistance(p,parked),riding:outing.ride,assist:trip.footAssist,energy:trip.energy,hour:trip.hour,hint:el('prompt').innerText}
 }
 window.mile=([s,eye,aim,h,fov,azimuth])=>{
   jump('route',s);disengage();trip.hour=h;trip.weather=1;trip.density=0;view=0
   step(8)
   const at=([u,y,v])=>{const q=worldAt(along(s),u,v);return new T.Vector3(q.x,y,q.z)}
   window.composition=()=>{camera.position.copy(at(eye));camera.lookAt(azimuth==null?at(aim):camera.position.clone().add(new T.Vector3(Math.sin(azimuth),.12,Math.cos(azimuth))));camera.fov=fov;camera.updateProjectionMatrix();camera.updateMatrixWorld()}
   return [p.s,p.x,p.z,along(s).coast]
 }
 window.rideCamera=(mode)=>{view=mode;orbit=pitchView=0;intro=0}
 window.approachCourt=()=>{
   const goal=places.find(q=>q.excursion)
   trip.density=0
   jump('route',goal.s-190)
   step(3)
 }
 window.courtStep=(n)=>{
   step(n)
   return {id:area.id,s:p.s,auto:trip.auto,walk:!!parked,action:store.action?.kind,bay:courtBay()?.id,tank:trip.tanks[3],plug:ride.root.userData.port?.coupled,charging:trip.charging?.left}
 }
 window.testSmooth=(start,hz)=>{
    disengage();trip.destination=null;trip.density=0;trip.weather=1;trip.rain=0
    go('route',start);trip.limit=85;p.speed=38;engage(trip,p)
    const peak={}
    let last=0
    for(let i=0;i<12*hz;i++){
      frame(previous+1000/hz)
      const bank=ride.body.rotation.z
      if(i>hz){
        const row={bank,change:bank-last,pitch:ride.body.rotation.x,heave:ride.body.position.y,root:ride.root.rotation.z,bump,steer}
        for(const [k,n] of Object.entries(row)) peak[k]=Math.max(peak[k]||0,Math.abs(n))
      }
      last=bank
    }
    return {start,hz,s:p.s,v:p.speed,auto:trip.auto,rig:chassis.active,...peak}
 }
 window.testCrest=()=>{
   disengage();trip.destination=null;trip.density=0;trip.weather=1;trip.rain=0
   go('route',39300);p.speed=56
   let peak=0,landing=0,frames=0,drift=0
   for(let i=0;i<159;i++){
     const free=air.airborne
     const old=heading
     if(free){keys.add('KeyA');keys.add('KeyS');frames++}else keys.clear()
     frame(previous+1000/60)
     if(free && air.airborne)drift=Math.max(drift,Math.abs(old-heading))
     peak=Math.max(peak,air.lift)
     landing=Math.min(landing,air.compression)
   }
   keys.clear()
   return {peak,landing,frames,drift,s:p.s,v:p.speed}
 }
 window.reliefStudy=(viewpoint)=>{
   disengage();trip.destination=null;trip.density=0;trip.weather=1;trip.hour=17.1
   if(typeof viewpoint==='number') {
     go('route',viewpoint)
     window.composition=null
   } else {
     const [x,z,y,u,v,h]=viewpoint
     if(area.id!=='sf') go('sf',length)
     Object.assign(p,{x,z});orient()
     const base=area.height(x,z)
     window.composition=()=>{
       camera.position.set(x,base+y,z)
       camera.lookAt(u,area.height(u,v)+h,v)
       camera.updateMatrixWorld()
     }
   }
   area.update(p,false);step(6)
   const offset=worldAt(along(p.s),16,0)
   return {x:p.x,z:p.z,y:area.height(p.x,p.z),s:p.s,shoulder:area.id==='route'?area.height(offset.x,offset.z):null}
 }
 window.checkHandling=(n)=>{
   for(let i=0;i<n;i++)frame(previous+1000/60)
   return {...window.statusTrip(),handling:trip.handling,steer,heading,rig:chassis.active,roll:ride.body.rotation.z,pitch:ride.body.rotation.x,scrub,slipping}
 }
 window.driveReview=(n)=>{
   for(let i=0;i<n && trip.auto;i++)step()
   return {...window.statusTrip(),hour:trip.hour,off:project(p.x,p.z,p.s).d,good:valid(p.x,p.z,1.09),view}
 }
 window.pierReview=mode=>{
    if(mode==='shop'){
      Object.assign(p,pierPoint(2.8,196))
      facing=p.angle=pierPoint(0,0).angle+Math.PI/2
      step(8);interact()
    }
    if(mode==='reload'){
      loadTrip(structuredClone(snapshotTrip()));step(4)
    }
    if(mode==='cast'){
      Object.assign(p,pierPoint(3,130));step(3);activity('KeyJ')
    }
    if(mode==='chapter')explore()
    return {cash:pack.cash,kit:pack.gear,cast:outing.cast,at:seat?.table?.uid,ok:valid(p.x,p.z,.26)}
 }
 window.supper=(mode)=>{
    if(mode==='sit'){
      window.composition=null
      Object.assign(p,pierPoint(6.55,210.12))
      facing=p.angle
      step(5);interact();step(28);tableMenu()
    }else if(mode==='view'){step(480);cameraMode();step(4)}
    else step(mode)
    return {at:seat?.table?.uid,meal:pack.meal,cash:pack.cash,order:seat?.order?.map(q=>q.id),active:store.action?.kind,view:tableView}
 }
 window.deckView=([u,y,v,a,b,c,h])=>{
    trip.hour=h;trip.weather=1;step(12)
    const at=(u,y,v)=>{const q=pierPoint(u,v);return new T.Vector3(q.x,y,q.z)}
    window.composition=()=>{camera.position.copy(at(u,y,v));camera.lookAt(at(a,b,c));camera.updateMatrixWorld()}
 }
 window.capture=()=>{
   step()
   renderer.info.autoReset=false;renderer.info.reset();quality=1;resize();window.composition?.();draw(scene,camera,1)
   return [renderer.info.render.calls,renderer.info.render.triangles,renderer.getContext().getError()]
 }
 window.streetStudy=([x,z,angle,hour,n])=>{
   disengage();go('sm')
   trip.destination=null;trip.density=2;trip.hour=hour;trip.weather=1
   Object.assign(p,{x,z,angle});orient();step(n)
   return {x:p.x,z:p.z,cars:traffic.filter(v=>v.enabled&&v.root.visible).length,clock:area.avenues?.clock}
 }
 window.chooseTest=()=>{choose(places.find(d=>d.finish),true);step(7);updateHUD()}
 window.testFrame=(n)=>{step(n);updateHUD();return {id:area.id,x:p.x,z:p.z,s:p.s,speed:p.speed,hour:trip.hour,modal,auto:trip.auto,turn:trip.nav?.next?.label}}
 window.walkToCar=()=>{keys.add('KeyW');step(51);keys.clear();step(10);return window.statusTrip()}
 step(3)
 `,
      ),
    })
  })
  if (process.env.GUIDE)
    await page.addInitScript(() => {
      window.readings = []
      Object.defineProperty(window, 'speechSynthesis', {
        value: {
          getVoices: () => [],
          speak: (u) => window.readings.push(u.text),
          pause: () => window.readings.push('paused'),
          resume: () => window.readings.push('resumed'),
          cancel: () => window.readings.push('cancelled'),
        },
      })
    })
  await page.goto(
    server.resolvedUrls.local[0] +
      (process.env.BUSH ? "?district=sf&stop=golden-gate" : (process.env.HANDLING || process.env.SMOOTH) ? '?mile=116.34' : process.env.COASTRUN
        ? '?coast='+process.env.COASTRUN
        : process.env.MILETRIP
        ? '?coast=bixby'
        : process.env.GOLD
          ? '?california'
          : process.env.PACIFIC
            ? '?pacific'
            : process.env.DREAM || process.env.SUPPER || process.env.RENDER
              ? '?dream'
              : process.env.SCENIC
                ? '?incline'
                : process.env.PATIO
                  ? '?district=sm&stop=bubueys&light=morning&table=outside'
                  : process.env.APPROACH
                    ? '?avenue=pier'
                    : process.env.REGULARS
                      ? '?district=sm&stop=bubueys&light=morning&table=inside'
                      : process.env.VIEWS
                        ? '?gate'
                        : process.env.MORNING
                          ? ''
                          : '?hotel'),
    { timeout: 120000 },
  )
  await page.waitForFunction(() => window.statusTrip, null, {
    timeout: 120000,
  })
  if (await page.locator('#styleStudio.setup[open]').count()) {
    await page.fill('#characterName', 'Alex')
    await page.click('#saveStyle')
  }
  const run = async (n, mode) => {
    const result = await page.evaluate(
      ([n, mode]) => window.simulate(n, mode),
      [n, mode],
    )
    console.log(mode || 'step', result)
    return result
  }
  const shot = async (name) => {
    if (!process.env.REVIEW) return
    console.log(name, await page.evaluate(() => window.capture()))
    await page.screenshot({
      path: process.env.REVIEW + '/' + name + '.png',
      timeout: 90000,
    })
  }
  if(process.env.BUSH){
    await page.addStyleTag({content:'#hud,#deck,#guide,#toast {display:none!important}'})
    for(const mode of process.env.BUSH.split(',')){
      if(mode==='auto'){
        const hotel=await run(7200,'hotel')
        const rested=await run(45)
        assert.ok(hotel.counter && rested.energy>92 && rested.car)
        assert.ok(await page.evaluate(()=>{
          const v=window.streetContact('bay')
          return v.inBay
        }))
        await page.keyboard.press('g')
        const back=await run(300)
        assert.ok(!back.car && back.auto && !back.blocked && Math.hypot(back.x-rested.car.x,back.z-rested.car.z)>10)
        continue
      }
      const sample=await page.evaluate(key=>window.streetContact(key),mode)
      console.log(JSON.stringify(sample))
      if (mode==='walk') assert.ok(sample.counter && !sample.blocked)
      else {
        assert.ok(sample.feet.every(d=>Number.isFinite(d)&&Math.abs(d)<.009))
        assert.ok(sample.wheels.length===4 && sample.wheels.every(d=>Number.isFinite(d)&&Math.abs(d)<.006))
        if(mode!=='lobby')assert.ok(Math.abs(sample.deck-sample.ground)<.001)
      }
      if(['frontage','portrait','climb'].includes(mode))await shot(mode)
    }
    assert.deepEqual(errors,[])
  } else if(process.env.HILLS){
    await page.addStyleTag({content:'#hud,#deck,#guide,#toast {display:none!important}'})
    for(const [key,fixture] of Object.entries(JSON.parse(process.env.HILLS))){
      console.log(key,await page.evaluate(v=>window.reliefStudy(v),fixture))
      await shot(key)
    }
    assert.deepEqual(errors,[])
  } else if(process.env.COURT){
    await page.evaluate(()=>window.approachCourt())
    await page.keyboard.press('t')
    await page.locator('#search').fill('King City')
    await page.locator('#autogo').click()
    const test=await page.evaluate(()=>{
      for(let i=0;i<400 && window.statusTrip().id!=='king';i++)window.courtStep(1)
      return window.courtStep(6)
    })
    console.log('Transfer from approach',test)
    assert(test.id==='king' && !test.auto && !test.walk)
    await page.keyboard.press('f')
    await page.evaluate(()=>window.courtStep(38))
    await page.keyboard.press('e')
    const plug=await page.evaluate(()=>window.courtStep(35))
    assert(plug.charging>0 && plug.plug)
    assert.equal(await page.locator('[data-story]').first().getAttribute('data-story'),'king')
    await shot('station')
    await page.keyboard.press('e')
    const unplug=await page.evaluate(()=>window.courtStep(23))
    console.log('Early disconnect',unplug)
    assert(!unplug.charging && !unplug.plug)
    await page.keyboard.press('t')
    await page.locator('#search').fill('Golden Gate')
    await page.locator('#fitTravel').click()
    assert.deepEqual(errors,[])
  } else if(process.env.SMOOTH){
    await page.waitForFunction(() => window.checkHandling(1).rig === 3)
    for(const start of [545000,555000,574000,550000,579000]){
      const result=await page.evaluate(s=>window.testSmooth(s,s===550000?60:30),start)
      console.log(result)
      assert(result.auto && result.rig===3 && result.v>20 && result.bank<.035 && result.heave<.008 && result.change<.005 && result.root<.005)
    }
    assert.deepEqual(errors,[])
  } else if(process.env.STUDY) {
    const scenes=JSON.parse(process.env.STUDY)
    const result=await page.evaluate(()=>window.testCrest())
    console.log('Crest',result)
    assert(result.peak>.2 && result.landing<-.01 && result.drift<.001 && result.frames>12)
    await page.keyboard.press('t')
    await page.locator('#search').fill('King City')
    await page.locator('#fast').click()
    const sample=n=>page.evaluate(n=>window.courtStep(n),n)
    const parkedAt=await sample(5)
    console.log('Arrival',parkedAt)
    assert.equal(parkedAt.id,'king')
    await page.keyboard.press('f')
    const foot=await sample(38)
    console.log('Pedestal',foot)
    assert(foot.walk && foot.bay)
    await page.keyboard.press('e')
    const plug=await sample(35)
    console.log('Plug',plug)
    assert(plug.charging>0 && plug.tank>foot.tank)
    await shot('charging')
    await sample(150)
    await page.keyboard.press('f')
    const charged=await sample(38)
    assert(!charged.walk && charged.tank===100 && !charged.charging)
    await page.keyboard.press('g')
    const rejoin=await sample(6)
    console.log('Rejoin',rejoin)
    assert(rejoin.auto && rejoin.id==='route' && Math.abs(rejoin.s-532724)<25)
    await page.addStyleTag({content:'#hud,#deck,#guide,#toast {display:none!important}'})
    for(const [id,shotAt] of Object.entries(scenes)){
      const state=await page.evaluate(v=>window.reliefStudy(v),shotAt)
      console.log(id,state)
      if(shotAt===532790)assert(Math.abs(state.shoulder)<1)
      await shot(id)
    }
    assert.deepEqual(errors,[])
  } else if (process.env.HANDLING) {
    const check = (frames = 0) => page.evaluate(n => window.checkHandling(n), frames)
    page.setDefaultTimeout(18000)
    const drive = page.locator('[data-tab="3"]')
    const mode = page.locator('#handlingMode')
    const start = await check(2)
    assert.equal(start.handling, 'arcade')
    assert(start.auto)
    await page.waitForFunction(() => window.checkHandling(1).rig === 3)
    await drive.click()
    await page.selectOption('#qualityMode', {index:2})
    assert.equal((await check(1)).rig, undefined)
    await page.selectOption('#qualityMode', {index:0})
    assert.equal((await check(1)).rig, 3)
    await mode.selectOption('touring')
    assert.equal((await check()).handling, 'touring')
    await page.reload({ timeout: 120000 })
    await page.waitForFunction(() => window.checkHandling, null, { timeout: 120000 })
    await page.waitForFunction(() => window.checkHandling(1).rig === 3)
    const restored = await check(180)
    console.log('Autopilot approach', restored.speed, restored.roll)
    assert.equal(restored.handling, 'touring')
    await drive.click()
    await mode.selectOption('arcade')
    await page.locator('[data-tab="0"]').click()
    await page.locator('#expand').click()
    await page.keyboard.press('u')
    await page.keyboard.down('a')
    const left = await check(9)
    await page.keyboard.up('a')
    const released = await check(20)
    assert(!left.auto && left.handling === 'arcade' && left.steer > 0.5)
    assert(left.angle > restored.angle && released.speed > 0)
    console.log('Load', left.speed, left.steer, left.roll, released.roll, left.rig)
    assert(left.rig === 3 && left.roll < 0)
    console.log('Front suspension and turn roll',left.pitch,left.roll)
    assert(Math.abs(released.steer) < 0.01)
    await page.keyboard.down('d')
    const right = await check(9)
    await page.keyboard.up('d')
    assert(right.angle < released.angle)
    await page.keyboard.press('g')
    const resume = await check(15)
    assert(resume.auto && resume.s > restored.s && !resume.blocked)
    await page.evaluate(()=>window.rideCamera(3))
    await page.keyboard.down('s')
    const brake = await check(16)
    assert(!brake.auto && brake.pitch < -0.003 && brake.speed < resume.speed)
    await page.keyboard.up('s')
    await shot('braking-cabin')
    await page.evaluate(()=>window.rideCamera(0))
    await page.keyboard.down('Space')
    await page.keyboard.down('a')
    const skid = await check(12)
    assert(skid.slipping && skid.scrub > 0 && skid.rig === 3)
    await page.keyboard.up('a')
    await page.keyboard.up('Space')
    const catchUp = await check(48)
    assert(!catchUp.slipping && catchUp.scrub < 0.01)
    await shot('release-chase')
    console.log('Braking and tire scrub',brake.pitch,skid.scrub,catchUp.scrub)
    assert.deepEqual(errors, [])
    console.log('Drive menu, persisted mode, keyboard steering, release and autopilot resume passed')
  } else if (process.env.UNDERPASS) {
    const {default:pack}=await import('../src/builder/central.json',{with:{type:'json'}})
    const spec=pack.tunnels[0]
    const pass=await page.evaluate(spec=>window.passUnder(spec),spec)
    console.log('Rainy tunnel drive',pass)
    assert(pass.inside>5 && pass.clear>0.18 && pass.car>1.09)
    assert(pass.auto && pass.at>spec.end && pass.rendered && pass.rain>.5)
    assert.deepEqual(errors,[])
  }else if (process.env.COASTRUN) {
    const result=await page.evaluate(()=>window.coastRun())
    console.log(process.env.COASTRUN,result)
    assert.ok(result.opening>2 && result.tank>0)
    assert.ok(Math.abs(result.start-result.target)>55000)
    assert.ok(Math.abs(result.end-result.target)<1)
    assert.equal(result.retreat,0)
    assert.equal(result.event,'arrive')
    assert.ok(result.peak<5.6)
    assert.deepEqual(errors,[])
  } else if (process.env.MILETRIP) {
    const drive = async (n) => page.evaluate((n) => window.driveReview(n), n)
    const first = await drive(4)
    console.log('Start', first)
    assert.ok(first.s > 503735 && first.s < 503800 && first.auto && first.good)
    await page.keyboard.press('u')
    await shot('director')
    const across = await drive(230)
    console.log('Across', across)
    assert.ok(across.s > 503942 && across.auto && across.good)
    await page.keyboard.press('u')
    await page.keyboard.press('t')
    await page.click('#chapter')
    const slider = page.locator('#milePicker input')
    await slider.fill('124')
    const box = await page.locator('#milePicker').boundingBox()
    const btn = await page.locator('#mileStart').boundingBox()
    assert.ok(box.width > 780 && btn.x + btn.width <= box.x + box.width)
    await shot('selector')
    assert.equal(
      await page.locator('#milePicker output').textContent(),
      'Mile 124',
    )
    await page.click('#mileStart')
    const valley = await drive(84)
    console.log('Valley', valley)
    assert.ok(
      valley.s > 124 * 1609.344 + 10 &&
        valley.s < 125 * 1609.344 &&
        valley.good &&
        valley.auto,
    )
    await page.keyboard.press('t')
    await page.click('#chapter')
    await page.selectOption('#milePicker select', '704000')
    await page.click('#mileStart')
    const city = await drive(114)
    console.log('City', city)
    assert.ok(city.s > 704020 && city.good && city.auto)
    assert.deepEqual(errors, [])
  } else if (process.env.MILES) {
    await page.keyboard.press('u')
    const views = {
      northBluff: [506600,[8.4,4.65,-5.9],[0,2.6,1],19.067,50],
      northRim: [506200,[7.6,4.1,-6],[1,2.1,1.3],19.067,47],
      northSun: [506700,[8.1,4.4,-6],[0,2.2,1],16.35,49],
      bluffDawn: [479550,[2,3.1,8],[2,6,-30],7.23,51],
      lamp: [479550,[3,4,9],[2,5,-20],7.23,54,3.66],
      vine: [327969,[-1,6,5],[-85,-3,-16],15.8,46],
      grove: [158915,[2,3,6],[30,.4,-27],14.25,49],
      field: [563054,[4,5,10],[-30,0,-13],16.1,47],
      surDusk: [477681,[3,3.8,8],[-4,1,-23],17.24,50],
      arcSea: [503824,[-43,6,-120],[-17,-17,-16],13.82,58],
      arcBluff: [503824,[-66,19,-158],[-35,-26,-12],12.55,52],
      arcSun: [503824,[-52,11,-147],[-34,-16,-21],16.25,49],
      arch: [503824, [-167, 38, -83], [1, -23, 0], 16.7, 47],
      road: [503725, [1.9, 2.2, 7], [1.9, 1, -23], 15.9, 48],
      west: [44112, [4, 2.9, 8], [-2, 1, -24], 16.4, 51],
      valley: [200705, [3, 2.6, 8], [4, 1, -21], 15.8, 49],
      farms: [563300, [6, 8, 12], [-9, 0, -23], 15, 49],
      sur: [441800, [5, 3.8, 8], [-3, 1, -20], 16.4, 52],
      north: [643830, [5, 4, 8], [-1, 1, -19], 17.2, 52],
      city: [724200, [4, 3, 9], [4, 1, -26], 14.6, 46],
    }
    for (const name of process.env.MILES.split(',')) {
      const v = views[name] ?? [+name, [4, 3, 9], [3, 1, -23], 15.6, 49]
      console.log(name, await page.evaluate((v) => window.mile(v), v))
      await page.waitForTimeout(400)
      await shot(name)
    }
    assert.deepEqual(errors, [])
  } else if (process.env.GOLD) {
    const gold = (id, mode) =>
      page.evaluate(([id, mode]) => window.gold(id, mode), [id, mode])
    if (process.env.LINK) {
      await gold('zuma', 'view')
      await page.evaluate(() => window.pierReview('chapter'))
      await shot('menu')
      await page
        .locator('#outings main > div')
        .filter({ hasText: 'El Matador' })
        .getByText('Drive here')
        .click()
      for (let n = 0; n < 13; n++) {
        const a = await page.evaluate(() => {
          window.testFrame(350)
          return window.statusTrip()
        })
        console.log('Linked', a.id, a.s, a.assist, !!a.car, a.auto, a.goal)
        if (!a.auto && !a.car && !a.goal) break
      }
      const a = await page.evaluate(() => window.statusTrip())
      assert.ok(Math.abs(a.s - 37763) < 4 && !a.car && !a.auto && !a.goal)
      const exit = await gold('matador', 'exit')
      console.log(exit)
      assert.ok(exit.back && exit.hint.includes('G'))
      await shot('access')
      let walk = await gold('matador', 'go')
      for (let n = 0; n < 10 && walk.walk; n++)
        walk = await gold('matador', 'more')
      console.log(walk)
      assert.ok(walk.end < 1)
    } else if (process.env.REVIEW) await page.keyboard.press('u')
    for (const id of process.env.LINK ? [] : process.env.GOLD.split(',')) {
      if (process.env.BAYS) {
        if (id !== 'dume') await gold(id, 'approach')
        let a
        for (let i = 0; i < 22; i++) {
          a = await page.evaluate(() => window.driveReview(390))
          console.log(id, a.s, a.speed, a.auto, a.goal)
          if (!a.auto) break
        }
        console.log(a)
        assert.ok(!a.auto && !a.goal && a.off > 7 && a.off < 12)
        const exit = await gold(id, 'exit')
        console.log('exit', exit)
        assert.ok(exit.back && exit.hint.includes('G'))
        continue
      }
      if (process.env.REVIEW) {
        console.log(id, await gold(id, 'view'))
        await shot(id)
        continue
      }
      console.log(id, await gold(id, 'start'))
      for (const back of [false, true]) {
        let a = await gold(id, 'go')
        for (let k = 0; k < 28 && a.walk; k++) {
          console.log(id, k, a.walk, a.end, a.height, a.riding)
          a = await gold(id, 'more')
        }
        console.log(id, back, a)
        assert.ok(back ? a.back < 3 : a.end < 1, id + ' excursion failed')
        if (!back && id === 'ventura') {
          a = await gold(id, 'rest')
          console.log('after rest', a)
          assert.ok(a.energy > 75)
        }
      }
    }
    assert.deepEqual(errors, [])
  } else if (process.env.RENDER) {
    await page.evaluate(() => window.pierReview('chapter'))
    await shot('invitation')
    await page.click('#pacificStart')
    await page.keyboard.press('u')
    await page.evaluate(() => window.driveReview(106))
    await shot('dream')
    await page.keyboard.press('Shift+6')
    await page.keyboard.press('c')
    await page.keyboard.press('c')
    await page.keyboard.press('c')
    await page.evaluate(() => window.testFrame(10))
    await shot('mirror')
  } else if (process.env.PACIFIC) {
    let r
    for (let i = 0; i < 32; i++) {
      r = await page.evaluate((n) => window.driveReview(n), i === 0 ? 116 : 350)
      console.log(
        'drive',
        i,
        r.s,
        r.auto,
        r.off,
        r.speed,
        r.hour,
        r.goal,
        r.view,
        r.good,
      )
      if ([0, 5, 12].includes(i)) await shot('coast' + i)
      if (!r.auto) break
    }
    assert.ok(
      !r.auto && r.good && Math.abs(r.s - 17698) < 2 && r.off > 7,
      JSON.stringify(r),
    )
    await shot('arrival')
    await page.keyboard.press('f')
    console.log('exit', await page.evaluate(() => window.testFrame(50)))
    assert.ok((await page.evaluate(() => window.statusTrip())).car)
    await page.keyboard.press('g')
    const guided = await page.evaluate(() => window.walkDeck(1900))
    console.log('terrace', guided)
    assert.equal(guided.table, 'malibu/daybreak')
    await page.evaluate(() => window.testFrame(26))
    await page.keyboard.press('q')
    await page.click('[data-menu=brew]')
    await page.click('#payCafe')
    const coffee = await page.evaluate(() => window.supper(300))
    assert.deepEqual(coffee.order, ['brew'])
    await page.keyboard.press('4')
    await page.evaluate(() => window.testFrame(48))
    await page.keyboard.press('g')
    const back = await page.evaluate(() => window.walkDeck(1950))
    console.log('boarding', back)
    assert.ok(back.transfer)
    await page.evaluate(() => window.testFrame(65))
    assert.ok(!(await page.evaluate(() => window.statusTrip())).car)
  } else if (process.env.SUPPER) {
    const dine = async (mode) => page.evaluate((n) => window.supper(n), mode)
    const before = await dine('sit')
    console.log(before)
    assert.equal(before.at, 'malibu/daybreak')
    for (const s of [
      '[data-menu=salt]',
      '[data-menu=sunrise]',
      '[data-tip="10"]',
      '#payCafe',
    ])
      await page.click(s)
    console.log(await dine(182))
    await shot('server')
    const after = await dine('view')
    console.log(after)
    assert.equal(before.cash - after.cash, 1540)
    assert.deepEqual(after.order, ['salt', 'sunrise'])
    assert.ok(after.view)
    await shot('supper')
    await page.keyboard.press('4')
    const sip = await dine(8)
    console.log('sip', sip)
    assert.equal(sip.active, 'coffee')
    await shot('sip')
    await dine(72)
    await page.keyboard.press('e')
    assert.ok(!(await dine(30)).at)
    const sample = async (mode) =>
      page.evaluate((n) => window.pierReview(n), mode)
    assert.ok((await sample('shop')).ok)
    await page.click('[data-kit="0"]')
    const kit = await sample('reload')
    console.log('saved kit', kit)
    assert.ok(kit.kit['sea-float'])
    assert.equal(kit.cash, after.cash - 425)
    assert.ok((await sample('cast')).cast.window > 2)
    await sample('chapter')
    await shot('invitation')
    await page.click('#pacificStart')
    const r = await page.evaluate(() => window.driveReview(36))
    console.log(r)
    assert.equal(r.goal, 'Malibu Pier')
    assert.ok(r.auto)
  } else if (process.env.DREAM) {
    for (const [name, args] of Object.entries({
      store: [-0.6, 1.68, 193.3, 4, 1.65, 196, 17.1],
      landing: [0, 1.65, 181, 0, 1.7, 196, 17.22],
      dusk: [3, 2, 206, 11, 1, 211, 17.52],
      water: [-14, 1.8, 210, -55, -1, 166, 15.5],
    })) {
      await page.evaluate((args) => window.deckView(args), args)
      await shot(name)
    }
  } else if (process.env.GUIDE) {
    const panel = page.locator('#coastGuide')
    const step = (n) => page.evaluate((n) => window.testFrame(n), n)
    const button = (name) => panel.locator('[data-do="' + name + '"]').click()
    const check = async (name) => {
      const id = await panel.getAttribute('data-story')
      console.log(
        'Guide',
        id,
        await panel.getAttribute('data-mode'),
        await panel.getAttribute('hidden'),
      )
      assert.equal(id, name)
      assert.equal(await panel.getAttribute('data-mode'), 'story')
      await page.waitForFunction(
        () =>
          document.querySelector('#coastGuide img')?.complete ||
          document.querySelector('.guidePhoto')?.dataset.failed === 'true',
      )
      console.log(
        'Photo',
        await panel
          .locator('.guidePhoto')
          .evaluate((e) => e.querySelector('img')?.naturalWidth || 0),
      )
      await shot(name)
    }
    await step(4)
    await check('blueys')
    await button('speak')
    assert.match(await page.evaluate(() => window.readings[0]), /Chagaccino/i)
    await page.keyboard.press('Escape')
    assert.equal(await page.evaluate(() => window.readings.at(-1)), 'paused')
    await page.keyboard.press('Escape')
    await step(4)
    assert.equal(await page.evaluate(() => window.readings.at(-1)), 'resumed')
    await button('speak')
    assert.equal(await page.evaluate(() => window.readings.at(-1)), 'cancelled')
    await button('zoom')
    assert(await panel.evaluate((el) => el.classList.contains('guideZoom')))
    await button('zoom')
    await button('pin')
    await button('nextPhoto')
    await button('pin')
    await page.mouse.move(100, 160)
    await step(230)
    assert.equal(await panel.getAttribute('data-mode'), 'story')
    await button('close')
    await page.keyboard.press(';')
    await button('list')
    assert.equal(await panel.locator('[data-i]').count(), 47)
    await shot('contents')
    await button('close')
    await page.mouse.move(30, 30)
    for (const [mode, id] of [
      ['merge', 'highway'],
      ['ridge17698', 'pier'],
      ['ridge503942', 'bixby'],
      ['finish', 'gate'],
    ]) {
      await run(1, mode)
      await step(4)
      await check(id)
      assert.equal(await panel.locator('img').count(), 1)
      if (id === 'highway') {
        await step(275)
        assert.equal(await panel.getAttribute('data-mode'), 'tab')
        await shot('tab')
      }
    }
    await button('list')
    await button('auto')
    await panel.locator('[data-i="1"]').click()
    await button('directions')
    assert.equal(
      (await page.evaluate(() => window.statusTrip())).goal,
      "Bubuey's",
    )
    await page.keyboard.press('u')
    await step(2)
    assert(!(await panel.locator('.guideTab').isVisible()))
    await page.keyboard.press('u')
    await step(2)
    assert(await panel.locator('.guideTab').isVisible())
    assert.deepEqual(errors, [])
  } else if (process.env.CHAPTER) {
    const tick = (n) => page.evaluate((n) => window.tripGear(n), n)
    const hop = async (i) => {
      await page.keyboard.press('t')
      await page.click('#chapter')
      await page.click('[data-hop="' + i + '"]')
      console.log('Outing', i, await tick(5))
    }
    await page.keyboard.press('Enter')
    assert.equal((await tick(3)).name, 'Alex')
    if (process.env.LAGOON) {
      await hop(3)
      await shot('lagoon')
      await page.keyboard.press('0')
      await page.waitForSelector('[data-place]')
      await page.keyboard.press('Escape')
      assert.deepEqual(errors, [])
      console.log('Lagoon passed')
    } else {
      await hop(1)
      await page.keyboard.press('j')
      const line = await tick(3)
      assert.ok(line.cast)
      await shot('cast')
      await tick(Math.ceil((line.cast.delay - 0.25) * 10))
      await page.keyboard.press('j')
      assert.equal((await tick(1)).catch, 1)
      await hop(2)
      await page.keyboard.down('Shift')
      await page.keyboard.down('w')
      let sample
      for (let i = 0; i < 35; i++) {
        sample = await tick(12)
        if (sample.swim) break
      }
      console.log(
        'Ocean',
        sample,
        await page.evaluate(() => window.statusTrip()),
      )
      assert(sample.swim)
      await shot('swim')
      await page.keyboard.up('Shift')
      await page.keyboard.press('j')
      const surfing = await tick(24)
      console.log('Surf', surfing)
      assert(surfing.boardMeters > 1)
      await shot('surf')
      await page.keyboard.up('w')
      await hop(4)
      await page.keyboard.press('f')
      await tick(30)
      await page.keyboard.press('k')
      console.log(await tick(3))
      assert.equal((await tick(1)).ride, 'bike')
      await shot('bike')
      await page.keyboard.press('k')
      assert.equal((await tick(1)).ride, null)
      for (const i of [0, 3, 5, 6, 7]) {
        await hop(i)
        if (i === 3) {
          await page.keyboard.press('0')
          await page.waitForSelector('[data-place]')
          await page.keyboard.press('Escape')
          await shot('lagoon')
        }
      }
      assert.deepEqual(errors, [])
      console.log('Chapter passed')
    }
  } else if (process.env.WAKE) {
    for (const [label, ...view] of [
      ['desk', 'dewey', [9.47, 1.67, -0.27], [5.6, 1.36, 1.26], 8.1],
      ['patio', 'bubueys', [-3.33, 1.65, -1.66], [-2, 1.33, -11.52], 9.28],
      ['friends', 'bubueys', [-0.84, 1.53, -9.49], [-2.55, 1.15, -9.45], 8.96],
    ]) {
      await page.evaluate(
        ([v, name]) => {
          window.framing(v)
          document.getElementById('hud').style.visibility = 'hidden'
        },
        [view, label],
      )
      await shot(label)
    }
    assert.deepEqual(errors, [])
  } else if (process.env.VALET) {
    for (const [label, ...view] of [
      ['alley', 'bubueys', [-14, 1.88, -1.12], [0, 2.12, 0], 9.28],
      ['guestBay', 'bubueys', [-15, 3.6, -7.7], [-2.4, 1.66, -1.45], 9.28],
      ['patio', 'bubueys', [-3.33, 1.65, -1.66], [-2, 1.33, -11.52], 9.28],
      ['house', 'dewey', [-13.4, 1.73, -2.1], [0, 2.63, 0.4], 8.17],
    ]) {
      await page.evaluate(
        ([v, name]) => {
          window.framing(v)
          document.getElementById('hud').style.visibility =
            name !== 'house' ? 'hidden' : ''
        },
        [view, label],
      )
      await shot(label)
    }
    assert.deepEqual(errors, [])
  } else if (process.env.PROLOGUE) {
    const step = (n) => page.evaluate((n) => window.testFrame(n), n)
    for (const [name, n] of [
      ['arrival', 14],
      ['car', 36],
      ['morning', 38],
      ['ready', 31],
    ]) {
      console.log(await step(n))
      await shot(name)
    }
    assert.equal(await page.locator('#prologue').count(), 0)
    assert.doesNotMatch(await page.locator('#toast').innerText(), /20.13/)
    await page.keyboard.press('Shift+/')
    await page.waitForSelector('#keyBoard')
    assert.match(await page.locator('[data-key="G"]').innerText(), /Autopilot/)
    await shot('keys')
    await page.keyboard.press('Escape')
    await page.keyboard.press('t')
    await page.locator('#checkpoints').click()
    await shot('ledger')
    await page.locator('#playerName').click()
    if (process.env.EXTRA) await shot('profiles')
    await page.locator('#playerName').click()
    await page.locator('#ledger li.earned button').first().click()
    console.log(await step(2))
    await page.reload()
    await page.waitForFunction(() => window.statusTrip)
    assert.equal(await page.locator('#prologue').count(), 0)
    assert.ok((await page.evaluate(() => window.statusTrip())).car)
    assert.deepEqual(errors, [])
    await page.keyboard.press('t')
    await page.locator('#checkpoints').click()
    await page.locator('#playerName').click()
    await page.locator('#alias').fill('Jo')
    await page.locator('#add').click()
    await page.fill('#characterName', 'Jules')
    await page.click('#saveStyle')
    await page.waitForSelector('#prologue')
    await page.keyboard.press('g')
    assert.equal(await page.locator('#prologue').count(), 0)
    assert.ok((await page.evaluate(() => window.statusTrip())).assist)
    assert.deepEqual(errors, [])
    console.log(
      'Onboarding, saved start, player menu, new player and reload passed',
    )
  } else if (process.env.SCENIC) {
    const start = await page.evaluate(() => [
      window.statusTrip(),
      window.testFrame(2),
    ])
    console.log('Scenic start', start)
    assert(start[0].id === 'sm' && start[0].auto)
    await shot('scenic')
    const progress = async (n) =>
      console.log('progress', await page.evaluate((n) => window.morning(n), n))
    await progress(143)
    await shot('descending')
    await progress(890)
    const end = await page.evaluate(() => [window.statusTrip(), window.driving])
    console.log('Result', end)
    assert(end[0].id === 'route' && end[0].speed > 4 && !end[1].restored)
    assert((await run(150)).s > 140)
    assert.deepEqual(errors, [])
  } else if (process.env.LIVE) {
    await page.evaluate(() => {
      window.streetStudy([1.6, -575, 0, 8.65, 8])
      window.chooseTest()
    })
    const advance = async (n) => page.evaluate((n) => window.testFrame(n), n)
    for (const [key, mode] of [
      ['b', 'market'],
      ['Shift+/', 'keys'],
      ['t', 'travel'],
      ['0', 'journal'],
      ['8', 'studio'],
      ['x', ''],
      ['Tab', ''],
    ]) {
      await page.keyboard.press(key)
      const a = await advance(1),
        b = await advance(12)
      console.log(key, a.modal, b.hour - a.hour, b.z - a.z, b.turn)
      assert.equal(a.modal, mode)
      if (mode === 'travel') {
        const scale = () =>
          page.locator('#routeMap').evaluate((m) => +m.dataset.scale)
        const base = await scale()
        await page.locator('#nearer').click()
        assert((await scale()) > base)
        await page.locator('#fitTravel').click()
        assert(Math.abs((await scale()) - base) < 1e-8)
        await shot('planner')
      }
      if (mode === 'keys') {
        await page.locator('[data-mode="walk"]').click()
        await page.locator('[data-key="Space"]').focus()
        assert.match(await page.locator('#keyInfo').innerText(), /Jump/)
      }
      assert(b.auto && b.hour > a.hour && Math.abs(b.z - a.z) > 0.1)
      await page.keyboard.press('Escape')
      assert.equal((await advance(1)).modal, '')
    }
    await page.keyboard.press('b')
    await page.keyboard.press('p')
    const a = await advance(1),
      b = await advance(18)
    assert.equal(a.modal, 'pause')
    assert.equal(a.hour, b.hour)
    assert.equal(a.z, b.z)
    await page.locator('#resume').click()
    assert((await advance(8)).hour > b.hour)
    const scale = () => page.locator('#map').evaluate((m) => +m.dataset.scale)
    const s = await scale()
    await page.locator('#wider').click()
    await advance(1)
    assert((await scale()) < s)
    await page.locator('#mapFit').click()
    await advance(1)
    assert(await page.locator('#map').evaluate((m) => +m.dataset.chart < 0.002))
    await page.locator('#followMap').click()
    await advance(1)
    assert(
      await page
        .locator('#map')
        .evaluate((m) => m.dataset.zoom === '1' && m.dataset.fit === 'no'),
    )
    await page.evaluate(() => {
      window.streetStudy([6, -650, 0, 9.4, 3])
    })
    await page.keyboard.press('b')
    console.log(
      'Parking',
      await page.evaluate(() => window.testFrame(1)),
      await page.locator('#window').innerText(),
    )
    const button = (name) => page.getByRole('button', { name }).first()
    await button(/Park 1 hour/).click()
    assert(await button(/Paid/).isDisabled())
    await button(/Open trunk/).click()
    await button(/Store Spring water/).click()
    await button(/Take Spring water/).click()
    await button(/Back to bag/).click()
    assert(await page.locator('[data-supply=water]').isEnabled())
    assert.deepEqual(errors, [])
  } else if (process.env.BLUFF) {
    for (const [name, loc] of [
      ['approach', [1.6, -916, 0.015, 16.1, 14]],
      ['cut', [-40.48, -1066, 0.066, 16.8, 15]],
      ['coast', [-52.4, -1241, 0.12, 17.5, 15]],
      ['turn', [-34.5, -984, 0.49, 16.3, 17]],
    ]) {
      await page.evaluate((q) => window.streetStudy(q), loc)
      await shot(name)
    }
    assert.deepEqual(errors, [])
  } else if (process.env.DRIVER) {
    await page.evaluate(() =>
      window.streetStudy([2422, 2358, -0.158, 8.62, 12]),
    )
    await page.evaluate(() => chooseTest())
    await shot('road')
    await page.keyboard.press('Escape')
    await shot('pause')
    await page.keyboard.press('Escape')
    if (process.env.DRIVER !== 'before') {
      await page.keyboard.press('Shift+/')
      await shot('keys')
      await page.keyboard.press('Escape')
      await page.locator('#mapFit').click()
      await shot('full')
      await page.locator('#mapFit').click()
    }
    assert.deepEqual(errors, [])
  } else if (process.env.PATIO) {
    const order = await page.evaluate(() => window.patioMenu())
    console.log(order)
    assert.equal(order.count, 44)
    assert.equal(order.total, 'Pay $20.13')
    if (process.env.TASTING) {
      console.log(await page.evaluate(() => window.tasting()))
      await shot('table')
      console.log(await page.evaluate(() => window.tasteCoffee()))
      await shot('sip')
      assert.deepEqual(errors, [])
    } else {
      await shot('menu')
      const result = await page.evaluate(() => window.patioCheck())
      console.log(result)
      assert(
        result.riding &&
          result.sips === 2 &&
          result.orders === 1 &&
          result.charged === 2013,
      )
      assert.deepEqual(errors, [])
    }
  } else if (process.env.COURT) {
    for (const [label, ...view] of [
      ['alley', 'bubueys', [-14, 1.88, -1.12], [0, 2.12, 0], 9.28],
      ['terrace', 'bubueys', [-7.55, 1.62, -2.79], [-2.4, 1.55, 2.57], 10.48],
      ['desk', 'dewey', [9.47, 1.67, -0.27], [5.6, 1.36, 1.26], 8.1],
      ['house', 'dewey', [-13.4, 1.73, -2.1], [0, 2.63, 0.4], 8.17],
    ]) {
      await page.evaluate((v) => window.framing(v), view)
      await shot(label)
    }
    assert.deepEqual(errors, [])
  } else if (process.env.APPROACH) {
    const start = await page.evaluate(() => window.statusTrip())
    assert.equal(start.car, null)
    assert.equal(start.goal, "Bubuey's")
    await page.keyboard.press('g')
    await page.evaluate(() => window.morning(175))
    const hold = await page.evaluate(() => window.statusTrip())
    console.log('During crossing', hold)
    assert.equal(hold.town, 'signal')
    assert(hold.speed < 0.18)
    await shot('waiting')
    await page.evaluate(() => window.morning(190))
    const clear = await page.evaluate(() => window.statusTrip())
    console.log('Released', clear)
    assert(clear.z < start.z - 40 && clear.auto)
    assert.equal(clear.stuck, 0)
    assert.deepEqual(errors, [])
  } else if (process.env.AVENUES) {
    for (const [name, ...pose] of [
      ['pierAve', 2421.55, 2327.25, -0.159, 8.47, 96],
      ['hill', 2454.06, 2112.44, -0.153, 16.96, 106],
      ['berkeley', 3679.2, 474.49, -Math.PI / 2, 10.36, 94],
    ]) {
      console.log(name, await page.evaluate((q) => window.streetStudy(q), pose))
      await shot(name)
    }
    assert.deepEqual(errors, [])
  } else if (process.env.REGULARS) {
    const result = await page.evaluate(() => window.returnVisit())
    assert.match(result.label, /flat white/i)
    await page.keyboard.press('e')
    const reply = await page.locator('#toast').textContent()
    console.log(result, reply)
    assert.ok(reply.includes(result.name))
    assert.deepEqual(errors, [])
  } else if (process.env.MORNING) {
    const progress = async (n) => page.evaluate((n) => window.morning(n), n)
    console.log('start', await progress(8))
    assert.match(await page.title(), /Wanderlust/)
    await shot('guest')
    if (process.env.FACADE) {
      await page.evaluate(() => window.previewLot())
      await shot('front')
    } else {
      if(process.env.PIER_BREAKFAST){
        await page.keyboard.press('t')
        for(const selector of ['#chapter','#outings [data-album]','[data-place=patio]','#golden [data-go]'])
          await page.locator(selector).click({timeout:9000})
      }else await page.keyboard.press('g')
      let a,
        seen = false
      for (let i = 0; i < 45; i++) {
        if (process.env.STREETS && i === 0) {
          for (const n of [130, 180, 340]) {
            console.log('street', await progress(n))
            await shot('street' + n)
          }
        }
        a = await progress(680)
        console.log(i, a.join(' / '))
        if (a[7] && !seen) {
          if (process.env.REVIEW) {
            await progress(125)
            await shot('breakfast')
          }
          seen = true
        }
        if (a[0] === 'route' || (!a[4] && !a[6] && !a[12])) break
      }
      const drive = await page.evaluate(() => window.driving)
      console.log('Drive', JSON.stringify(drive))
      if(process.env.PIER_BREAKFAST){
        assert.equal(a[0],'sm')
        assert(seen && a[13]?.includes('Chagaccino'))
        assert(!a[6]&&Math.hypot(a[1]+293,a[2]-82)<165)
        assert.deepEqual(errors,[])
        console.log('Dewey, patio, drive to pier passed')
      }else if (!process.env.REVIEW && !process.env.STREETS) {
        assert.equal(drive.restored, 0)
        assert.ok(drive.parking && drive.reverse && drive.guest)
        assert.equal(drive.restroom, 'sm/bubueys')
        assert.ok(Math.min(...drive.needs) > 0)
        const saved = await page.evaluate(() => window.readStamps())
        assert.ok(
          ['dewey', 'berkeley', 'incline', 'pch'].every((id) =>
            saved.includes(id),
          ),
          saved.join(','),
        )
        await page.evaluate(() => window.trialContact())
        const visit = await page.evaluate(() => window.resumeBreakfast())
        console.log('Returned to guest space with saved balance', visit)
        assert.ok(visit.pushed)
        assert(Object.values(drive.waits).some((samples) => samples >= 10))
        if (process.env.NEEDS) {
          const town = await page.evaluate(() => window.townNeeds())
          console.log('Town approach', town)
          assert.ok(town.arrived && town.min > 0)
          for (const action of ['pay', 'meal', 'water', 'rest'])
            assert.ok(town.seen.includes(action))
          assert.equal(town.paid, 1225)
        }
      }
      if(!process.env.PIER_BREAKFAST)assert.equal(a[0], 'route')
      assert.ok(
        seen && a[13] && (process.env.PIER_BREAKFAST||a[6]) && a[9] === 2987 && a[13].includes('Chagaccino'),
      )
      assert.deepEqual(errors, [])
    }
  } else if (process.env.RIDGE) {
    for (const s of process.env.RIDGE.split(',')) {
      await run(1, 'ridge' + s)
      await run(20)
      await shot('ridge' + s)
    }
    assert.deepEqual(errors, [])
  } else if (process.env.STREETS) {
    for (const mode of ['avenue', 'merge', 'exterior']) {
      await run(1, mode)
      await run(20)
      await shot(mode)
    }
    assert.deepEqual(errors, [])
  } else if (process.env.STAY) {
    console.log('initial', await page.evaluate(() => window.statusTrip()))
    await page.keyboard.press('g')
    await run(15)
    await page.keyboard.press('g')
    assert.ok(!(await run(1)).assist)
    await page.keyboard.press('g')
    assert.ok((await run(160)).auto)
    const tab = await page.evaluate(() => window.backgroundCheck())
    console.log('Background', tab)
    assert.ok(tab.playing.elapsed > 0 && tab.playing.auto && !tab.playing.modal)
    assert.equal(tab.paused.elapsed, 0)
    const hotel = await run(7200, 'hotel')
    await shot('hotel')
    const rested = await run(45)
    assert.ok(hotel.counter && rested.energy > 92 && rested.car)
    await page.keyboard.press('g')
    const back = await run(240)
    assert.ok(!back.car && back.auto)
    await run(1, 'merge')
    await run(18)
    await shot('merge')
    assert.deepEqual(errors, [])
  } else if (process.env.VIEWS) {
    const stop = await run(1600, 'arrival')
    assert.ok(stop.end, 'bridge shortcut reaches the same finish')
    await run(36)
    await shot('sunset')
    await run(1, 'night')
    await run(24)
    await shot('night')
    await page.goto(server.resolvedUrls.local[0] + '?lab=tokyo', {
      timeout: 120000,
    })
    await page.waitForSelector('#plateau')
    assert.match(await page.locator('#plateau').innerText(), /Chūō/)
    if (process.env.REVIEW)
      await page.screenshot({
        path: process.env.REVIEW + '/tokyo.png',
        timeout: 90000,
      })
    assert.deepEqual(errors, [])
  } else {
    console.log('home', await page.evaluate(() => window.statusTrip()))
    await shot('lobby')
    await page.keyboard.press('0')
    assert.equal(await page.locator('[data-leg]').count(), 13)
    await page.locator('[data-leg="5"]').click()
    await shot('roadbook')
    await page.locator('[data-finish]').click()
    console.log('outside', await page.evaluate(() => window.walkToCar()))
    await page.keyboard.press('f')
    await run(5)
    await page.keyboard.press('g')
    await run(128)
    if (process.env.SCENES) {
      await run(1, 'finish')
      await run(36)
      await shot('bridge')
      assert.deepEqual(errors, [])
    } else {
      const start = await run(2400, 'out')
      assert.equal(start.id, 'route')
      if (process.env.SPINE) {
        const journey = await page.evaluate(() => window.driveSpine())
        console.log('Highway simulation', journey)
        assert.ok(
          journey.left <= 520 && journey.minimum > 0 && journey.breaks > 0,
        )
      }
      const end = await run(9400, 'end')
      await run(36)
      await shot('gate')
      const south = await run(9200, 'back')
      const home = await run(2100, 'origin')
      assert.equal(start.id, 'route')
      assert.equal(end.id, 'sf')
      assert.ok(end.end)
      assert.equal(south.id, 'route')
      assert.equal(home.id, 'sm')
      assert.deepEqual(errors, [])
      console.log('Northbound and southbound connections passed')
    }
  }
  if (
    process.env.PACIFIC ||
    process.env.DREAM ||
    process.env.SUPPER ||
    process.env.RENDER
  )
    assert.deepEqual(errors, [])
} finally {
  await browser.close()
  await server.close()
}
