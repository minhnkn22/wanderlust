import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { registerHooks } from 'node:module'
import { along } from '../src/drivePath.js'
import { surveySound } from '../src/surfSound.js'
import { surfMix } from '../src/swell.js'
import { waterfrontAt, waterfronts } from '../src/waterfronts.js'

// Load the actual tide sampler and mixer without a renderer or DOM.
const hooks = registerHooks({
  resolve(id, context, next) {
    const source = (js) => ({
      shortCircuit: true,
      url: 'data:text/javascript,' + encodeURIComponent(js),
    })
    if (id === './hud')
      return source('export const el=()=>({setAttribute(){}}), toast=()=>{}')
    if (id === './assets/tide.bin?inline&url') {
      const bytes = readFileSync(
        new URL('../src/assets/tide.bin', import.meta.url),
      )
      return source("export default '" + bytes.toString('base64') + "'")
    }
    return next(
      ['./acoustics', './meshkit', './swell'].includes(id) ? id + '.js' : id,
      context,
    )
  },
})
const { surf } = await import('../src/tide.js')
const near = (v, expected) =>
  assert(Math.abs(v - expected) < 1e-8, v + ' vs ' + expected)
const point = along(17965)
const yaw = point.angle - Math.PI / 2
const road = surveySound(point, yaw, point.angle, 1, surf, false)
near(road.distance, 69.365778379)
near(road.seaPan, 0.3524831002)
assert.equal(road.wharf, 0)
assert.equal(
  surveySound(point, yaw, point.angle, 0.65, assert.fail, false),
  null,
)
near(
  surveySound(point, point.angle, point.angle, 1, () => 128, false).seaPan,
  -1,
)

// Rotate and translate a straight beach, then walk past the break line.
for (const angle of [0, 1.25, -2.4]) {
  const nx = Math.cos(angle),
    nz = -Math.sin(angle)
  const depth = (x, z) => (x - 32) * nx + (z + 88) * nz
  let prior = 0
  for (let q = -40; q <= 40; q++) {
    const p = { x: 32 + nx * q, z: -88 + nz * q }
    const mix = surveySound(p, angle, 0, 1, depth, true)
    near(mix.distance, Math.max(0, -q))
    near(mix.seaPan, 1)
    assert(mix.wharf >= prior && mix.wharf - prior < 0.05)
    prior = mix.wharf
    if (q === 0) near(mix.wharf, 0.5)
  }
  near(prior, 1)
}

// Record AudioParam targets, following each filter's output to the gain
// and panner. No sample values or stochastic one-shot effects are compared.
const listeners = new Map(),
  filters = []
const param = () => ({
  setTargetAtTime(value) {
    this.target = value
  },
  setValueAtTime() {},
  linearRampToValueAtTime() {},
  exponentialRampToValueAtTime() {},
})
const node = () => ({
  connect(out) {
    return (this.out = out)
  },
  disconnect() {},
  start() {},
  stop() {},
})
let context
class AudioContext {
  constructor() {
    context = this
  }
  currentTime = 1
  sampleRate = 16000
  destination = {}
  async resume() {
    this.state = 'running'
  }
  createBuffer() {
    return { getChannelData: () => new Float32Array(0) }
  }
  createGain() {
    return { ...node(), gain: param() }
  }
  createOscillator() {
    return { ...node(), frequency: param() }
  }
  createBufferSource() {
    return { ...node(), playbackRate: param() }
  }
  createDelay() {
    return { ...node(), delayTime: param() }
  }
  createStereoPanner() {
    return { ...node(), pan: param() }
  }
  createBiquadFilter() {
    const filter = { ...node(), frequency: param(), Q: param() }
    filters.push(filter)
    return filter
  }
}
globalThis.addEventListener = (name, fn) => listeners.set(name, fn)
globalThis.removeEventListener = (name) => listeners.delete(name)
globalThis.window = { AudioContext }
globalThis.AudioContext = AudioContext
const { sound, toggle } = await import('../src/sound.js')
hooks.deregister()
sound(0, false, false)
assert(!context && listeners.has('keydown'))
listeners.get('pointerdown')()
await Promise.resolve()
assert.equal(listeners.size, 0)
delete globalThis.addEventListener
delete globalThis.removeEventListener
delete globalThis.window
delete globalThis.AudioContext
const band = (hz) => filters.find((f) => f.frequency.value === hz).out
const wash = band(850),
  spray = band(3520),
  breaker = band(545)
const master = wash.out.out
assert.equal(spray.out.out, master)
assert.equal(master.out, context.destination)
function listen(p, mix, walking, aperture = 0, rain = 0) {
  const { distance } = mix
  sound(0, false, false, 1 - distance / 215, walking, {
    ...mix,
    inside: true,
    aperture,
    rain,
    surf: surfMix(p.x, p.z, 20, rain, distance),
  })
  return {
    low: wash.gain.target,
    high: spray.gain.target,
    crash: breaker.gain.target,
    pan: wash.out.pan.target,
    foam: spray.out.pan.target,
  }
}
const open = listen(point, road, false, 1)
assert(open.low > 0 && open.high > 0)
for (const aperture of [0, 0.25, 0.5, 0.75, 1]) {
  const cabin = listen(point, road, false, aperture)
  near(cabin.low / open.low, 0.18 + 0.82 * aperture)
  near(
    cabin.high / open.high,
    (0.18 + 0.82 * aperture) * (0.15 + 0.85 * aperture),
  )
  assert.deepEqual(listen(point, road, true, aperture), open)
}
near(listen(point, road, false, 1, 1).crash / open.crash, 1.52)

// Persistent foot position and camera yaw from the bench auto-resume
// in records/runs/malibu/continuity.log. The car stayed on the highway.
const bench = {
  x: -16256.191649848022,
  z: -2884.1650370930215,
  s: 17696.988075229478,
}
assert.equal(waterfrontAt(bench.x, bench.z), undefined)
const heading = 4.58595558124391
const angle = along(bench.s).angle
const deck = (a) => surveySound(bench, a, angle, 1, surf, true)
const legacy = listen(
  bench,
  {
    distance: 0,
    seaPan: -Math.cos(heading - angle),
    deck: true,
    wharf: 0,
  },
  true,
)
near(legacy.pan, 0.4153601145)
near(legacy.foam, 0.6076564638)
near(deck(heading).wharf, 0.926615583)
assert.equal(surveySound(bench, heading, angle, 1, surf, false).wharf, 0)
const front = listen(bench, deck(heading), true)
near(front.pan, 0.0724767124)
near(front.foam, -0.4375839408)
for (let i = 0; i <= 360; i += 5) {
  const a = heading + (i * Math.PI) / 180
  const left = listen(bench, deck(a), true)
  const right = listen(bench, deck(a + Math.PI), true)
  near(left.pan, -right.pan)
  near(left.foam, -right.foam)
  near(left.low, front.low)
  near(left.high, front.high)
}
for (const site of waterfronts) {
  const p = site.pier(0, site.strand + 20)
  const hit = waterfrontAt(p.x, p.z)
  const out = listen(p, { distance: 20, seaPan: 1, wharf: hit.volume }, true)
  near(out.pan, 0.0594)
  near(out.foam, -0.6794)
}
near(master.gain.target, 0.43)
toggle()
listen(bench, deck(heading), true)
near(master.gain.target, 0)
toggle()
sound(0, true, false)
near(master.gain.target, 0)
listen(bench, deck(heading), true)
near(master.gain.target, 0.43)
console.log(
  'Survey pan, pier, cabin aperture, rain, unlock, pause and mute passed',
)
