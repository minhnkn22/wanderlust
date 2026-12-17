import { rangeState } from './rangeScene'
import { horizonSampler } from './dayArc'
import background from './assets/distance.bin?inline&url'
import profile from './data/coastal.json'
import horizon from './assets/horizon.bin?inline&url'
import { unpack } from './meshkit'
import * as T from 'three'
import overcast from './assets/kloofendal_overcast_puresky.webp?inline'
import { rand } from './geometry'
const clouds = new T.TextureLoader().load(overcast)
clouds.colorSpace = T.SRGBColorSpace
clouds.wrapS = T.RepeatWrapping
export const seaWind = { value: 0 }
export const cover = { value: 0 },
  mist = { value: 0 },
  wet = { value: 0 },
  seconds = { value: 0 }
export function forecast(scene, sky, water, hemi, beam) {
  const ridges = new T.DataTexture(unpack(horizon), 1536, 71)
  ridges.wrapS = T.RepeatWrapping
  ridges.minFilter = ridges.magFilter = T.LinearFilter
  ridges.needsUpdate = true
  const peaks = new T.DataTexture(
    unpack(background),
    profile.angles,
    profile.rows,
  )
  peaks.wrapS = T.RepeatWrapping
  peaks.minFilter = peaks.magFilter = T.LinearFilter
  peaks.needsUpdate = true
  sky.uniforms.coastalAir = { value: scene.fog.color }
  sky.uniforms.distanceBands = { value: peaks }
  sky.uniforms.distScale = {
    value: new T.Vector2(profile.stride, profile.rows),
  }
  sky.uniforms.skyline = { value: ridges }
  sky.uniforms.chainage = { value: 0 }
  sky.uniforms.fullRelief = rangeState
  sky.fragmentShader =
    'uniform sampler2D distanceBands,skyline; uniform vec2 distScale;uniform float chainage,fullRelief;\n' +
    sky.fragmentShader
  water.uniforms.cover = cover
  water.fragmentShader = 'uniform float cover;\n' + water.fragmentShader
  Object.assign(sky.uniforms, {
    storm: { value: clouds },
    seconds,
    cover,
    mist,
  })
  sky.fragmentShader =
    'uniform vec3 coastalAir;uniform sampler2D storm;uniform float seconds,cover,mist;\n' +
    sky.fragmentShader.replace(
      'gl_FragColor=vec4(c,1.);',
      `
     vec3 bank=textureLod(storm,vec2(uv.x+seconds*.00048,.01538+asin(clamp(d.y,0.,1.))*.6268),0.).rgb;
     bank=radiance(bank);
     bank=mix(bank*vec3(.59,.68,.78),vec3(.54,.62,.67),mist*.45);
     bank=mix(vec3(.466,.556,.636),bank,smoothstep(-.03,.14,d.y));
     bank*=vec3(.81,.92,1.)*(.79+.27*mist);
     // Below the horizon both the mesh and sky extension use horizonWater.
     c=mix(c,bank*(.041+.959*day),smoothstep(-.003,.004,d.y)*(1.-(1.-cover)*(1.-cover)));
     vec3 skyOnly=c;
     float warm=dusk*smoothstep(-.112,.042,sun.y);
     // Hazy distant ridgelines along the northern and western horizon.
     if(chainage<0.){
     float az=d.z+.036*d.x;
     float coastSide=smoothstep(.2,.78,-d.x);
     float ridges=smoothstep(-.38,.2,-az+.40)*coastSide;
     for(int i=0;i<3;i++){
       float layer=float(i);
       vec2 at=vec2(az*17.+layer*37.,layer*8.);
       float ht=(.093-layer*.025+.082*(clouds(at*1.9)-.5)+.014*(clouds(at*12.)-.5));
       ht*=ridges*smoothstep(-.69+.068*layer,-.12,-az);
       vec3 rock=mix(vec3(.22,.28,.37),vec3(.36,.206,.205),warm);
       rock=mix(rock,vec3(.24,.31,.4),cover)*(.08+.92*day);
       float edge=(1.-smoothstep(ht-.0015,ht+.0009,d.y))*smoothstep(-.01,.008,d.y)*smoothstep(.0,.024,ht);
       c=mix(c,rock,edge*(.43+.1*layer)*(1.-mist*.92));
     }
     }
     // Use the local 100 m trace where it overlaps the coastwide survey.
     float reach=smoothstep(13700.,14000.,chainage)*(1.-smoothstep(20300.,20700.,chainage));
     if(chainage>=0.&&d.y>-.006){
       vec4 peaks=texture2D(skyline,vec2(.5+atan(d.x,d.z)/6.283185,(chainage-13650.)/7100.))*.408;
       vec2 u=vec2(.5+atan(d.x,d.z)/6.283185,(chainage/distScale.x+.5)/distScale.y);
       vec2 pixel=vec2(.77/float(textureSize(distanceBands,0).x),0.);
       vec4 west=texture2D(distanceBands,u-pixel),east=texture2D(distanceBands,u+pixel);
       vec4 broad=.50*texture2D(distanceBands,u)+.25*(west+east);
       // Angular derivatives of the surveyed skyline supply flank lighting.
       // Modulate light within a band only, preserving the open sea mask.
       vec4 facing=clamp((west-east)*11.,-1.,1.)*dot(vec2(d.z,-d.x),sun.xz);
       float fold=texture2D(tex,vec2(d.x-d.z+lift*.76,lift*.48+d.z*.23)*.115).r-.5;
       peaks=mix(broad*(255./385.),peaks,reach);
       // Offset the two axes in opposite directions with elevation to
       // prevent the zenith projection from stretching into vertical lines.
       float detail=clouds(d.xz*73.+lift*vec2(88.,-101.))-.5;
       peaks+=detail*.0054*smoothstep(vec4(.006),vec4(.17),peaks);
       vec3 land=skyOnly;
       for(int i=3;i>=0;i--){
         if(fullRelief>.5 && i<3)continue;
         float j=float(i);
         float contour=peaks[i];
         float mask=(1.-smoothstep(contour-.001,contour+.0017,lift))*smoothstep(.0,.005,contour);
         vec3 tint=mix(vec3(.134,.20,.269),vec3(.26,.147,.123),warm);
         tint=mix(tint,vec3(.188,.236,.261),cover);
         float viewSun=pow(max(.0,dot(d,sun)),5.);
         float crest=smoothstep(-.006,.0,lift-contour);
         tint=mix(tint,vec3(.54,.28,.156),viewSun*warm*.34);
         tint+=vec3(.026,.028,.021)*crest*(1.-j*.2)*(1.-cover);
         // Keep the horizon behind the solid outer mesh. Give the ridges
         // their own air colour so sky photographs never show through rock.
         float sweep=facing[i]*(1.-reach)*.56+detail*.79+fold*.52;
         float depth=smoothstep(.0,.21,contour-lift);
         vec3 body=tint*(.056+.944*day)*(1.+.33*sweep*(1.-cover)*day);
         body+=vec3(.095,.072,.032)*max(.0,sweep)*day*(1.-cover);
         vec3 air=coastalAir*(.93+.173*j);
         vec3 distant=mix(body,air,.33+.161*j+.12*depth);
         distant+=vec3(.011,.016,.022)*day*j;
         land=mix(land,distant,mask*(1.-.89*mist));
       }
       c=land;
     }
    gl_FragColor=vec4(c,1.);`,
    )
  const drops = new Float32Array(1850 * 6),
    r = rand(1234)
  for (let i = 0; i < drops.length; i += 6) {
    const x = r() * 38 - 19,
      y = r() * 18,
      z = r() * 38 - 19
    drops.set([x, y, z, x - 0.043, y + 0.14 + r() * 0.21, z + 0.014], i)
  }
  const geo = new T.BufferGeometry()
  geo.setAttribute('position', new T.BufferAttribute(drops, 3))
  const rain = new T.LineSegments(
    geo,
    new T.ShaderMaterial({
      transparent: true,
      depthWrite: false,
      uniforms: { seconds, power: { value: 0 } },
      vertexShader: `uniform float seconds; varying float opacity;
   void main(){
    vec3 p=position;p.y=mod(position.y-12.*seconds,18.)-3.;
    p.x+=sin(.62*seconds)*.4-p.y*.092;
    opacity=smoothstep(2.2,3.1,length(p.xz))*clamp(1.-length(p.xz)/20.,0.,1.)*smoothstep(-2.,-.7,p.y);
    gl_Position=projectionMatrix*modelViewMatrix*vec4(p,1.);
   }`,
      fragmentShader:
        'uniform float power; varying float opacity;void main(){gl_FragColor=vec4(.85,.9,.98,.32*opacity*power);}',
    }),
  )
  // Keep each pair of vertices together when a droplet wraps.
  rain.material.vertexShader = rain.material.vertexShader
    .replace(
      'position.y-12.*seconds',
      'position.y-mod(float(gl_VertexID),2.)*.25-12.*seconds',
    )
    .replace('18.)-3.;', '18.)-3.+mod(float(gl_VertexID),2.)*.25;')
  rain.frustumCulled = false
  scene.add(rain)
  let amount = 0,
    lastTime = 0
  const fog = new T.Color()
  const update = (p, t, mode, sheltered, day, walking) => {
    const dt = Math.max(0, Math.min(0.2, t - lastTime))
    lastTime = t
    seconds.value = t
    const chosen = mode || [1, 2, 3, 2, 1, 1][Math.floor(t / 103) % 6]
    const approach = (a, b, k = 1.45) =>
      T.MathUtils.damp(a, b, mode ? k : 0.13, dt)
    cover.value = approach(
      cover.value,
      chosen === 1 ? 0 : chosen === 2 ? 0.81 : 1,
    )
    mist.value = approach(
      mist.value,
      chosen === 2 ? 1 : chosen === 3 ? 0.32 : 0,
    )
    amount = approach(amount, chosen === 3 ? 1 : 0)
    wet.value = approach(wet.value, amount, amount > wet.value ? 0.83 : 0.091)
    seaWind.value = amount
    const over = cover.value
    hemi.intensity *= 1 + over * (0.12 + 0.7 * day)
    hemi.groundColor.lerp(fog.set(0x8794a1), over * day * 0.84)
    hemi.color.lerp(fog.set(0xbad2ec), over * 0.63)
    scene.fog.color.lerp(
      fog.set(0x142132).lerp(new T.Color(0x9db2c4), day),
      over,
    )
    scene.fog.density += 0.0084 * mist.value + 0.0028 * amount
    scene.environmentIntensity *= 1 - 0.21 * over
    if (!sheltered && !walking) beam.intensity += over * 128
    rain.position.copy(p)
    rain.material.uniforms.power.value = amount * (sheltered ? 0.03 : 1)
    rain.visible = amount > 0.015 && !sheltered
    return amount
  }
  const broad = horizonSampler(profile, peaks.image.data)
  const detail = horizonSampler({angles:1536,rows:71,stride:100},ridges.image.data,625)
  update.ridgeAt=(s,angle)=>{
    const reach=T.MathUtils.smoothstep(s,13700,14000)*(1-T.MathUtils.smoothstep(s,20300,20700))
    const distant=broad(s,angle)
    return reach ? T.MathUtils.lerp(distant, detail(s-13700,angle), reach) : distant
  }
  return update
}
