import * as T from 'three'

// The blade splines and the optical pass share the dimensions of the
// laminated glass in upholstery.js. Local coordinates are in metres.
const pivots = [
  [-0.792, 0.014, 0.198, 0.917],
  [-0.061, 0.012, 0.222, 0.846],
]
export { pivots as wiperPivots }
function surface(x, v, offset) {
  const t = v / 1.07,
    u = x / (0.919 - 0.095 * t)
  return new T.Vector3(
    x,
    1.024 + 0.661 * t + offset * 0.786,
    -1.322 +
      0.842 * t -
      0.052 * Math.sin(Math.PI * t) -
      0.074 * (1 - u * u) -
      offset * 0.618,
  )
}
export function washers(scene, root, shell, black) {
  const state = (scene.userData.windshield = {
    root,
    phase: 0,
    hz: 0,
    open: 0,
  })
  // One batch for both articulated arms, hinges, springs and flexible rubber.
  const parts = []
  for (const [x, v, start, end] of pivots) {
    const mid = (start + end) / 2
    parts.push(
      [x, v, 0, 0.039, 0.025, 0.016],
      [x, v, 0, mid, 0.031, 0.005],
      [x, v, mid - 0.05, mid + 0.045, 0.022, 0.011],
    )
    for (let i = 0; i < 10; i++) {
      const a = start + ((end - start) * i) / 10,
        b = start + ((end - start) * (i + 1)) / 10
      parts.push(
        [x, v, a, b, 0.005, 0.004],
        [x, v, a, b, 0.011, 0.0048 + (1 - Math.abs(i - 4.5) / 5) * 0.003],
      )
    }
  }
  const batch = new T.InstancedMesh(
    new T.CylinderGeometry(1, 1, 1, 8),
    black,
    parts.length,
  )
  batch.frustumCulled = false
  shell.add(batch)
  const obj = new T.Object3D(),
    up = new T.Vector3(0, 1, 0)
  let drawn = -1
  return () => {
    const angle = state.angle
    if (angle === drawn) return
    drawn = angle
    parts.forEach(([x, y, a, b, h, r], i) => {
      const point = (d) =>
        surface(x + Math.cos(angle) * d, y + Math.sin(angle) * d, h)
      const p = point(a),
        q = point(b)
      obj.position.copy(p).lerp(q, 0.5)
      obj.scale.set(r, p.distanceTo(q) + 0.001, r)
      obj.quaternion.setFromUnitVectors(up, q.sub(p).normalize())
      obj.updateMatrix()
      batch.setMatrixAt(i, obj.matrix)
    })
    batch.instanceMatrix.needsUpdate = true
  }
}

// Recover window UV from the eye ray, including when the driver looks
// sideways. All depths are measured on the same camera Z axis as zAt().
export const glassShader = `
 uniform vec2 fovScale;
 uniform mat4 glassFromEye;
 uniform vec4 blade;
 uniform vec2 previousSweep;
 vec3 waterHash(vec2 p){
   vec3 p3=fract(p.xyx*vec3(.1031,.103,.0973));
   p3+=dot(p3,p3.yzx+33.33);
   return fract((p3.xxy+p3.yzz)*p3.zyx);
 }
 float sweepAge(vec2 point,vec4 pivot){
   vec2 d=point-pivot.xy;
   float r=length(d),a=atan(d.y,d.x);
   if(a<.054||a>1.512||r<pivot.z||r>pivot.w)return 20.;
   float at=acos(clamp(1.-(a-.054)/.729,-1.,1.));
   if(blade.y<.1||blade.x<at)return previousSweep.x+at/previousSweep.y;
   float elapsed=blade.x<6.283185-at?blade.x-at:blade.x+at-6.283185;
   return elapsed/blade.y;
 }
 // Each bead has its own impact, decay and eccentricity. Water travels
 // down a stopped car and is drawn up the sloping glass at speed.
 vec3 bead(vec2 pos,float density,float travel,float age,float strength){
   vec2 cell=pos*density;
   cell.y-=time*travel;
   cell.x+=.17*sin(cell.y*.88+cell.x*.21)*abs(travel);
   vec3 rnd=waterHash(floor(cell));
   vec2 d=fract(cell)-.5-(rnd.yz-.5)*.69;
   float lifetime=fract(time*(.42+.3*rnd.x)+rnd.z*8.);
   float wet=smoothstep(0.,.09,lifetime)*(1.-smoothstep(.62,1.,lifetime));
   float fresh=smoothstep(.04,.21,age-rnd.y*(1.29-.92*rain));
   float radius=(.056+.14*rnd.x*rnd.x)*sqrt(wet*fresh);
   d.y*=.80+.35*rnd.z;
   d.x+=.015*sin(d.y*31.+rnd.x*76.);
   float len=length(d);
   float alpha=(1.-smoothstep(radius*.36,radius+.029,len))*smoothstep(.009,.041,radius)*strength;
   float tail=d.y*sign(travel);
   if(tail<0.)alpha+=.23*exp(-abs(d.x)*40.+tail*6.)*abs(travel)*fresh*wet;
   return vec3(d/max(.047,radius),alpha);
 }
 vec3 glazing(vec3 color,vec2 uv,float depthZ){
   vec3 eye=glassFromEye[3].xyz;
   vec3 ray=mat3(glassFromEye)*vec3((uv*2.-1.)*fovScale,-1.);
   float nearest=depthZ-.008,age=20.;
   vec2 pos=vec2(0.);
   float wind=clamp(abs(blade.w)*.041,0.,1.);
   float drift=-.76;
   bool hit=false;
   float slope=ray.z-ray.y*.842/.661;
   if(slope<-.001){
     float d=(-1.322-eye.z+(eye.y-1.024)*.842/.661)/slope;
     for(int i=0;i<3;i++){
       vec3 p=eye+ray*d;
       float t=(p.y-1.024)/.661;
       float w=.919-.095*clamp(t,0.,1.);
       float u=p.x/w;
       float f=p.z+1.322-.842*t+.052*sin(t*3.14159)+.074*(1.-u*u);
       float deriv=slope+.16336*cos(t*3.14159)*ray.y/.661-.148*u*(ray.x+.095*u*ray.y/.661)/w;
       d-=f/min(-.001,deriv);
     }
     vec3 p=eye+ray*d;
     float t=(p.y-1.024)/.661;
     if(d>.05&&d<nearest&&t>0.&&t<1.&&abs(p.x)<.919-.095*t){
       pos=vec2(p.x,t*1.07);
       age=min(sweepAge(pos,vec4(${pivots[0].join(',')})),sweepAge(pos,vec4(${pivots[1].join(',')})));
       nearest=d;hit=true;drift=mix(-.74,1.36,wind);
     }
   }
   if(abs(ray.x)>.001){
     float d=(sign(ray.x)*.925-eye.x)/ray.x;
     vec3 p=eye+ray*d;
     float opening=p.x<0.&&p.z<.69?.79*blade.z:0.;
     if(d>.024&&d<nearest&&p.z>-.86&&p.z<1.67&&p.y>1.01&&p.y<1.75-opening){
       pos=vec2(p.z,p.y+opening);nearest=d;hit=true;age=20.;drift=-.91;
     }
   }
   if(ray.y>.001){
     float d=(1.718-eye.y)/ray.y;
     vec3 p=eye+ray*d;
     if(d>.03&&d<nearest&&abs(p.x)<.79&&abs(p.z-.448)<.88){
       pos=p.xz;hit=true;age=20.;drift=wind;nearest=d;
     }
   }
   // The hatch glass is rotated 0.763 rad around the transverse axis.
   vec3 normalHatch=vec3(0.,.72279,.69107);
   float exitRay=dot(ray,normalHatch);
   if(exitRay>.001){
     float d=dot(vec3(0.,1.365,1.69)-eye,normalHatch)/exitRay;
     vec3 p=eye+ray*d;
     if(d>.02&&d<nearest&&abs(p.x)<.795&&abs(p.z-1.69)<.3216){
       pos=vec2(p.x,(p.y-1.365)/.69107);hit=true;age=20.;drift=-.6;nearest=d;
     }
   }
   if(!hit)return color;
   vec3 b=bead(pos,43.,0.,age,.97);
   vec3 c=bead(pos+42.4,93.,.02,age,.68);
   if(c.z>b.z)b=c;
   c=bead(pos+18.,26.,drift,age,.92);
   if(c.z>b.z)b=c;
   // Intermittent runnels follow a meandering path on the outside of
   // each pane. Residual streaks dissipate immediately under a blade.
   float lane=floor(pos.x*17.);
   vec3 seed=waterHash(vec2(lane,41.7));
   float u=fract(pos.x*17.)-.22-.56*seed.y+.031*sin(pos.y*53.+seed.z*41.)+.056*sin(pos.y*17.);
   float v=fract(pos.y*2.86-time*drift*(.27+seed.x*.43)+seed.z);
   if(drift<0.)v=1.-v;
   float trail=exp(-abs(u)*36.)*smoothstep(.58,.98,v);
   float head=exp(-length(vec2(u*15.,(v-.977)*57.)));
   float flow=smoothstep(.02,.74,age)*smoothstep(.29,.77,seed.x)*smoothstep(.1,.52,abs(drift));
   float thread=(.53*trail+1.5*head)*flow;
   if(thread>b.z)b=vec3(u*13.,head*.54,thread);
   float water=clamp(b.z*rain,0.,1.);
   if(water>.015){
     vec2 sampleUv=uv-clamp(b.xy,vec2(-1.),vec2(1.))*vec2(.006,.012);
     vec3 through=zAt(sampleUv)>nearest?texture2D(inputColor,sampleUv).rgb:color;
     float glint=exp(-6.*length(b.xy-vec2(-.18,-.49)));
     color=mix(color,through*(.77-.3*b.y)+vec3(.82,.92,1.)*(.021+glint*1.06),water);
   }
   float film=rain*.047*exp(-age*4.)*(.26+waterHash(vec2(floor(length(pos-vec2(-.792,.014))*900.))).r);
   return mix(color,vec3(.53,.63,.68),film);
 }
`
