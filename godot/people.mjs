// Node 24. Run from repo root with the project's fixture directory as argv[2].
import assert from 'node:assert/strict'
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { registerHooks } from 'node:module'
import { join } from 'node:path'
import { inflateSync } from 'node:zlib'
import * as T from 'three'
import { GLTFExporter } from 'three/addons/exporters/GLTFExporter.js'
import { clone } from 'three/addons/utils/SkeletonUtils.js'
import facts from '../src/data/rocketbox.json' with { type: 'json' }
import chapter from '../src/builder/malibu.json' with { type: 'json' }
import juniper from '../lab/vehicles/juniper.json' with { type: 'json' }
import { driverSeat } from '../src/cabinSystems.js'
import { limb, grasp, holdOf } from '../src/hold.js'
import { gesture } from '../src/rituals.js'
import { goods } from '../src/goods.js'
import { nearestStop } from '../src/serviceLayout.js'
import { along } from '../src/drivePath.js'
import { cafe } from '../src/terrace.js'

const dir = process.argv[2]
mkdirSync(dir, { recursive: true })
let bytes = 0
function save(file, data) {
  writeFileSync(join(dir, 'people-' + file), data)
  bytes += data.byteLength
}
const source = 'src/assets/rocketbox/'
save('LICENSE.txt', readFileSync(source + 'LICENSE.md'))

// The production loader asks Vite for URLs, and the driver asks the browser
// which character to wear. Supply those two inputs locally. Leave all clip,
// rig, wheel, and finger solves in the game modules.
globalThis.location = { search: '' }
globalThis.document = {}
globalThis.ProgressEvent = class extends Event {}
globalThis.FileReader = class {
  async readAsArrayBuffer(blob) {
    this.result = await blob.arrayBuffer()
    this.onloadend()
  }
}
globalThis.actorFiles = new Proxy(
  {},
  {
    get: (_, path) => async () => {
      const file = path.slice(path.lastIndexOf('/') + 1)
      if (file.endsWith('.webp')) return file
      return (
        'data:application/octet-stream;base64,' +
        readFileSync(source + file).toString('base64')
      )
    },
  },
)
// WebPs go to the native loader byte-for-byte, bypassing canvas conversion.
T.TextureLoader.prototype.loadAsync = async (name) =>
  Object.assign(new T.Texture(), { name })
const identity =
  'data:text/javascript,export const persona = {wearers:new Set()}'
registerHooks({
  resolve(id, context, next) {
    if (id === './identity' && context.parentURL.endsWith('/cabinBody.js'))
      return { shortCircuit: true, url: identity }
    if (id === './geometry' && context.parentURL.endsWith('/refreshments.js'))
      return {
        shortCircuit: true,
        url: 'data:text/javascript,export const paint = () => null',
      }
    return next(id === './rituals' ? './rituals.js' : id, context)
  },
  load(url, context, next) {
    const result = next(url, context)
    if (url.endsWith('/src/cast.js'))
      result.source =
        'import.meta.glob = () => globalThis.actorFiles;\n' + result.source
    return result
  },
})
const { template, applyClip, clip, presents, plant, castKeys } =
  await import('../src/cast.js')
const { cabinBody } = await import('../src/cabinBody.js')
const { persona } = await import(identity)
const { snackRack } = await import('../src/refreshments.js')
const vec = (...a) => new T.Vector3(...a)
const at = (o) => o.getWorldPosition(vec())
const playerKeys = Object.keys(facts.variants)
const sipSeconds = goods.coffee[3]
const data = {
  version: 1,
  player: facts.player,
  players: playerKeys,
  actors: {},
  crew: [],
  sipSeconds,
}
// Same pier and station frames as pier.js and coast.js. Local offsets below
// are from buildPier, landingCafe.counter and services.station, in metres.
const shop = along(
  nearestStop(chapter.stops.find((s) => s.id === 'dunes').station),
)
data.frames = {
  shop: { origin: [shop.x + 15000, 0, shop.z + 3000], yaw: shop.angle },
  deck: {
    origin: [-16281.63 + 15000, 0, -2922.66 + 3000],
    yaw: Math.atan2(107.41, 194.59),
  },
}
data.walk = { min: 9, max: 199, range: 110 }
for (const [i, { name, face, tip }] of chapter.locals.entries()) {
  const d = (i * 49 + 5) % 380,
    dir = d > 190 ? -1 : 1
  const lane = 1.36 + 0.32 * (i % 3)
  data.crew.push({
    name,
    tip,
    frame: 'deck',
    key: castKeys[((0xffebdc % 251) + face) % castKeys.length],
    position: [lane * dir, 0.019, 9 + Math.min(d, 380 - d)],
    yaw: dir > 0 ? 0 : Math.PI,
    scale: 0.95 + 0.025 * (i % 5),
    lane,
    dir,
    pace: 1.21 + 0.061 * (i % 4),
    pause: 4 + i * 0.56,
  })
}
function staff(name, frame, position, yaw, tone, face, color) {
  const key = castKeys[((tone % 251) + face + (color % 7)) % castKeys.length]
  const mask = key + '_apron.webp'
  save(mask + '.bin', readFileSync(source + mask))
  data.crew.push({
    name,
    frame,
    key,
    position,
    yaw,
    apron: mask + '.bin',
    color: '#' + color.toString(16).padStart(6, '0'),
    scale: 1.09 / 1.038,
  })
}
staff(
  chapter.terrace.staff,
  'deck',
  [cafe.x - 0.73, 0.02, cafe.z - 0.09],
  Math.PI / 2,
  0xffeccf,
  2,
  0x124941,
)
staff(
  'Moonbucks',
  'shop',
  [19.88, 0.084, 0.16],
  -Math.PI / 2,
  0xc1faff,
  0,
  0x046142,
)
data.crew.push(
  {
    name: 'Terrace guest',
    frame: 'deck',
    key: castKeys[((0xeaffd8 % 251) + 3) % castKeys.length],
    position: [7.45, 0.02, 207.88],
    yaw: -0.14,
    period: 15,
  },
  {
    name: 'Moonbucks guest',
    frame: 'shop',
    key: castKeys[(0xffe4ce % 251) % castKeys.length],
    position: [16, 0.079, 3.67],
    yaw: Math.PI - 0.24,
    period: 18,
  },
)
assert.equal(data.crew.length, new Set(data.crew.map((c) => c.name)).size)
const guests = new Set(data.crew.filter((c) => c.period).map((c) => c.key))
const figure = inflateSync(readFileSync('src/assets/figure.bin'))
const rows = JSON.parse(figure.subarray(12, 12 + figure.readUInt32LE(0)))
const height = (name) => rows.find((r) => r[0] === name)[6] * 1.038
const hip = height('Hips')
const seat = hip - height('LeftUpLeg') + 0.43 + 0.077 - 0.008

function drink() {
  const cup = snackRack(new T.Group()).coffee
  cup.name = 'Coffee'
  cup.visible = true
  cup.children[1].material.color.set(0x065640)
  delete cup.userData.tab
  return cup
}

// Record local transforms on the original skeleton, including the fitted
// wrist offsets in the car. The cup is a sibling in actor space.
function capture(name, model, cup, frames, duration, sample) {
  const channels = []
  model.traverse((o) => {
    if (!o.isBone) return
    channels.push([o, 'quaternion', []])
    if (/^Bip01$|_(Forearm|Hand)$/.test(o.name))
      channels.push([o, 'position', []])
  })
  if (cup) channels.push([cup, 'position', []], [cup, 'quaternion', []])
  const times = []
  for (let i = 0; i < frames; i++) {
    const t = i / (frames - 1)
    sample(t)
    times.push(t * duration)
    for (const [o, kind, values] of channels) {
      const v = o[kind]
      if (kind === 'quaternion') {
        v.normalize()
        const j = values.length - 4
        if (
          j >= 0 &&
          v.x * values[j] +
            v.y * values[j + 1] +
            v.z * values[j + 2] +
            v.w * values[j + 3] <
            0
        ) {
          values.push(-v.x, -v.y, -v.z, -v.w)
          continue
        }
      }
      values.push(...v.toArray())
    }
  }
  const tracks = channels.map(([o, kind, values]) => {
    assert(values.every(Number.isFinite), name + ' ' + o.name)
    const Track =
      kind === 'position' ? T.VectorKeyframeTrack : T.QuaternionKeyframeTrack
    return new Track(o.name + '.' + kind, times, values).optimize()
  })
  return new T.AnimationClip(name, duration, tracks)
}

async function driving(key, cup) {
  const parent = new T.Group(),
    wheel = new T.Group()
  wheel.position.fromArray(juniper.wheel.center)
  wheel.rotation.x = juniper.wheel.tilt
  persona.key = key
  const driver = cabinBody(parent, wheel, juniper.wheel)
  for (let i = 0; i < 100 && !driver.ready; i++)
    await new Promise((resolve) => setTimeout(resolve, 10))
  assert(driver.ready, 'Cabin failed for ' + key)
  const body = parent.children[0],
    model = body.children[0]
  const feet = [vec(-0.539, 0.32, -0.47), vec(-0.251, 0.32, -0.47)]
  const root = model.getObjectByName('Bip01')
  let miss = 0
  function pose(turn, sip) {
    driver.seat(
      vec(...driverSeat.eye),
      0,
      0,
      false,
      feet,
      false,
      turn * 0.24,
      turn * 0.16,
    )
    for (const side of ['L', 'R']) {
      const angle = turn + (side === 'L' ? Math.PI - 0.273 : 0.273)
      const got = driver.wheel(side, angle, 1, 0)
      miss = Math.max(miss, got.miss.length())
    }
    const { held, contact, tipped } = gesture({ kind: 'coffee', pct: sip })
    cup.rotation.set(0.8 * contact + 0.36 * tipped, 0, 0)
    cup.position.set(-0.252 * held, 0.793 + 0.289 * held, -0.204 - 0.06 * held)
    if (held) {
      const mouth = driver.mouth(vec())
      cup.position.lerp(
        mouth.clone().sub(vec(0, 0.09, 0.026).applyQuaternion(cup.quaternion)),
        contact,
      )
      cup.position.z -= 0.061 * Math.sin(Math.PI * contact)
      driver.take('R', 'prop', holdOf(cup), held, 0, mouth)
    }
    // Runtime applies the half-turn to the entire actor at the car origin.
    root.position.add(
      body.position.clone().applyQuaternion(body.quaternion.clone().invert()),
    )
    cup.position.applyQuaternion(body.quaternion.clone().invert())
    cup.quaternion.premultiply(body.quaternion.clone().invert())
  }
  const result = [
    capture('Drive', model, cup, 31, 1, (t) => pose((t - 0.5) * 1.5, 0)),
    capture('DriveSip', model, cup, 61, sipSeconds, (t) => pose(0, t)),
  ]
  console.log(key, 'max steering target error (m)', miss)
  assert(miss < 0.02)
  return result
}

async function exportActor(key) {
  const isPlayer = playerKeys.includes(key)
  const model = clone(await template(key))
  const bones = {}
  let body
  model.traverse((o) => {
    if (o.isBone) bones[o.name] = o
    if (o.isSkinnedMesh && o.material.name.endsWith('_body')) body = o
  })
  const root = bones.Bip01
  const ankle = at(bones.Bip01_L_Foot).y
  // A crossed or tilted shoe can penetrate the deck even with the ankle
  // at bind height. Sample both soles in the actual captured seated pose.
  const shoes = { L: [], R: [] },
    point = vec()
  model.updateMatrixWorld(true)
  const vertex = (i) =>
    body.getVertexPosition(i, point).applyMatrix4(body.matrixWorld)
  for (let i = 0; i < body.geometry.attributes.position.count; i++) {
    const p = vertex(i)
    if (p.y < ankle) shoes[p.x > 0 ? 'L' : 'R'].push(i)
  }
  assert(shoes.L.length && shoes.R.length)
  const scale = hip / at(bones.Bip01_Pelvis).y
  const arm = limb(model, bones, 'R')
  const carry = at(arm.upper).y - arm.a - 0.05 * arm.size
  const cup = isPlayer || guests.has(key) ? drink() : null
  if (cup) model.add(cup)
  const info = (data.actors[key] = { scale, stride: {}, materials: {} })
  const animations = []
  for (const kind of isPlayer
    ? ['Idle', 'Walk', 'Run', 'Sit']
    : cup
      ? ['Idle', 'Walk', 'Sit']
      : ['Idle', 'Walk']) {
    const motion = await clip(presents(key) + '_' + kind.toLowerCase())
    if (motion.travel) info.stride[kind] = motion.travel * scale
    const sit = kind === 'Sit'
    function sample(t, holding, pct = 0) {
      applyClip(model, motion, t)
      if (sit) {
        root.position.add(vec(0, seat / scale, 0).sub(at(bones.Bip01_Pelvis)))
        for (const side of ['L', 'R']) {
          const part = (name) => bones['Bip01_' + side + '_' + name]
          const floor = (y) =>
            plant(model, part('Thigh'), part('Calf'), part('Foot'), y)
          floor(ankle)
          const bottom = Math.min(...shoes[side].map((i) => vertex(i).y))
          if (bottom < 0) floor(at(part('Foot')).y - bottom)
        }
      }
      if (!holding) return
      const { held, contact, tipped } = gesture({ kind: 'coffee', pct })
      cup.rotation.set(-0.73 * contact - 0.43 * tipped, 0, 0.08 * (1 - contact))
      cup.position.set(
        -0.16 - 0.082 * sit + (0.034 + 0.082 * sit) * held,
        carry - 0.29 * sit + held * (0.089 - 0.03 * sit),
        0.265 - 0.04 * sit + (0.081 + 0.04 * sit) * held,
      )
      const mouth = at(bones.Bip01_MUpperLip).lerp(
        at(bones.Bip01_MBottomLip),
        0.5,
      )
      cup.position.lerp(
        mouth.clone().sub(vec(0, 0.09, -0.026).applyQuaternion(cup.quaternion)),
        contact,
      )
      cup.position.z += 0.051 * Math.sin(Math.PI * contact)
      const got = grasp(arm, { ...holdOf(cup), mouth, sip: contact }, 1, 0)
      cup.position.add(got.miss)
    }
    animations.push(
      capture(kind, model, null, motion.frames, motion.duration, (t) =>
        sample(t, false),
      ),
    )
    if (!cup || (!isPlayer && !sit)) continue
    animations.push(
      capture(kind + 'Cup', model, cup, motion.frames, motion.duration, (t) =>
        sample(t, true),
      ),
    )
    if (kind === 'Idle' || sit)
      animations.push(
        capture(kind + 'Sip', model, cup, 61, sipSeconds, (t) =>
          sample((t * sipSeconds) / motion.duration, true, t),
        ),
      )
  }
  if (isPlayer) animations.push(...(await driving(key, cup)))
  applyClip(model, await clip(presents(key) + '_idle'), 0)
  model.updateMatrixWorld(true)
  model.traverse((o) => {
    if (!o.isSkinnedMesh) return
    const m = o.material.clone()
    const part = m.name.split('_').at(-1)
    const maps = (info.materials[part] = {})
    for (const field of ['map', 'normalMap']) {
      if (!m[field]) continue
      const file = m[field].name
      save(file + '.bin', readFileSync(source + file))
      maps[field] = file + '.bin'
      m[field] = null
    }
    o.material = m
    o.geometry.deleteAttribute('color')
  })
  assert.deepEqual(Object.keys(info.materials).sort(), [
    'body',
    'head',
    'opacity',
  ])
  const glb = await new GLTFExporter().parseAsync(model, {
    binary: true,
    animations,
  })
  save(key + '.bin', new Uint8Array(glb))
  console.log(key, glb.byteLength, 'bytes', animations.length, 'animations')
}

for (const key of new Set([...playerKeys, ...data.crew.map((c) => c.key)]))
  await exportActor(key)
save('cast.json', Buffer.from(JSON.stringify(data)))
console.log('People bytes', bytes)
