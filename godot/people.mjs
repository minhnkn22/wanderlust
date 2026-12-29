// Node 24. Run from repo root with the project's fixture directory as argv[2].
import { out } from './highway.mjs'
import assert from 'node:assert/strict'
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { registerHooks } from 'node:module'
import { join } from 'node:path'
import { inflateSync } from 'node:zlib'
import * as T from 'three'
import { GLTFExporter } from 'three/addons/exporters/GLTFExporter.js'
import { clone } from 'three/addons/utils/SkeletonUtils.js'
import { boarding, transfer } from './boarding.mjs'
import recipe from './people/maps.json' with { type: 'json' }
import facts from '../src/data/rocketbox.json' with { type: 'json' }
import chapter from '../src/builder/malibu.json' with { type: 'json' }
import car from './vehicles/model_y/sheet.json' with { type: 'json' }
import { driverSeat } from '../src/cabinSystems.js'
import { limb, grasp, holdOf, reading, release } from '../src/hold.js'
import { ease, gesture, pulse } from '../src/rituals.js'
import { goods } from '../src/goods.js'
import { nearestStop } from '../src/serviceLayout.js'
import { along } from '../src/drivePath.js'
import { cafe } from '../src/terrace.js'

// The car built from photographs: its own wheel, pedals, sill and cup holder.
const steer = car.parts.steer
const { sill, feet: pedals, cup: holder } = car.cabin.rests

const dir = process.argv[2]
mkdirSync(dir, { recursive: true })
// Where the arms' own clips go besides, for Atum World's
// tools/people/gestures.py. Nothing else changes with it.
const apart = process.argv[3]
if (apart) mkdirSync(apart, { recursive: true })
// Quick rebuild of just the two players' arms. Never overwrite a full cast
// or a base animation when producing the optional gesture library.
const armsOnly = process.argv[4] === '--arms-only'
if (armsOnly) assert(apart)
let bytes = 0
function save(file, data) {
  if (armsOnly) return
  writeFileSync(join(dir, 'people-' + file), data)
  bytes += data.byteLength
}
save('boarding.json', Buffer.from(JSON.stringify(boarding)))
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
const {
  template,
  applyClip,
  clip,
  presents,
  plant,
  turn,
  reach: plantAt,
  castKeys,
} = await import('../src/cast.js')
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
  // As far inland as highway.mjs moves the forecourt.
  shop: { origin: [shop.x + 15000 + Math.cos(shop.angle) * out, 0, shop.z + 3000 - Math.sin(shop.angle) * out], yaw: shop.angle },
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
  const worker = {
    name,
    frame,
    key,
    position,
    yaw,
    apron: mask + '.bin',
    color: '#' + color.toString(16).padStart(6, '0'),
    scale: 1.09 / 1.038,
  }
  data.crew.push(worker)
  return worker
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
const server = staff(
  'Moonbucks',
  'shop',
  [19.75, 0.084, 0.16],
  -Math.PI / 2,
  0xc1faff,
  0,
  0x046142,
)
server.serve = true
// services.js: the slab spans X 18.44–19.48, top Y 1.18. Leave the
// terminal (+Z) and stacked cups (-Z) clear. Both grips meet here.
const slab = { front: 18.44, back: 19.48, top: 1.18 }
const counter = {
  position: [18.075, 0.066, -0.21],
  yaw: Math.PI / 2,
  serve: 1.2,
  pickup: 0.8,
  settled: 0.7,
  rest: [18.895, slab.top + 0.076, -0.02],
  eye: [17.22, 1.78, 1.46],
}
save('counter.json', Buffer.from(JSON.stringify(counter)))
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
  if (cup)
    channels.push(
      [cup, 'position', []],
      [cup, 'quaternion', []],
      [cup, 'scale', []],
    )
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
      kind === 'quaternion' ? T.QuaternionKeyframeTrack : T.VectorKeyframeTrack
    return new Track(o.name + '.' + kind, times, values).optimize()
  })
  return new T.AnimationClip(name, duration, tracks)
}

const WAVES = 7,
  TURNS = 7

// A single rigid grip, from the real palm and finger lengths, from reaching
// open to closing on the object. Store the object's frame in the wrist.
// The game fits the elbow to the live shoulder, holder and lips every frame.
async function grips(key) {
  const model = clone(await template(key))
  const bones = {}
  model.traverse((o) => {
    if (o.isBone) bones[o.name] = o
  })
  const arm = limb(model, bones, 'R')
  const scale = hip / at(bones.Bip01_Pelvis).y
  const idle = await clip(presents(key) + '_idle')
  const rack = snackRack(new T.Group())
  // The cabin's actors are at natural scale. At the table and on foot
  // they have a fitted height, while the things in their hands stay the
  // same size. Solve again with the right radius in each skeleton's units.
  return [1, scale].flatMap((size) => [rack.coffee, rack.meal].map((prop, i) => {
    const name = (i ? 'TakeMeal' : 'TakeCup') + (size === 1 ? '' : 'Scaled')
    let grip
    const animation = capture(name, model, null, 2, 1, (closed) => {
      applyClip(model, idle, 0)
      // In this bake the actor faces +Z. The drinking opening and the bite
      // on the bun face back towards the wearer. Keep fingers off the plate.
      prop.position.set(-0.145, at(arm.upper).y - arm.a * 0.8, 0.32)
      prop.rotation.set(0, Math.PI, 0)
      const target = holdOf(prop, { scale: 1 / size, at: i ? 0.009 : prop.userData.hold.at })
      const got = grasp(arm, { ...target, closure: closed })
      assert(got.miss.length() < 0.002)
      const inverse = arm.hand.getWorldQuaternion(new T.Quaternion()).invert()
      grip = [
        ...prop.position.clone().add(got.miss).sub(at(arm.hand)).applyQuaternion(inverse).toArray(),
        ...inverse.multiply(prop.quaternion).toArray(),
      ]
    })
    animation.grip = grip
    return animation
  }))
}

async function driving(key, cup) {
  const parent = new T.Group(),
    wheel = new T.Group()
  wheel.position.fromArray(steer.pivot)
  wheel.rotation.x = steer.tilt
  persona.key = key
  const driver = cabinBody(parent, wheel, steer)
  for (let i = 0; i < 100 && !driver.ready; i++)
    await new Promise((resolve) => setTimeout(resolve, 10))
  assert(driver.ready, 'Cabin failed for ' + key)
  const body = parent.children[0],
    model = body.children[0]
  const feet = pedals.map((p) => vec(...p))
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
    cup.position.fromArray(holder).lerp(vec(-0.252, 1.082, -0.264), held)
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
  // Reuse the seated solver and fitted limb lengths. Each pose spans the
  // steering rack, including the two waypoints used only during a reach.
  const down = vec(0, -1, 0)
  const inverse = new T.Quaternion().setFromAxisAngle(vec(0, 1, 0), -Math.PI)
  // The two skins have different palm thicknesses. Fit the actual
  // underside to the door's cap, checked on import in tests/window.gd.
  // Leaning out, the hand lies further over the cap, where it falls away.
  const palm = { pf: [0.0115, 0.0065], pm: [0.0455, 0.0455] }[key]
  const errors = { wheel: 0, rest: 0, bend: 0, deviation: 0 }
  for (const stage of ['Lift', 'Sill', 'Reach', 'Lean']) {
    const lean = stage === 'Lean'
    const crossing = stage === 'Reach'
    const lift = stage === 'Lift'
    const roll = lean ? 0.735 : crossing ? 0.39 : 0
    result.push(
      capture('Drive' + stage, model, cup, 31, 1, (t) => {
        const turn = (t - 0.5) * 1.5
        driver.seat(
          lean
            ? vec(-0.956, 1.38, 0.005)
            : crossing
              ? vec(-0.68, 1.392, 0.05)
              : vec(...driverSeat.eye),
          roll,
          0,
          false,
          feet,
          false,
          lean ? 0.85 : crossing ? 0.45 : turn * 0.24,
          lean ? 1.5 : crossing ? 1.08 : turn * 0.16,
          roll * 0.75,
        )
        // Come off the rim before moving left, then brace on the padded
        // ledge. The far hand crosses above the hub to the near side.
        const rest = driver.rest(
          'L',
          lean ? 'ledge' : 'sill',
          lift
            ? vec(-0.69, 1.236, -0.255)
            : vec(
                sill[0],
                sill[1] + (crossing ? 0.15 : palm[Number(lean)]),
                sill[2] - (lean ? 0.09 : crossing ? 0.105 : 0),
              ),
          down,
          1,
          0,
          lean || crossing
            ? vec(-1.12, 1.425, 0.07)
            : vec(-0.845, lift ? 1.255 : 1.17, 0.055),
          vec(lean ? -0.4 : -0.3, 0, -1),
        )
        const angle = turn + 0.273
        let grip = driver.wheel(
          'R',
          lean ? 2.89 + 0.32 * angle : crossing ? 1.48 + 0.36 * turn : angle,
          1,
          0,
          lean,
        )
        // Allow the same 0.021 rad of slip as the browser grip.
        if (stage === 'Sill' && Math.abs(grip.deviation) > 0.436) {
          for (const slip of [0.021, -0.021, 0.01, -0.01]) {
            grip = driver.wheel('R', angle + slip, 1, 0)
            if (Math.abs(grip.deviation) <= 0.436) break
          }
        }
        if (!crossing && !lift) {
          errors.wheel = Math.max(errors.wheel, grip.miss.length())
          errors.rest = Math.max(errors.rest, rest.miss.length())
          for (const pose of [grip, rest]) {
            errors.bend = Math.max(errors.bend, Math.abs(pose.bend))
            errors.deviation = Math.max(
              errors.deviation,
              Math.abs(pose.deviation),
            )
          }
        }
        // Fold the body's roll into the skeleton only. The cup stays in
        // the car-space holder, as in Drive at zero sip.
        const q = inverse.clone().multiply(body.quaternion)
        root.position
          .applyQuaternion(q)
          .add(body.position.clone().applyQuaternion(inverse))
        root.quaternion.premultiply(q)
      }),
    )
  }
  if (apart) result.push(raised(), outside())
  // On the way between the wheel and the sill: the elbow up, and still
  // inside the glass. `DriveLift` has it out of the window already.
  function raised() {
    return capture('DriveRaise', model, cup, 31, 1, (t) => {
      const turn = (t - 0.5) * 1.5
      driver.seat(vec(...driverSeat.eye), 0, 0, false, feet, false, turn * 0.24, turn * 0.16)
      driver.rest('L', 'raise', vec(-0.61, 1.265, -0.345), down, 1, 0, vec(-0.61, 1.2, -0.05), vec(-0.1, 0, -1))
      driver.wheel('R', turn + 0.273, 1, 0)
      root.position.add(body.position.clone().applyQuaternion(body.quaternion.clone().invert()))
    })
  }
  // The left arm held out in the wind: the elbow over the door's cap, the
  // palm down and the thumb leading. Row by row, the wind lifts it from low
  // to high, each row over the wheel's whole turn as in the clips above.
  function outside() {
    const wide = { reach: 0, bend: 0, deviation: 0, low: 9 }
    const out = capture('DriveOut', model, cup, WAVES * TURNS, 1, (t) => {
      const i = Math.round(t * (WAVES * TURNS - 1))
      const turn = ((i % TURNS) / (TURNS - 1) - 0.5) * 1.5
      const up = Math.floor(i / TURNS) / (WAVES - 1) - 0.5
      driver.seat(vec(...driverSeat.eye), 0, 0, false, feet, false, turn * 0.24, turn * 0.16)
      const tilt = 0.12 + 0.5 * up
      const got = driver.rest(
        'L',
        'wind',
        vec(-1.05 + 0.03 * Math.abs(up), 1.215 + 0.13 * up, -0.115),
        vec(0, -Math.cos(tilt), -Math.sin(tilt)),
        1,
        0,
        vec(-0.81, 1.165 + 0.02 * up, 0.045),
        vec(-1, 0.1 + 0.4 * up, -0.42),
      )
      driver.wheel('R', turn + 0.273, 1, 0)
      wide.reach = Math.max(wide.reach, got.miss.length())
      wide.bend = Math.max(wide.bend, Math.abs(got.bend))
      wide.deviation = Math.max(wide.deviation, Math.abs(got.deviation))
      wide.low = Math.min(wide.low, parent.worldToLocal(at(model.getObjectByName('Bip01_L_Forearm'))).y)
      root.position.add(body.position.clone().applyQuaternion(body.quaternion.clone().invert()))
    })
    console.log(key, 'arm in the wind (m, radians)', wide)
    return out
  }
  console.log(key, 'window contact (m, radians)', errors)
  assert(errors.wheel < 0.012 && errors.rest < 0.012)
  assert(errors.bend < 0.7 && errors.deviation < 0.437)
  console.log(key, 'max steering target error (m)', miss)
  assert(miss < 0.02)
  return result
}

// Bake both sides in the actual shop frame, then convert to the local,
// unscaled Rocketbox frame used by capture(). The same drink changes
// parents between people with different heights.
function exchange({
  model,
  bones,
  arm,
  cup,
  idle,
  scale,
  carry,
  serving,
  body,
  vertex,
}) {
  const actor = serving ? server : counter
  const size = scale * (actor.scale ?? 1)
  const up = vec(0, 1, 0)
  const local = (p) =>
    vec(...p)
      .sub(vec(...actor.position))
      .applyAxisAngle(up, -actor.yaw)
      .divideScalar(size)
  const rest = local(counter.rest)
  const start = local([19.34, counter.rest[1], -0.12])
  const edge = serving
    ? actor.position[0] - slab.back
    : slab.front - actor.position[0]
  const lean = serving ? 0.67 : 0.65 - 1.5 * (size * (arm.a + arm.b) - 0.53)
  const duration = serving ? counter.serve : counter.pickup
  const name = serving ? 'Serve' : 'Pickup'
  const frames = Math.round(duration * 60) + 1
  const errors = { reach: 0, palm: 0, pad: 0, penetration: 0, step: 0 }
  let previous
  release(arm)
  const animation = capture(name, model, cup, frames, duration, (t) => {
    applyClip(model, idle, ((serving ? t : 1 - t) * duration) / idle.duration)
    // handoff.js: wrap before lift, set down, open, then draw back.
    const reach = serving
      ? ease(t, 0.16, counter.settled)
      : 1 - ease(t, 0.4, 0.93)
    // Lead with the serving shoulder and shift weight over planted feet.
    // The longer arm needs less lean to keep its elbow above the slab.
    const bend =
      lean * reach * (serving ? 1 - ease(t, 0.74, 0.93) : ease(t, 0.125, 0.36))
    const shift = bend / 0.67
    const rotate = (bone, x, y = 0) =>
      turn(model, bone, new T.Quaternion().setFromEuler(new T.Euler(x, y, 0)))
    rotate(bones.Bip01_Spine, bend)
    rotate(bones.Bip01_R_Clavicle, 0, 0.33 * shift)
    rotate(bones.Bip01_L_UpperArm, -bend * 0.38)
    const feet = [at(bones.Bip01_L_Foot), at(bones.Bip01_R_Foot)]
    bones.Bip01.position.addScaledVector(vec(0, -0.024, 0.107), shift)
    for (const [i, side] of ['L', 'R'].entries()) {
      const part = (name) => bones['Bip01_' + side + '_' + name]
      plantAt(model, part('Thigh'), part('Calf'), part('Foot'), feet[i])
    }
    const lower = serving ? 0 : ease(t, 0.72, 1)
    cup.scale.setScalar(T.MathUtils.lerp(1 / size, 1, lower))
    cup.rotation.set(0, counter.yaw - actor.yaw, 0.08 * lower)
    if (serving) {
      cup.position.lerpVectors(start, rest, reach)
      cup.position.y +=
        (0.122 / size) * pulse(t, 0.16, 0.37, 0.54, counter.settled)
    } else {
      cup.position.lerpVectors(carry, rest, reach)
      cup.position.y =
        T.MathUtils.lerp(rest.y, carry.y, lower) +
        (0.095 / size) * pulse(t, 0.4, 0.6, 0.72, 1)
    }
    const target = holdOf(cup, { scale: cup.scale.x })
    const back = serving ? ease(t, 0.73, 0.91) : 1 - ease(t, 0.125, 0.36)
    target.at.addScaledVector(vec(-0.065, 0.095, serving ? -0.64 : -0.56), back)
    if (serving)
      target.at.addScaledVector(vec(-0.05, 0.1, -0.19), 1 - ease(t, 0.08, 0.16))
    target.closure = serving
      ? pulse(t, 0.1, 0.16, counter.settled, 0.77)
      : ease(t, 0.31, 0.4)
    const weight = serving ? pulse(t, 0, 0.1, 0.9, 1) : ease(t, 0, 0.16)
    const got = grasp(arm, target, weight, 1 / 60)
    const read = reading(arm, target)
    // Check the actual sleeve and fingers, including approach and release.
    for (let i = 0; i < body.geometry.attributes.position.count; i++) {
      const p = vertex(i).multiplyScalar(size)
      if (p.z > edge)
        errors.penetration = Math.max(
          errors.penetration,
          slab.top - actor.position[1] - p.y,
        )
    }
    if (previous)
      for (const joint of ['elbow', 'wrist'])
        errors.step = Math.max(
          errors.step,
          previous[joint].distanceTo(read[joint]) * size,
        )
    previous = read
    if (weight === 1 && target.closure === 1) {
      errors.reach = Math.max(errors.reach, got.miss.length() * size)
      errors.palm = Math.max(
        errors.palm,
        Math.hypot(read.palm, read.along) * size,
      )
      for (const tip of read.tips)
        errors.pad = Math.max(errors.pad, Math.abs(tip - arm.pad) * size)
    }
  })
  console.log(name, 'peak distances (m)', errors)
  assert(errors.reach < 0.001 && errors.palm < 0.001 && errors.pad < 0.003)
  assert(errors.penetration < 0.001 && errors.step < 0.1)
  cup.scale.setScalar(1)
  release(arm)
  return animation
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
  const left = isPlayer && limb(model, bones, 'L')
  const arm = limb(model, bones, 'R')
  const carry = vec(-0.16, at(arm.upper).y - arm.a - 0.05 * arm.size, 0.265)
  const cup = isPlayer || guests.has(key) || server.key === key ? drink() : null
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
        carry.x - 0.082 * sit + (0.034 + 0.082 * sit) * held,
        carry.y - 0.29 * sit + held * (0.089 - 0.03 * sit),
        carry.z - 0.04 * sit + (0.081 + 0.04 * sit) * held,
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
  if (isPlayer || server.key === key) {
    const idle = await clip(presents(key) + '_idle')
    animations.push(
      exchange({
        model,
        bones,
        arm,
        cup,
        idle,
        scale,
        carry,
        serving: server.key === key,
        body,
        vertex,
      }),
    )
  }
  if (isPlayer) {
    const drive = await driving(key, cup)
    animations.push(
      ...drive,
      ...transfer({
        key,
        model,
        bones,
        idle: await clip(presents(key) + '_idle'),
        drive: drive[0],
        cup,
        arms: { L: left, R: arm },
        carry,
        scale,
        capture,
        applyClip,
      }),
    )
  }
  if (isPlayer && apart) await writeArms(key, animations)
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
  // Surface maps for the shared character shading, made by Atum World's
  // tools/person_maps.py from godot/people/maps.json.
  info.maps = {}
  for (const [part, base] of Object.entries(info.materials)) {
    const maps = (info.maps[part] = { albedo: base.map })
    if (base.normalMap) maps.normal = base.normalMap
    const atlas = recipe.atlases.find((row) => row.name === `${key}_${part}`)
    assert(atlas, 'Missing character atlas for ' + key + ' ' + part)
    for (const kind of Object.keys(atlas.size)) {
      const file = `${atlas.name}_${kind}.webp`
      const name = file.replace('.webp', '.map.webp.bin')
      save(name, readFileSync('godot/people/maps/' + file))
      maps[kind === 'color' ? 'albedo' : kind] = name
    }
  }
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

async function writeArms(key, animations) {
  const own = animations.filter((a) => /^Drive(Out|Raise|Sill)$/.test(a.name))
  for (const a of own) if (a.name !== 'DriveSill') animations.splice(animations.indexOf(a), 1)
  own.push(...(await grips(key)))
  writeFileSync(
    join(apart, key + '.json'),
    JSON.stringify({
      waves: WAVES,
      turns: TURNS,
      clips: own.map((a) => ({
        name: a.name,
        duration: a.duration,
        grip: a.grip,
        tracks: a.tracks.map((t) => ({ name: t.name, times: [...t.times], values: [...t.values] })),
      })),
    }),
  )
}

if (armsOnly) {
  for (const key of playerKeys) await writeArms(key, await driving(key, drink()))
} else {
  for (const key of new Set([...playerKeys, ...data.crew.map((c) => c.key)]))
    await exportActor(key)
}
save('cast.json', Buffer.from(JSON.stringify(data)))
console.log('People bytes', bytes)
