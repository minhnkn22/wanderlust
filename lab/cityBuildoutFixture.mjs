// Fixed views and probes in district metres. Used by lab/cityBuildout.mjs.
export const cityFixture = `
 window.cityView=({at,eye,look,fov=60,hour=15.25})=>{
   Object.assign(p,{x:at[0],z:at[1]})
   trip.hour=hour;trip.weather=1
   step(9)
   const y=area.height?.(eye[0],eye[2])??0, ty=area.height?.(look[0],look[2])??0
   window.composition=()=>{
     camera.position.set(eye[0],y+eye[1],eye[2])
     camera.lookAt(look[0],ty+look[1],look[2])
     camera.fov=fov;camera.updateProjectionMatrix();camera.updateMatrixWorld()
   }
   return {id:area.id,ground:y}
 }
 // Walk the player in a straight line on foot. Reports where movement stopped.
 window.cityWalk=({from,to,max=900})=>{
   Object.assign(p,{x:from[0],z:from[1]})
   const yaw=Math.atan2(from[0]-to[0],from[1]-to[1])
   p.angle=facing=yaw
   step(3)
   keys.add('KeyW')
   let i=0,best=Infinity,height=[area.height?.(p.x,p.z)??0]
   for(;i<max;i++){
     p.angle=facing=Math.atan2(p.x-to[0],p.z-to[1])
     step()
     const d=Math.hypot(p.x-to[0],p.z-to[1])
     if(d<best)best=d
     if(d<.6)break
     if(i%10===0)height.push(area.height?.(p.x,p.z)??0)
   }
   keys.clear();step(2)
   return {x:p.x,z:p.z,left:best,frames:i,onFoot:!!parked,low:Math.min(...height),high:Math.max(...height),spot:area.plan?.locate(p.x,p.z)?.venue?.id}
 }
 window.cityStatus=()=>({x:p.x,z:p.z,speed:p.speed,auto:!!trip.auto,car:!parked,area:area.id,
   signals:(area.avenues?.nodes||[]).map(n=>n.id+':'+n.lights.join('/')),
   traffic:traffic.filter(v=>v.enabled&&v.root.visible).length})
 window.cityDrive=(n)=>{let hold=0;for(let i=0;i<n;i++){step();if(trip.auto&&p.speed<.15)hold++}return {...window.cityStatus(),hold}}
 window.cityStop=()=>{keys.add('Space');let i=0;for(;i<400&&Math.abs(p.speed)>.03;i++)step();keys.clear();step(3);return {frames:i,speed:p.speed}}
 window.cityGround=(points)=>points.map(([x,z])=>area.height?.(x,z)??0)
`
