// Opening, entrance and wall records without a GPU or a generated project.
//
//   node godot/tests/architecture.mjs [--write] [generated-project]
//
// Two invented buildings of different recipes are emitted as the browser
// emits its own (Batch.box, src/geometry.js), read back and surveyed. One
// is then moved, turned and emitted in another order: its records must be
// the same building somewhere else. The records are also kept in
// architecture_fixture.json, which anka_architecture.gd builds from, so
// the two halves are tested against one another. --write renews that file.
// Given a generated project, the real records are checked against its
// sections as well.
import assert from 'node:assert/strict'
import { existsSync, readFileSync, writeFileSync } from 'node:fs'
import { gunzipSync } from 'node:zlib'
import { join } from 'node:path'
import { VERSION, boxes, survey, wallCoordinates, seedOf, sectionSoups } from '../architecture.mjs'

const FIXTURE = new URL('./architecture_fixture.json', import.meta.url)
const near = (a, b, eps = 2e-3) => Math.abs(a - b) <= eps
const close = (a, b, message, eps = 2e-3) =>
  assert(a.length === b.length && a.every((v, i) => near(v, b[i], eps)), `${message}: ${a} against ${b}`)

// The reader depends on the order the browser emits a box in.
const source = readFileSync(new URL('../../src/geometry.js', import.meta.url), 'utf8').replace(/\s+/g, ' ')
for (const line of [
  'this.quad(d0, c, g, k, col) this.quad(b, a, e, f, col) this.quad(a, d0, k, e, col) this.quad(c, b, f, g, col) this.quad(k, g, f, e, col) this.quad(a, b, c, d0, col)',
  'this.tri(a, b, c, col) this.tri(a, c, d, col)',
  'x + (a * w * cs + c * d * sn) / 2, y + (b * h) / 2, z + (c * d * cs - a * w * sn) / 2,',
])
  assert(source.includes(line), 'src/geometry.js no longer emits a box as godot/architecture.mjs reads it')

// Batch.box, with a colour per vertex and no renderer.
class Soup {
  p = []
  c = []
  quad(a, b, c, d, col) {
    for (const v of [a, b, c, a, c, d]) {
      this.p.push(...v)
      this.c.push(...col)
    }
  }
  box(x, y, z, w, h, d, col, angle = 0) {
    const cs = Math.cos(angle), sn = Math.sin(angle)
    const pt = (a, b, c) => [x + (a * w * cs + c * d * sn) / 2, y + (b * h) / 2, z + (c * d * cs - a * w * sn) / 2]
    const a = pt(-1, -1, -1), b = pt(1, -1, -1), c = pt(1, -1, 1), d0 = pt(-1, -1, 1)
    const e = pt(-1, 1, -1), f = pt(1, 1, -1), g = pt(1, 1, 1), k = pt(-1, 1, 1)
    this.quad(d0, c, g, k, col)
    this.quad(b, a, e, f, col)
    this.quad(a, d0, k, e, col)
    this.quad(c, b, f, g, col)
    this.quad(k, g, f, e, col)
    this.quad(a, b, c, d0, col)
  }
  read(role) {
    const points = new Float32Array(this.p)
    return { role, points, ...boxes(points, new Float32Array(this.c), 3) }
  }
}

const DARK = [0.06, 0.065, 0.07]
const WHITE = [0.9, 0.89, 0.86]
const TIMBER = [0.4, 0.22, 0.1]

// A building in its own metres: x along the front, y up from its pad,
// z out of the front. Each part is [role, x, y, z, w, h, d, colour] by
// its centre. Two recipes that share no size.
function villa() {
  const front = 4 // half the depth
  const face = front + 0.1 // the band's face
  const glass = face + 0.057 - 0.031 // 62 mm glass, 57 mm proud
  const parts = [
    ['wall', 0, -5, 0, 12, 10, 8, WHITE], // foundation
    ['wall', 0, 1.6, 0, 12, 3.2, 8, WHITE],
    ['wall', 0, 4.81, 0, 12, 3.2, 8, WHITE],
    ['wall', 0, 1.3, front + 0.05, 9, 2.4, 0.1, DARK], // ground band
    ['wall', 0, 4.51, front + 0.05, 9, 2.4, 0.1, DARK], // upper band
  ]
  for (const x of [-3.2, -1.15, 0.9]) parts.push(['glass', x, 1.2, glass, 2, 2.1, 0.062, DARK])
  // A leaf proud of the glazing line, then a panel in line with it.
  parts.push(['solid', 2.6, 1.2, face + 0.057 + 0.04 - 0.045, 1.1, 2.1, 0.09, TIMBER])
  parts.push(['solid', 3.85, 1.2, face + 0.057 - 0.025, 0.9, 2.1, 0.05, TIMBER])
  for (const x of [-2, 0.05]) parts.push(['glass', x, 4.41, glass, 2, 2.1, 0.062, DARK])
  return { parts, doors: 1, runs: 2 }
}
function house() {
  const front = 3.5, side = 4.5
  const face = front + 0.14
  const glass = face + 0.0935 - 0.05 // 100 mm unit, 93.5 mm proud
  const parts = [
    ['wall', 0, -4.5, 0, 9, 9, 7, WHITE],
    ['wall', 0, 1.5, 0, 9, 3, 7, WHITE],
    ['wall', -0.6, 1.45, front + 0.07, 7, 2.7, 0.14, WHITE], // a painted band
    ['wall', side + 0.06, 1.6, 0.4, 0.12, 2.2, 3.4, DARK], // a band on the end wall
  ]
  // Two windows that share a mullion, a third on its own, then a door.
  for (const x of [-3.2, -1.7]) parts.push(['glass', x, 1.75, glass, 1.2, 1.4, 0.1, DARK])
  parts.push(['glass', 0.4, 1.75, glass, 1.2, 1.4, 0.1, DARK])
  parts.push(['solid', 2.2, 1.15, face + 0.0935 + 0.03 - 0.04, 0.9, 2.2, 0.08, TIMBER])
  // An end window: thin along x, so it faces +x.
  parts.push(['glass', side + 0.12 + 0.056 - 0.03, 1.7, 0.4, 0.06, 1.3, 2.4, DARK])
  return { parts, doors: 0, runs: 2 }
}

// Emit a recipe at a place. `order` permutes the parts and `loose` adds a
// lone quad between boxes, as a parapet cap or a soffit is in a real soup.
function emit(recipe, at, yaw, { reverse = false, loose = false } = {}) {
  const soups = { wall: new Soup(), solid: new Soup(), glass: new Soup() }
  const cs = Math.cos(yaw), sn = Math.sin(yaw)
  const parts = reverse ? [...recipe.parts].reverse() : recipe.parts
  let n = 0
  for (const [role, x, y, z, w, h, d, col] of parts) {
    if (loose && role === 'wall' && n++ === 1)
      soups.wall.quad([at[0], at[1] + 20, at[2]], [at[0] + 1, at[1] + 20, at[2]], [at[0] + 1, at[1] + 21, at[2]], [at[0], at[1] + 21, at[2]], WHITE)
    soups[role].box(at[0] + x * cs + z * sn, at[1] + y, at[2] - x * sn + z * cs, w, h, d, col, yaw)
  }
  const order = reverse ? ['glass', 'solid', 'wall'] : ['wall', 'solid', 'glass']
  return order.map((role) => soups[role].read(role))
}
const place = (at, yaw, p) => [
  at[0] + p[0] * Math.cos(yaw) + p[2] * Math.sin(yaw),
  at[1] + p[1],
  at[2] - p[0] * Math.sin(yaw) + p[2] * Math.cos(yaw),
]
const turn = (a) => Math.atan2(Math.sin(a), Math.cos(a))

// ---- the reader ---------------------------------------------------------
{
  const soup = new Soup()
  soup.box(3, 2, -5, 4, 1.5, 0.25, DARK, 0.7)
  soup.quad([0, 0, 0], [1, 0, 0], [1, 1, 0], [0, 1, 0], WHITE)
  soup.box(-8, 1, 6, 0.06, 2, 1.4, TIMBER, -2.2)
  const read = soup.read('wall')
  assert.equal(read.boxes.length, 2)
  assert.equal(read.loose, 6, 'a lone quad is stepped over and the next box still found')
  const [a, b] = read.boxes
  close(a.c, [3, 2, -5], 'centre')
  close([a.w, a.h, a.d, a.yaw], [4, 1.5, 0.25, 0.7], 'size and heading')
  close([b.w, b.h, b.d, turn(b.yaw + 2.2)], [0.06, 2, 1.4, 0], 'a thin box keeps its own axes')
  close(a.color, DARK, 'colour', 1e-6)
  assert.equal(b.first, 42)
}

// ---- one villa ----------------------------------------------------------
const HOME = [[40, 2.5, -30], 0]
const AWAY = [[-912.4, 7.25, 1480.6], 2.1]
const first = survey(emit(villa(), ...HOME))
{
  assert.deepEqual(
    { ...first.report },
    { panes: 5, unbacked: 0, ambiguous: 0, small: 0, screened: 0, runs: 2, framed: 5, panels: 2, doors: 1, lots: 1 },
  )
  const [ground, upper] = [...first.runs].sort((a, b) => a.at[1] - b.at[1])
  assert.deepEqual(ground.elements.map((e) => e.kind), ['glass', 'glass', 'glass', 'panel', 'panel'])
  close(ground.elements.flatMap((e) => e.u), [0, 2, 2.05, 4.05, 4.1, 6.1, 6.25, 7.35, 7.6, 8.5], 'along the band')
  for (const e of ground.elements) close(e.v, [0, 2.1], 'foot and head')
  close(ground.elements.map((e) => e.out), [0, 0, 0, 0.04, 0], 'proud of the glazing line')
  assert(ground.elements[3].wood && ground.elements[4].wood && !ground.elements[0].wood)
  close([ground.proud], [0.057], 'the glass stands proud of its band')
  close(ground.band, [-0.3, 8.7, -0.05, 2.35], 'the band beyond the glass')
  close(ground.at, place(HOME[0], 0, [-4.2, 0.15, 4.157]), 'origin on the glass face')
  close(ground.finish, DARK, 'the band gives the finish', 1e-4)
  assert.equal(ground.level, 0)
  assert.equal(upper.level, 1)
  assert.equal(ground.lot, upper.lot)
  assert(ground.seed !== upper.seed && ground.seed >= 0 && ground.seed < 1)
  // Only the leaf that stands proud at lot level is a way in.
  const [door] = first.doors
  close(door.at, place(HOME[0], 0, [2.6, 0.15, 4.197]), 'the foot of the leaf, on its face')
  close([door.width, door.height, door.recess, door.yaw], [1.1, 2.1, 0.097, 0], 'the leaf')
  assert.equal(door.lot, ground.lot)
}

// ---- the same villa, moved, turned and emitted another way ----------------
{
  const moved = survey(emit(villa(), ...AWAY, { reverse: true, loose: true }), [12, 0, -7])
  assert.deepEqual({ ...moved.report }, { ...first.report })
  const order = (runs) => [...runs].sort((a, b) => a.at[1] - b.at[1])
  const a = order(first.runs), b = order(moved.runs)
  for (let i = 0; i < a.length; i++) {
    assert.deepEqual(b[i].elements.map((e) => e.kind), a[i].elements.map((e) => e.kind))
    close(b[i].elements.flatMap((e) => [...e.u, ...e.v, e.out]), a[i].elements.flatMap((e) => [...e.u, ...e.v, e.out]), 'elements keep their places')
    close(b[i].band, a[i].band, 'band')
    close([b[i].proud, turn(b[i].yaw - 2.1), b[i].level], [a[i].proud, 0, a[i].level], 'depth, heading and level')
    assert(b[i].lot !== a[i].lot && b[i].seed !== a[i].seed, 'another place is another lot and seed')
  }
  close(b[0].at, place(AWAY[0], 2.1, [-4.2, 0.15, 4.157]), 'origin follows the building')
  close(moved.doors[0].at, place(AWAY[0], 2.1, [2.6, 0.15, 4.197]), 'the door follows the building')
  close([moved.doors[0].width, moved.doors[0].recess, turn(moved.doors[0].yaw - 2.1)], [1.1, 0.097, 0], 'the leaf is the same leaf')
  // The lot is named for where it is in the world, not in the section.
  assert.equal(b[0].lot, 'lot:' + (Math.round((AWAY[0][0] + 12) * 10) / 10) + ':' + (Math.round((AWAY[0][2] - 7) * 10) / 10))
}

// ---- a different recipe ---------------------------------------------------
const SECOND = [[-140, 0.8, 66], -0.9]
const other = survey(emit(house(), ...SECOND))
{
  assert.deepEqual(
    { ...other.report },
    { panes: 4, unbacked: 0, ambiguous: 0, small: 0, screened: 0, runs: 2, framed: 4, panels: 1, doors: 1, lots: 1 },
  )
  const front = other.runs.find((r) => r.elements.length === 4)
  const end = other.runs.find((r) => r.elements.length === 1)
  assert.deepEqual(front.elements.map((e) => e.kind), ['glass', 'glass', 'glass', 'panel'])
  close([front.proud, turn(front.yaw + 0.9)], [0.0935, 0], 'a deeper reveal, facing the street')
  close(front.elements.flatMap((e) => e.u), [0, 1.2, 1.5, 2.7, 3.6, 4.8, 5.55, 6.45], 'along')
  close(front.elements.flatMap((e) => e.v), [0, 1.4, 0, 1.4, 0, 1.4, -1, 1.2], 'the leaf starts below the sills')
  close(front.finish, WHITE, 'a painted band', 1e-4)
  // The end window faces a quarter turn round, on its own band.
  close([end.proud, turn(end.yaw + 0.9 - Math.PI / 2)], [0.056, 0], 'the end wall')
  close(end.elements[0].u.concat(end.elements[0].v), [0, 2.4, 0, 1.3], 'one pane')
  close(end.band, [-0.5, 2.9, -0.55, 1.65], 'its band')
  close(end.finish, DARK, 'a dark band', 1e-4)
  // Taller than the glass beside it, lower than the sill: still the door.
  close([other.doors[0].width, other.doors[0].height, other.doors[0].recess], [0.9, 2.2, 0.1235], 'the house door')
}

// ---- both in one section, and what is not an opening ----------------------
{
  const soups = [...emit(villa(), ...HOME), ...emit(house(), ...SECOND)]
  const both = survey(soups)
  assert.equal(both.report.lots, 2)
  assert.equal(both.report.runs, 4)
  assert.equal(both.report.doors, 2)
  assert.deepEqual(both.doors.map((d) => d.lot).sort(), [first.doors[0].lot, other.doors[0].lot].sort())

  const stray = new Soup()
  stray.box(0, 30, 0, 1.5, 1.5, 0.06, DARK) // glass with nothing behind it
  stray.box(5, 30, 0, 0.2, 0.2, 0.05, DARK) // too small to frame
  // Glass between two equal leaves has no side to face.
  const leaves = new Soup()
  leaves.box(20, 30, -0.131, 2, 2, 0.2, WHITE)
  leaves.box(20, 30, 0.131, 2, 2, 0.2, WHITE)
  stray.box(20, 30, 0, 1.5, 1.5, 0.062, DARK)
  // A pane with its own glazing bar across it is already a made window.
  leaves.box(40, 30, -0.07, 0.07, 2.2, 0.08, WHITE)
  stray.box(40, 30, 0, 1.5, 2.1, 0.062, DARK)
  const odd = survey([leaves.read('wall'), stray.read('glass')])
  assert.deepEqual({ unbacked: odd.report.unbacked, small: odd.report.small, ambiguous: odd.report.ambiguous, runs: odd.report.runs }, { unbacked: 2, small: 1, ambiguous: 1, runs: 0 })

  // A leaf on an upper floor is a panel, never a way in.
  const lifted = villa()
  for (const part of lifted.parts) if (part[0] === 'solid') part[2] += 3.21
  const none = survey(emit(lifted, ...HOME))
  assert.equal(none.report.doors, 0)
  assert.equal(none.report.panels, 2, 'both still stand against a glazed band')
  assert(none.runs.every((r) => r.elements.some((e) => e.kind === 'panel') === (r.level === 1)))
}

// ---- wall coordinates -----------------------------------------------------
{
  const soups = emit(villa(), ...AWAY, { loose: true })
  const found = survey(soups)
  const wall = soups.find((s) => s.role === 'wall')
  const { place: at, extra } = wallCoordinates(wall.points, wall.boxes, found.lotOf)
  assert.equal(at.length, wall.points.length / 3 * 4)
  assert.equal(extra.length, wall.points.length / 3 * 2)
  const lot = found.lots[0]
  for (const box of wall.boxes) {
    for (let k = 0; k < 36; k++) {
      const i = box.first + k
      const [s, t, w, h] = at.subarray(i * 4, i * 4 + 4)
      const face = Math.floor(k / 6)
      const width = face < 2 ? box.w : face < 4 ? box.d : box.w
      assert(near(w, width, 1e-3), 'the face knows its width')
      assert(near(s, 0, 2e-3) || near(s, width, 2e-3), 'a corner sits on an edge')
      if (face < 4) {
        assert(near(h, box.h, 1e-3) && (near(t, 0, 2e-3) || near(t, box.h, 2e-3)), 'a wall face runs from foot to top')
        // The foot of a face is the low corners of the box.
        assert(near(t, wall.points[i * 3 + 1] - (box.c[1] - box.h / 2), 2e-3))
      } else assert(near(h, -box.d, 1e-3), 'a cap says so with its depth')
      assert(near(extra[i * 2], lot.seed, 1e-6), 'every block of a building shares its seed')
    }
    const own = extra[box.first * 2 + 1]
    assert(own >= 0 && own < 1)
  }
  // The lone quad keeps zeros and so draws plain.
  const boxed = new Set(wall.boxes.flatMap((b) => Array.from({ length: 36 }, (_, k) => b.first + k)))
  let plain = 0
  for (let i = 0; i < wall.points.length / 3; i++)
    if (!boxed.has(i)) {
      plain++
      assert.deepEqual([...at.subarray(i * 4, i * 4 + 4)], [0, 0, 0, 0])
    }
  assert.equal(plain, 6)
  assert.equal(seedOf(1, 2, 3), seedOf(1.04, 2.04, 3), 'a seed holds within ten centimetres')
  assert.notEqual(seedOf(1, 2, 3), seedOf(1, 2.2, 3))
}

// ---- the records the engine test builds from ------------------------------
{
  const moved = survey(emit(villa(), ...AWAY, { reverse: true }))
  const fixture = {
    version: VERSION,
    note: 'Written by godot/tests/architecture.mjs --write. Invented buildings, not a place.',
    contexts: {
      villa: { runs: first.runs, doors: first.doors },
      moved: { runs: moved.runs, doors: moved.doors, from: 'villa', shift: AWAY[0].map((v, i) => v - HOME[0][i]), pivot: HOME[0], turn: AWAY[1] },
      house: { runs: other.runs, doors: other.doors },
    },
  }
  const text = JSON.stringify(fixture, null, 1) + '\n'
  if (process.argv.includes('--write')) writeFileSync(FIXTURE, text)
  assert(existsSync(FIXTURE) && readFileSync(FIXTURE, 'utf8') === text, 'architecture_fixture.json is stale. Run node godot/tests/architecture.mjs --write')
}

// ---- a generated project --------------------------------------------------
const project = process.argv.slice(2).find((a) => !a.startsWith('--'))
if (project) {
  const data = join(project, 'data')
  const out = JSON.parse(readFileSync(join(data, 'architecture.json'), 'utf8'))
  const world = JSON.parse(readFileSync(join(data, 'world.json'), 'utf8'))
  assert.equal(out.version, VERSION)
  assert.deepEqual(out.origin, world.origin)
  for (const key of ['frames', 'lights', 'plaster']) assert(out.style[key], 'the style travels with the records')
  const known = new Set(world.parts.map((p) => p.id))
  let runs = 0, framed = 0, doors = 0, walls = 0, checked = 0
  for (const [id, section] of Object.entries(out.sections)) {
    assert(known.has(id), id + ' is not a section of this world')
    runs += section.runs.length
    doors += section.doors.length
    const lots = new Set(section.runs.map((r) => r.lot))
    for (const run of section.runs) {
      assert(run.elements.length && run.elements.some((e) => e.kind === 'glass'), 'a run has glass')
      assert(run.proud >= 0.005 && run.proud <= 0.3 && run.seed >= 0 && run.seed < 1)
      assert(run.band[0] <= 1e-3 && run.band[2] <= 1e-3, 'the band reaches the first pane')
      let last = -1
      for (const e of run.elements) {
        assert(e.u[0] >= last - 0.02 && e.u[1] > e.u[0] && e.v[1] > e.v[0], 'elements run left to right without overlap')
        last = e.u[1]
        if (e.kind === 'glass') framed++
      }
    }
    for (const door of section.doors) {
      assert(lots.has(door.lot), 'a door belongs to a building with glass')
      assert(door.width >= 0.8 && door.width <= 2.7 && door.height >= 1.8 && door.recess > 0)
    }
    if (section.walls) {
      const raw = gunzipSync(readFileSync(join(data, 'architecture', id + '.bin')))
      assert.equal(raw.length, section.walls.bytes)
      assert.equal(raw.length, section.walls.vertices * 24)
      walls += section.walls.vertices
      const file = join(data, id + '.glb.bin')
      if (existsSync(file)) {
        // The wall surface the game will lay these over.
        const wall = sectionSoups(readFileSync(file), world.specs).filter((s) => s.role === 'wall')
        assert.equal(wall.length, 1)
        assert.equal(wall[0].points.length / 3, section.walls.vertices, id + ' has changed since its records were written')
        checked++
      }
    }
  }
  assert.equal(runs, out.report.runs)
  assert.equal(framed, out.report.framed)
  assert.equal(doors, out.report.doors)
  assert.equal(walls, out.report.wall_vertices)
  // Seventeen of the café and its neighbour have no band behind them, and since the houses on both sides were measured they are no longer few among many.
  const left = out.report.panes - out.report.small
  assert(left - out.report.framed <= Math.max(17, 0.02 * left), 'nearly every pane is framed')
  console.log(`Architecture records agree with ${checked} of ${Object.keys(out.sections).length} sections here: ${runs} runs, ${framed} panes, ${doors} doors`)
}
console.log('Architecture survey passed')
