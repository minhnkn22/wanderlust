import { regulars, dressLocal } from './regulars'
import { openNow } from './localLife'
import { diningRoom } from './tableService'
import { serviceTray } from './handoff'
import { crowdDetail } from './crowdDetail'
import { walker } from './walker'
import { phaseRate } from './gait'
import * as T from 'three'
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js'
import { rand } from './geometry'

// Build a jointed figure from shared, single-material body sections.
const material = new T.MeshStandardMaterial({
  vertexColors: true,
  roughness: 0.84,
})
const sections = new Map()
const palettes = [0x24716e, 0xe85f35, 0x293652, 0xe3a046, 0x8b4564, 0x36698b]
function part(id, draw) {
  if (!sections.has(id)) {
    const pieces = []
    function oval(color, x, y, z, w, h, d, rx = 0, ry = 0, rz = 0) {
      const g = new T.SphereGeometry(
        1,
        id.startsWith('head') ? 9 : 7,
        id.startsWith('head') ? 7 : 5,
      )
      g.scale(w, h, d)
      g.rotateX(rx)
      g.rotateY(ry)
      g.rotateZ(rz)
      g.translate(x, y, z)
      const arr = new Float32Array(g.attributes.position.count * 3),
        c = new T.Color(color)
      for (let i = 0; i < arr.length; i += 3) c.toArray(arr, i)
      g.setAttribute('color', new T.BufferAttribute(arr, 3))
      pieces.push(g)
    }
    draw(oval)
    sections.set(id, mergeGeometries(pieces))
  }
  sections.get(id).userData.shared = true
  const mesh = new T.Mesh(sections.get(id), material)
  mesh.castShadow = mesh.receiveShadow = true
  return mesh
}
export function person(index, staff) {
  const root = new T.Group()
  const skin = [0xca8d62, 0xa06543, 0xe4ad89, 0x70402b, 0xe3a576, 0xb8744c][
    index
  ]
  const hair = [0x422820, 0x231d17, 0x673a25, 0x211c19, 0xba7a45, 0x372020][
    index
  ]
  const shirt = palettes[index],
    dark = 0x212133
  const torso = part('torso' + index + staff, (oval) => {
    oval(dark, 0, 0.87, 0, 0.183, 0.159, 0.133)
    oval(shirt, 0, 1.15, 0, 0.207, 0.354, 0.144)
    oval(shirt, 0, 1.345, 0, 0.262, 0.126, 0.138)
    oval(skin, 0, 1.468, 0, 0.069, 0.135, 0.075)
    if (staff) {
      oval(
        index === 2 ? 0x293652 : 0x31383a,
        0,
        1.122,
        0.08,
        0.197,
        0.276,
        0.09,
      )
      for (let s of [-1, 1])
        oval(
          dark,
          s * 0.118,
          1.36,
          0.098,
          0.021,
          0.128,
          0.021,
          -0.36,
          0,
          0.12 * s,
        )
      oval(0xfbd592, 0.091, 1.31, 0.158, 0.051, 0.019, 0.009)
    }
  })
  const head = part('head' + index, (oval) => {
    oval(skin, 0, 0, 0, 0.119, 0.157, 0.125)
    oval(skin, 0, -0.048, 0.029, 0.107, 0.116, 0.103)
    oval(hair, 0, 0.073, -0.024, 0.133, 0.113, 0.145)
    oval(hair, -0.052, 0.095, 0.072, 0.088, 0.05, 0.058, 0, 0.12, 0.27)
    oval(hair, 0.061, 0.117, 0.055, 0.073, 0.039, 0.083, 0, 0, -0.38)
    if (index % 2 === 0) {
      oval(hair, 0, 0.126, -0.122, 0.098, 0.088, 0.096)
      oval(hair, 0, -0.018, -0.092, 0.124, 0.162, 0.086)
    }
    for (let s of [-1, 1]) {
      oval(skin, s * 0.117, -0.015, -0.009, 0.022, 0.036, 0.019)
      oval(hair, s * 0.112, 0.035, -0.005, 0.019, 0.07, 0.068)
      oval(0xfde8cf, s * 0.046, 0.001, 0.119, 0.022, 0.009, 0.009, 0, s * 0.23)
      oval(0x342127, s * 0.045, 0.001, 0.128, 0.0084, 0.0086, 0.004)
      oval(0xffffff, s * 0.048, 0.004, 0.132, 0.0027, 0.0027, 0.002)
      oval(
        hair,
        s * 0.046,
        0.024,
        0.116,
        0.027,
        0.005,
        0.006,
        0,
        s * 0.22,
        -s * 0.095,
      )
      oval(
        0x9a473d,
        0.014 * s,
        -0.085,
        0.125,
        0.019,
        0.005,
        0.005,
        0,
        0.15 * s,
        s * 0.14,
      )
      if (index === 0)
        oval(0xffc259, 0.124 * s, -0.054, 0.005, 0.01, 0.016, 0.008)
    }
    oval(skin, 0, -0.035, 0.128, 0.017, 0.031, 0.017)
    oval(skin, 0, -0.051, 0.137, 0.018, 0.012, 0.014)
  })
  head.position.y = 1.605
  root.add(head, torso)
  const arms = [],
    legs = []
  for (let s of [-1, 1]) {
    const arm = part('arm' + index, (oval) => {
      oval(shirt, 0, -0.081, 0, 0.082, 0.173, 0.086)
      oval(skin, 0, -0.291, 0, 0.061, 0.132, 0.061)
      oval(skin, 0, -0.467, 0.022, 0.049, 0.158, 0.052, -0.18)
      oval(skin, 0, -0.604, 0.047, 0.046, 0.069, 0.039)
    })
    arm.position.set(0.222 * s, 1.36, 0)
    arm.rotation.z = 0.06 * s
    root.add(arm)
    arms.push(arm)
    if (!staff) {
      const leg = part('leg', (oval) => {
        oval(0x2a3a4b, 0, -0.192, 0, 0.09, 0.252, 0.105)
        oval(0x29384b, 0, -0.574, -0.01, 0.068, 0.235, 0.075)
        oval(0xeee7d9, 0, -0.792, 0.041, 0.075, 0.059, 0.147)
      })
      leg.position.set(0.098 * s, 0.854, 0)
      legs.push(leg)
      root.add(leg)
    }
  }
  return { root, head, arms, legs }
}

// Schedule movement independently of the active camera. Only skin a
// pedestrian near the player. Walking phase is measured in metres.
export function residents(group, plan) {
  const locals = regulars(group, plan)
  const serveTable = diningRoom(group)
  const r = rand(plan.seed + 5472),
    street = plan.street
  const staff = plan.businesses
    .filter((v) => v.architecture !== 'guest-room')
    .map((v) => {
      const actor = walker(
        0xffead7,
        v.accent,
        false,
        (v.seed >>> 7) % 4,
        v.staff,
      )
      actor.root.position.set(v.clerk.x, plan.shell.floor + (plan.grade?.height(v.x,v.z) ?? 0), v.clerk.z)
      actor.venue = v
      actor.side = v.retail || v.turn === 2 ? 1 : -1
      actor.root.rotation.y = (actor.side * Math.PI) / 2
      group.add(actor.root)
      actor.serve = serviceTray(group, actor, v)
      actor.detail = crowdDetail(actor)
      return actor
    })
  const people = []
  const tones = [0x98c9c6, 0xffd4a2, 0xedb6bb, 0xafc4fa, 0xf6efce, 0xc4d488]
  for (const path of street?.paths || []) {
    const n = Math.min(5, Math.max(2, Math.floor((path.end - path.start) / 10)))
    for (let i = 0; i < n; i++) {
      const index = people.length
      const coat = index % 2 === 1
      const face = (plan.seed + index) % 4
      const actor = walker(
        tones[(index + plan.seed) % tones.length],
        null,
        false,
        coat ? face : null,
        '',
        plan.region.presents?.[
          plan.region.names[index % plan.region.names.length]
        ],
      )
      const cloth = actor.skin.material
      const tint = [0x343a50, 0x7b694e, 0x435363, 0x475344, 0x724240, 0x95805b][
        index % 6
      ]
      cloth.onBeforeCompile = (s) => {
        s.uniforms.dyed = { value: new T.Color(tint) }
        s.fragmentShader =
          'uniform vec3 dyed;\n' +
          s.fragmentShader.replace(
            '#include <color_fragment>',
            `
         float blend=smoothstep(.08,.22,diffuseColor.r-diffuseColor.b)*smoothstep(.08,.19,diffuseColor.g-diffuseColor.b);
         diffuseColor.rgb=mix(diffuseColor.rgb,dyed*(.38+.88*diffuseColor.r),blend);
         #include <color_fragment>`,
          )
      }
      if (coat) {
        dressLocal(actor, face, tint, tones[(index + 2) % 6])
        actor.bones.Head.getObjectByName('Driver').userData.cut((index + 1) % 3)
      }
      const scale = 0.94 + r() * 0.15
      actor.root.scale.setScalar(scale)
      group.add(actor.root)
      const z = path.start + ((i + 0.43) * (path.end - path.start)) / n
      people.push({
        ...actor,
        detail: crowdDetail(actor),
        name: plan.region.names[index % plan.region.names.length],
        z,
        scale,
        path,
        pace: 1.08 + r() * 0.52,
        phase: i,
        direction: i % 2 ? -1 : 1,
        speed: 0,
        wait: 0,
      })
    }
  }
  return (
    p,
    t,
    dt,
    walk,
    economy = false,
    action = null,
    seat,
    dishes = [],
    hour = 12,
  ) => {
    serveTable(t, dt, action, seat, dishes)
    let contact = null,
      best = 2.65
    for (const [i, a] of staff.entries()) {
      const pos = a.root.position
      const gap = Math.hypot(p.x - pos.x, p.z - pos.z)
      a.root.visible =
        gap < (economy ? 14 : 24) &&
        (openNow(a.venue, hour) ||
          action?.venue === a.venue.uid ||
          action?.delivery?.table?.uid === a.venue.uid)
      if (!a.root.visible) {
        a.serve(null)
        continue
      }
      a.detail(gap, economy)
      const clock = t + i * 1.73
      a.pose(clock, 0, 0)
      // Acknowledge an approaching customer once, then settle into eye contact.
      const engaged =
        walk && gap < (a.engaged ? 3.5 : 2.95) && (p.x - pos.x) * a.side > 0
      if (engaged && !a.engaged) a.greet = t
      a.engaged = engaged
      const turn = engaged
        ? T.MathUtils.clamp(
            Math.atan2((pos.z - p.z) * a.side, (p.x - pos.x) * a.side),
            -0.68,
            0.68,
          )
        : 0.21 * Math.sin(clock * 0.7)
      a.look = T.MathUtils.damp(a.look ?? 0, turn, 7, dt)
      a.bones.Head.rotation.y += a.look * 0.78
      a.bones.Spine2.rotation.y += a.look * 0.22
      const phase = T.MathUtils.clamp((t - a.greet) / 0.64, 0, 1)
      a.bones.Head.rotation.x += engaged
        ? 0.115 * Math.sin(phase * Math.PI) ** 2
        : 0.13 + 0.06 * Math.sin(clock * 1.3)
      a.smile = T.MathUtils.damp(
        a.smile ?? 0,
        engaged ? 0.64 + 0.34 * Math.exp(-(t - a.greet) * 1.5) : 0,
        5,
        dt,
      )
      a.bones.Head.getObjectByName('Driver').userData.smile.value = a.smile
      a.serve(action)
    }
    for (const a of people) {
      const { path, root } = a
      a.lateral = T.MathUtils.damp(
        a.lateral ?? a.direction,
        a.direction,
        2.6,
        dt,
      )
      const pt = street.path(a.z, a.lateral)
      const gap = Math.hypot(p.x - pt.x, p.z - a.z)
      const close = walk && gap < 2.48
      const left = a.direction > 0 ? path.end - a.z : a.z - path.start
      if (left < 0.85 && !a.wait) a.wait = t + 1.32 + r() * 1.62
      if (a.wait && t > a.wait && !close) {
        a.direction *= -1
        a.wait = 0
      }
      a.speed = T.MathUtils.damp(a.speed, a.wait || close ? 0 : a.pace, 9, dt)
      const before = a.z
      a.z = T.MathUtils.clamp(
        before + dt * a.speed * a.direction,
        path.start + 0.32,
        path.end - 0.32,
      )
      a.phase += (Math.abs(a.z - before) * phaseRate(0)) / a.scale
      root.visible = gap < (economy ? 19 : 42)
      if (!root.visible) continue
      a.detail(gap, economy)
      const here = street.path(a.z, a.lateral)
      const next = street.path(a.z + 0.16 * a.direction, a.lateral)
      const angle = close
        ? Math.atan2(p.x - here.x, p.z - a.z)
        : Math.atan2(next.x - here.x, next.z - a.z)
      const d = angle - root.rotation.y
      root.rotation.y +=
        Math.atan2(Math.sin(d), Math.cos(d)) * (1 - Math.exp(-dt * 7))
      root.position.set(here.x, here.y + 0.014, a.z)
      a.pose(
        t + a.phase * 0.08,
        a.phase,
        Math.min(1, a.speed / 1.1),
        0,
        null,
        null,
        false,
        0,
        0,
        0,
        dt,
      )
      if (walk && gap < best) {
        best = gap
        contact = a
      }
    }
    return locals(p, t, dt, walk, economy, seat, hour) || contact
  }
}
