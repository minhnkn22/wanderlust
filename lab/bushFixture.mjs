export const bushFixture = `
 window.streetContact=(mode)=>{
   const v=area.plan.venues.find(v=>v.architecture==='twin-bay')
   const {x,z}=v
   if(mode==='bay')return {inBay:parkedIn(v,parked)}
   if(mode==='street')Object.assign(p,{x:x-8,z:z+1})
   if(mode==='curb')Object.assign(p,{x:x-2,z})
   if(mode==='lobby')Object.assign(p,{x:x+2,z})
   if(mode==='portrait')Object.assign(p,{x:x-8,z})
   if(mode==='walk'){
     Object.assign(p,{x:x-7,z})
     p.angle=facing=-Math.PI/2
     keys.add('KeyW')
     for(let i=0;i<140&&!area.plan.locate(p.x,p.z)?.counter;i++)step()
     keys.clear()
     step(5)
     return window.statusTrip()
   }
   facing=Math.PI/2
   step(9)
   const y=area.height(x,z)
   const comp={
     portrait:[-13,1.55,0,-2,1.06,0,50],
     frontage:[-18.33,7.52,1.4,-1,7.9,1.44,64],
     climb:[-9.7,1.57,-19,-6,2.12,9,61],
   }[mode]
   window.composition=comp?()=>{
     const [dx,dy,dz,u,b,c,f]=comp
     camera.position.set(x+dx,y+dy,z+dz)
     camera.lookAt(x+u,y+b,z+c)
     camera.fov=f;camera.updateProjectionMatrix();camera.updateMatrixWorld()
   }:null
   scene.updateMatrixWorld(true)
   const rc=new T.Raycaster()
   function pavement(x,z) {
     const g=area.height(x,z)
     rc.set(new T.Vector3(x,g+.56,z),new T.Vector3(0,-1,0))
     rc.far=1.2
     return rc.intersectObjects(area.group.children,false).find(k=>k.object.visible)?.point.y
   }
   const pt=new T.Vector3()
   const skin=avatar.skin
   const lows=[Infinity,Infinity], points=[]
   for(let i=0;i<skin.geometry.attributes.position.count;i++){
     skin.getVertexPosition(i,pt) // Detached localRig. CPU bone matrices already include world transform.
     const k=pt.z<p.z?0:1
     if(pt.y<lows[k]) {lows[k]=pt.y;points[k]=pt.clone()}
   }
   const deck=mode==='lobby'?y+area.plan.shell.floor:pavement(p.x,p.z)
   const wheels=ride.wheels.map(w=>{
     w.getWorldPosition(pt)
     return pt.y-(w.userData.radius??.35)-pavement(pt.x,pt.z)
   })
   return {mode,x:p.x,z:p.z,feet:lows.map((low,k)=>low-(mode==='lobby'?deck:pavement(points[k].x,points[k].z))),deck,ground:area.height(p.x,p.z),wheels}
 }
`
