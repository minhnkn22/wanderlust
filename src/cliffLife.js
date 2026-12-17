// Scene-local water users. Origin, road and sound are supplied by the
// active site. Only the two nearest hull reflections need world axes.
import * as T from 'three'
import { sloop } from './headlands.js'
import { dolphin } from './marineLife.js'
import { longboard } from './shoreGear.js'
import { walker } from './walker.js'
import { crowdDetail } from './crowdDetail.js'
import { gulls } from './effects.js'
import { seaWind } from './weather.js'
import { offshore, surferPose, podPose, seaY } from './cliffMotion.js'

// Tailor the existing crowd rig in bind space. The upper panel and cuffs
// use the rider's colour. Preserve the original face, head and hands.
export function wetsuit(skin) {
  skin.material.roughness = 0.39
  skin.material.onBeforeCompile = (shader) => {
    shader.vertexShader =
      'varying vec3 suitPoint;\n' +
      shader.vertexShader.replace(
        '#include <begin_vertex>',
        `#include <begin_vertex>
       suitPoint=position;
       if (position.y>1.32) {
         float tie=smoothstep(.088,.186,abs(position.x));
         transformed.x=mix(position.x,sign(position.x)*.081,tie);
         transformed.z-=.054*tie;
         transformed.y=mix(position.y,1.48,tie*.46);
       } else if (position.y<.74) {
         float cuff=1.-smoothstep(.26,.74,position.y);
         float mid=sign(position.x)*.105;
         float size=1.+1.23*(1.-smoothstep(.184,.252,position.y));
         float calf=mix(1.,.475*size,cuff);
         transformed.x=mid+(position.x-mid)*calf;
         transformed.z*=mix(calf,.83,1.-smoothstep(.078,.15,position.y));
       } else {
         transformed.x*=1.+.34*(1.-smoothstep(.0,.16,abs(position.y-1.09)));
         float sleeve=smoothstep(.115,.26,abs(position.x))*(1.-smoothstep(.45,.593,abs(position.x)));
         transformed.y=1.27+(position.y-1.27)*(1.+.35*sleeve);
         transformed.z*=1.+.35*sleeve;
       }`,
      )
    shader.fragmentShader =
      'varying vec3 suitPoint;\n' +
      shader.fragmentShader.replace(
        '#include <map_fragment>',
        `
      vec3 trim=diffuseColor.rgb;
      diffuseColor.rgb=vec3(1.);
      #include <map_fragment>
      float seam=suitPoint.y+.21*abs(suitPoint.x);
      if(suitPoint.y<1.315 && abs(suitPoint.x)<.566){
        float panel=smoothstep(1.13,1.16,seam);
        vec3 rubber=mix(vec3(.019,.024,.031),trim,panel*.87);
        diffuseColor.rgb=rubber+vec3(.18)*(1.-smoothstep(.0,.009,abs(seam-1.138)));
      }`,
      )
  }
}
function boards(root, low) {
  const board = longboard(new T.Group(), 12)
  board.castShadow = false
  return [0x435576, 0x386257, 0x996247, 0x55637a]
    .slice(0, low ? 2 : 4)
    .map((color, i) => {
      const actor = walker(color)
      const { root: g, skin, bones } = actor
      // The land rig's two sneaker contact shadows would float above the sea.
      for (const a of g.children) if (a !== skin) a.visible = false
      skin.castShadow = false
      wetsuit(skin)
      const fore = new T.Vector3(),
        axis = new T.Vector3()
      skin.scale.setScalar(1.07 + 0.023 * i)
      const detail = crowdDetail(actor)
      const plank = board.clone()
      plank.material = board.material.clone()
      plank.material.color.setHex([0xffeeb2, 0xffdfde, 0xffa750, 0xcefbfc][i])
      g.add(plank)
      g.name = 'Lineup ' + (i + 1)
      root.add(g)
      return (p, t) => {
        detail(100, true)
        const a = p.ride,
          b = 1 - a
        g.position.set(p.x, p.y, p.z)
        g.rotation.set(p.pitch, p.angle, p.bank, 'YXZ')
        // Rise from the stomach into the same sideways, bent-knee stance
        // as shoreGear. The hips stay low while pulling over a wave.
        const pump = Math.sin(t * 2.07 + i)
        const coil = 1.018 - 0.125 * pump
        const hip = bones.Hips
        hip.position.y = 0.18 * b + (0.923 + 0.025 * pump) * a
        hip.position.z = 0.038 * b
        hip.rotation.set(1.47 * b + 0.18 * a, 1.26 * a, 0.025 * pump * a, 'YXZ')
        bones.Spine1.rotation.set(-0.19 * b, -0.65 * a, 0)
        bones.Neck.rotation.set(-0.73 * b, -0.53 * a, 0)
        for (const dir of [1, -1]) {
          const side = dir > 0 ? 'Left' : 'Right'
          const stroke = t * 3.3 + i * 0.7 + (dir * Math.PI) / 2
          bones[side + 'UpLeg'].rotation.set(
            -a * (0.18 + 0.57 * coil),
            0,
            0.271 * a * dir,
          )
          bones[side + 'Leg'].rotation.x = coil * a + 0.09 * b
          bones[side + 'Foot'].rotation.set(
            -0.43 * coil * a + 0.86 * b,
            0,
            -dir * 0.31 * a,
          )
          // Blend the target rather than scaling the stroke angle. Long
          // sessions must never wind up turns as a rider pops to their feet.
          fore
            .set(
              dir * (0.45 * b + 0.85 * a),
              b * Math.cos(stroke) - a * (0.21 + dir * 0.14 * pump),
              b * Math.sin(stroke) + 0.22 * a,
            )
            .normalize()
          bones[side + 'Arm'].quaternion.setFromUnitVectors(
            axis.set(dir, 0, 0),
            fore,
          )
          bones[side + 'ForeArm'].rotation.set(
            0,
            -dir * (0.41 * a + 0.3 * b * (1 + Math.sin(stroke))),
            0,
          )
        }
      }
    })
}

function pod(root, low) {
  const model = dolphin()
  const spray = new T.Mesh(
    new T.RingGeometry(0.84, 1, 23),
    new T.MeshBasicMaterial({
      color: 0xd0eeee,
      transparent: true,
      opacity: 0.62,
      side: T.DoubleSide,
      depthWrite: false,
    }),
  )
  spray.rotation.x = -Math.PI / 2
  return Array.from({ length: low ? 2 : 3 }, () => {
    const body = model.clone(),
      circle = spray.clone()
    root.add(body, circle)
    return (p, y) => {
      body.visible = p.lift > -0.5
      body.position.set(p.x, y + p.lift, p.z)
      body.rotation.set(p.pitch, p.angle, 0.108, 'YXZ')
      circle.visible = p.arc > 0.407 && p.arc < 0.67
      if (circle.visible) {
        // Leave the disturbance behind at the point of re-entry.
        const age = (p.arc - 0.407) / 0.186
        const back = 2.8 * age
        circle.position.set(
          p.x - back * Math.sin(p.angle),
          y + 0.063,
          p.z - back * Math.cos(p.angle),
        )
        circle.scale.setScalar(0.3 + age * 0.96)
      }
    }
  })
}

function sailboats(root, site, locations, low) {
  const model = sloop(new T.Group())
  const fleet = locations.map(({ x, z, angle, scale }, i) => {
    const boat = model.clone()
    boat.position.set(x, -0.32, z)
    boat.scale.setScalar(scale)
    boat.rotation.order = 'YXZ'
    root.add(boat)
    const reflection = {
      position: new T.Vector3(x + site.anchor.x, 0, z + site.anchor.z),
      scale: boat.scale,
      rotation: boat.rotation,
    }
    return { boat, x, z, angle, phase: 2.36 * i, reflection }
  })
  const nearby = (root.userData.boats = [])
  return (x, z, t) => {
    nearby.length = 0
    for (const p of fleet) {
      const { boat: b, angle, phase } = p
      p.distance = Math.hypot(x - p.x, z - p.z)
      b.visible = p.distance < (low ? 514 : 850)
      if (!b.visible) continue
      const a = angle + 0.12 * Math.sin(t * 0.1 + phase)
      b.rotation.set(
        0.05 * Math.sin(t * 0.94 + phase),
        a,
        0.035 * Math.cos(t * 1.11 + phase),
        'YXZ',
      )
      b.position.y = seaY(site, p.x, p.z, t, seaWind.value) - 0.035
      if (p.distance < 284) {
        p.reflection.distance = p.distance
        nearby.push(p.reflection)
      }
    }
    nearby.sort((a, b) => a.distance - b.distance)
    if (nearby.length > 2) nearby.length = 2
  }
}

export function cliffLife(root, site, low, spec = offshore(site)) {
  const side = site.seaSide ?? -1
  const riders = new T.Group(),
    mammals = new T.Group(),
    birds = new T.Group()
  root.add(riders, mammals, birds)
  const sail = sailboats(root, site, spec.moorings, low)
  const animals = pod(mammals, low)
  const updrafts = low
    ? null
    : gulls(birds, 0, (d, u) => {
        if (d < 0 || d > site.length) return null
        const p = site.at(d, side * (10.4 + (u - 18) * 0.95))
        const q = site.shore(p.x, p.z)
        if (
          q < 0.9 ||
          q > (spec.perchDepth ?? Infinity) ||
          spec.obstructed?.(site, p.x, p.z, 2.1)
        )
          return null
        return p
      })
  let actors, previous
  return (x, z, t, night = 0) => {
    const dt = Math.min(0.1, Math.max(0, t - (previous ?? t)))
    previous = t
    sail(x, z, t)
    const visible = night < 0.93
    const swell =
      visible &&
      spec.breaks.find(([u, v]) => Math.hypot(x - u, z - v) < (low ? 251 : 340))
    riders.visible = !!swell
    if (swell) {
      actors ??= boards(riders, low)
      actors.forEach((move, i) =>
        move(surferPose(site, swell, t, i, seaWind.value), t),
      )
    }
    const origin =
      visible && spec.pods.find((p) => Math.hypot(p.x - x, p.z - z) < 241)
    mammals.visible = !!origin
    if (origin) {
      animals.forEach((move, i) => {
        const p = podPose(origin, i, t)
        move(p, seaY(site, p.x, p.z, t, seaWind.value))
      })
    }
    const here = visible && updrafts && site.roadAt(x, z)
    birds.visible = !!here && here.dist < 184
    if (birds.visible)
      updrafts(
        { x, z, s: here.d },
        t,
        dt,
        false,
        site.terrainHeight ?? site.ground,
      )
  }
}
