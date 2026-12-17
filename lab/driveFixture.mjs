// The route-only endurance test has no avatar, cashier or store. Simulate
// their boundaries explicitly here. lab/breaks.mjs covers physical visits.
export const driveFixture = `
 function simulateBreak(t,car){
   if(t.auto||car.speed!==0||typeof t.breakAt!=='number')throw Error('Incomplete pull-over')
   let plugged=false
   if(nearestLodge(t.breakAt).s===t.breakAt){
     sleep(t,8,{hotel:true})
   }else{
     const energy=t.energy
     service(t,3,'fuel')
     if(t.charging){
       plugged=true
       tick(t,t.charging.duration,0,3,true)
     }
     if(t.energy>energy)throw Error('Slept at a fuel stop')
     service(t,3,'comfort')
     // The fixture has an unlimited grocery budget.
     t.food=t.water=100
   }
   engage(t,car)
   return plugged
 }
`
