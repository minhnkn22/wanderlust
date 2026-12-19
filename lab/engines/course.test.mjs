import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { course } from './course.mjs'
import { lights } from './lighting.mjs'
import { statistics, validate } from './web/report.js'
const { hash, ...replay } = JSON.parse(readFileSync('dist/compare/course.json'))
const block = replay.layout
assert.deepEqual(JSON.parse(JSON.stringify(course(block, lights))), replay)
for (const data of [
  block,
  {
    ...block,
    id: 'reverse-hill',
    grade: -0.11,
    axis: 10.5,
    extent: 66,
    trees: [-22, 21],
    bays: [-32, 16],
  },
]) {
  const r = course(data, lights)
  assert.equal(r.extras.length, 48)
  assert.equal(r.stages.length, 4)
  for (const { frames } of r.stages) {
    assert.equal(frames.length, r.seconds * r.hz)
    for (const p of frames) {
      assert.equal(p.length, 20)
      assert(p.every(Number.isFinite))
      assert(Math.abs(p[8] - data.grade * p[9] + 0.018) < 0.00001)
    }
  }
  assert(r.stages[1].frames.some((p) => p[18] && p[19] > 0))
  assert(r.stages[1].frames.at(-1)[14] > 1)
  for (const [x, z, v] of r.extras) {
    assert(x < 0 && x > -data.curb)
    assert(Math.abs(z) + 6 * Math.abs(v) < data.extent)
  }
  console.log(data.id, '4 routes, camera and grade verified')
}
assert.throws(() => course({ ...block, grade: NaN }, lights))
assert.throws(() => course({ ...block, id: '' }, lights))
assert.throws(() => course({ ...block, trees: [NaN] }, lights))
assert.throws(() => statistics([1, 0, 2]))
const sorted = Array(95).fill(15).concat([25, 35, 51, 65, 75])
assert.deepEqual(statistics([...sorted].reverse()), {
  frames: 100,
  ms: 1676,
  fps: 100000 / 1676,
  p95: 15,
  p99: 65,
  worst: 75,
  over50: 3,
})
const fixture = { hash, ...replay }
const report = {
  version: 2,
  engine: 'Godot Web',
  course: hash,
  width: 1280,
  height: 720,
  extras: 24,
  stages: replay.stages.map(({ id }) => ({
    id,
    intervals: Array(600).fill(20),
    fps: 999,
  })),
}
assert.equal(validate(report, fixture).stages[2].fps, 50)
for (const edit of [
  { course: 'wrong' },
  { width: 2560 },
  { extras: 20 },
  { engine: 'unknown' },
  { stages: [] },
  { stages: report.stages.slice().reverse() },
])
  assert.throws(() => validate({ ...report, ...edit }, fixture))
report.stages[0].intervals.pop()
assert.throws(() => validate(report, fixture))
if (process.argv[2]) {
  const data = JSON.parse(readFileSync(process.argv[2]))
  const runs = data.reports || [data]
  for (const run of runs) validate(run, fixture)
  assert(runs.some((r) => r.engine === 'Cinematic' && r.extras === 48))
  if (data.reports)
    assert.deepEqual(
      runs.map((r) => r.height),
      [720, 720, 1080, 1080, 1440, 720],
    )
  console.log('Accepted native smoke-test file')
}
console.log('Frame statistics and report rejection checks passed')
