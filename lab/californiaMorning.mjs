import assert from 'node:assert/strict'
import {
  benchWalk,
  cafeVisit,
  weightShift,
  drinkPose,
} from '../src/performanceClips.js'
import { roadFeel } from '../src/roadFeel.js'
import { narrator } from '../src/narrator.js'
for (const rising of [true, false]) {
  let last = 0
  for (let i = 0; i <= 120; i++) {
    const m = weightShift(i / 120, rising)
    assert(m.height >= last && m.height <= 1)
    assert(
      Math.abs(m.fold) < 0.56 &&
        Math.abs(m.nod) < 0.4 &&
        Math.abs(m.roll) < 0.2,
    )
    last = m.height
  }
  assert.equal(last, 1)
  assert.equal(weightShift(1, rising).fold, 0)
}
assert.notDeepEqual(weightShift(0.45, true), weightShift(0.45, false))
for (const kind of ['water', 'coffee']) {
  assert(drinkPose(kind, 0.54).pitch < -0.1)
  assert(
    Math.abs(drinkPose(kind, 0).pitch) + Math.abs(drinkPose(kind, 1).pitch) <
      0.001,
  )
}
for (const scene of [
  { from: 420, until: 590 },
  { from: 940, until: 1060, laptop: true },
]) {
  let sips = 0
  for (let i = 0; i < 960; i++) {
    const now = (scene.from + i / 30) / 60
    const q = cafeVisit(scene, now, 3)
    assert.deepEqual(q, cafeVisit(scene, now, 3))
    if (q.sip !== null) {
      assert(q.served && q.motion.height === 1)
      sips++
    }
  }
  assert(sips > 68 && sips < 120)
}
for (const half of [1.45, 1.68]) {
  const wheels = [-1, 1].flatMap((i) =>
    [-1, 1].map((j) => ({ position: { x: i * 0.84, z: j * half } })),
  )
  const sample = (gravel, n) => {
    const feel = roadFeel(wheels)
    let peak = 0,
      result
    for (let i = 0; i < n; i++) {
      const at = { x: 57, z: (20 * i) / n, angle: 0 }
      result = feel(at, gravel, 1 / n, 20)
      peak = Math.max(peak, Math.abs(result.height))
    }
    assert(peak < 0.035 && peak > 0.001)
    assert(
      Math.abs(feel({ x: 0, z: 0, angle: 0 }, gravel, 1, 0).height) < 0.00001,
    )
    return peak
  }
  assert(sample(true, 60) > sample(false, 60) * 3)
  assert(Math.abs(sample(false, 120) - sample(false, 30)) < 0.001)
}
const history = []
class Speech {
  constructor(text) {
    this.text = text
  }
}
const synth = {
  getVoices: () => [{ lang: 'en-US', localService: true }],
  speak: (u) => history.push(u),
  cancel: () => history.push('cancel'),
  resume: () => history.push('resume'),
  pause: () => history.push('pause'),
}
let errors = 0
const voice = narrator(synth, Speech, () => errors++)
voice.speak({
  title: 'Patio',
  story: 'Breakfast.',
  feature: 'Coffee',
  detail: 'Cacao.',
})
const first = history[0]
assert(first.voice.localService && first.text.endsWith('Cacao.'))
voice.pause(true)
voice.pause(true)
voice.pause(false)
voice.speak({ title: 'Road', story: 'North.' })
first.onerror()
assert(voice.busy)
assert.deepEqual(history.slice(1, 4), ['pause', 'resume', 'cancel'])
history[4].onend()
assert(!voice.busy && !errors)
narrator(null, null, () => errors++).speak({})
assert.equal(errors, 1)
console.log('Seating, sip, café clock, suspension and guide audio passed')
import { placed } from '../src/builder/roomFrame.js'
for (const yaw of [0, Math.PI / 2, Math.PI]) {
  const v = { yaw, x: 426, z: -64, court: { rows: [2.55] } }
  for (const dir of [-1, 1]) {
    const chair = {
      ...placed(v, -2.55, 9.45 + dir * 0.865),
      table: placed(v, -2.55, 9.45),
      patio: true,
    }
    const scene = { from: 460, until: 590 }
    let prev
    for (let n = 0; n < 240; n++) {
      const seconds = n * 0.05
      const a = benchWalk(v, chair, scene, (scene.from + seconds / 3) / 60)
      const b = benchWalk(v, chair, scene, (scene.until - seconds / 3) / 60)
      if (!a.pos) {
        assert(Math.hypot(prev.x - chair.x, prev.z - chair.z) < 0.01)
        break
      }
      if (prev) assert(Math.hypot(prev.x - a.pos.x, prev.z - a.pos.z) < 0.062)
      assert(Math.hypot(a.pos.x - b.pos.x, a.pos.z - b.pos.z) < 1e-6)
      assert(
        Math.hypot(chair.table.x - a.pos.x, chair.table.z - a.pos.z) > 0.85,
      )
      prev = a.pos
    }
  }
}
