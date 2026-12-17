import assert from 'node:assert/strict'
import { midwaySound } from '../src/midwaySound.js'
import { fairground } from '../src/builder/fairground.js'
import { waterfronts } from '../src/waterfronts.js'
import { coffeeSound } from '../src/coffeeSound.js'

const park = waterfronts.find((v) => v.park).park
const alternate = structuredClone(park.config)
Object.assign(alternate.cable, { id: 'tram', bays: 4, end: 35 })
alternate.coaster.id = 'rail'
const other = fairground({ x: 460, z: -32, angle: 1.3 }, 7, alternate)
const pulses = [],
  cues = []
const sound = midwaySound(
  (...args) => pulses.push(args),
  (...args) => cues.push(args),
)
function run(site, ride, rate) {
  pulses.length = 0
  const levels = []
  const cfg = site.config
  let peak = 0
  for (let frame = 0; frame <= ride.duration * rate; frame++) {
    const age = frame / rate
    const { speed } = site.camera(ride.id, age)
    const mix = {
      midway: 1,
      rideId: ride.id,
      rideAge: age,
      rideConfig: cfg,
      rideSpeed: speed,
    }
    const level = sound(age, mix, true, true)
    assert(Object.values(level).every(Number.isFinite))
    assert(level.crowd > 0 && level.crowd < 0.25)
    if (!speed) assert(level.rolling === 0 && level.wind === 0)
    if (level.wind > peak) peak = level.wind
    levels.push(level)
  }
  assert.equal(cues.length, 0)
  for (const [t, hz, end, span, amp, pan, attack] of pulses) {
    assert([t, hz, end, span, amp, pan, attack].every(Number.isFinite))
    assert(
      span > attack && attack > 0 && amp > 0 && amp < 0.4 && Math.abs(pan) < 1,
    )
  }
  if (ride.id === cfg.coaster.id) {
    assert(peak > 0.29)
    assert(levels.some((l) => l.rolling > 0.35))
    assert(pulses.some((p) => p[1] === 1060))
    assert(pulses.some((p) => p[1] === 247))
  } else {
    assert(peak < 0.14)
    assert(levels.every((v) => v.motor > 0))
    assert.equal(pulses.length, 4 * (cfg.cable.bays + 1))
  }
  return pulses.length
}
for (const site of [park, other])
  for (const ride of site.rides) {
    const high = run(site, ride, 60)
    const low = run(site, ride, 15)
    assert(Math.abs(high - low) < 5)
  }
pulses.length = 0
const street = { midway: 0.65, seaPan: 1 }
assert.equal(sound(500, street, true, false), null)
assert.equal(sound(501, street, false, true), null)
assert.equal(sound(502, {}, true, true), null)
assert.equal(pulses.length, 0)
const crowd = sound(503, street, true, true)
assert(crowd.crowd > 0.4 && crowd.wind === 0)
assert(pulses.length === 2 && pulses.every((p) => p[5] < 0))
assert.deepEqual(cues, [['prize', 0.65]])
const kitchen = sound(505, { byKitchen: true, seaPan: -1 }, true, true)
assert(kitchen.crowd > crowd.crowd && pulses.at(-1)[5] > 0)

// The public crowd uses one existing loop. No automatic entrance chime,
// coffee grinder or cups on an outdoor street.
const gain = {
  setTargetAtTime(v) {
    this.value = v
  },
}
let started = 0,
  stopped = 0
const crowdMix = coffeeSound(
  {
    createGain: () => ({ gain, connect() {} }),
    createStereoPanner: () => ({ pan: {}, connect() {} }),
    createBuffer: (n, length, sr) => ({
      duration: length / sr,
      length,
      getChannelData: () => new Float32Array(length),
    }),
    createBufferSource: () => ({
      connect() {},
      start() {
        started++
      },
      stop() {
        stopped++
      },
    }),
  },
  {},
)
for (let i = 0; i < 65; i++)
  assert.equal(crowdMix(i, 0, 0, true, crowd.crowd), false)
assert.equal(started, 1)
assert.equal(gain.value, crowd.crowd)
crowdMix(66, 0, 0, false, crowd.crowd)
assert.equal(stopped, 1)
console.log(
  'Ride sound passed at 15 and 60 Hz, two park layouts, midway, kitchen and mute',
)
