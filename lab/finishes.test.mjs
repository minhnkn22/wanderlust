// Scanned building finishes: register, data references and the codes the
// shared shell receives. Runs without WebGL.
import assert from 'node:assert/strict'
import { readFileSync, statSync } from 'node:fs'
import { Group, MeshLambertMaterial } from 'three'
import { elevation, gable, streetTrim } from '../src/facades.js'
import { WallBatch } from '../src/wallBatch.js'
import { finishProblems, shellKind, surfaceCode } from '../src/finishCodes.js'
import facades from '../src/builder/facades.json' with { type: 'json' }
import finishes from '../src/builder/finishes.json' with { type: 'json' }
import scans from '../src/data/finishScans.json' with { type: 'json' }
import inputs from '../art/finishes-inputs.json' with { type: 'json' }

// Register: every scan in use is pinned, CC0 and converted at the recorded size.
assert.equal(finishes.version, 1)
assert.equal(inputs.license, 'CC0-1.0')
let bytes = 0
for (const [id, s] of Object.entries(finishes.surfaces)) {
  if (!s.scan) continue
  const source = inputs.scans[s.scan]
  assert.ok(source?.page.startsWith('https://polyhaven.com/a/'), id)
  assert.ok(source.authors.length && source.millimetres > 0, id)
  for (const m of Object.values(source.maps)) {
    assert.match(m.sha256, /^[0-9a-f]{64}$/)
    assert.ok(m.url.startsWith('https://dl.polyhaven.org/'))
  }
  const row = scans.scans[s.scan]
  assert.equal(row.metres, source.millimetres / 1000)
  for (const m of Object.values(row.maps)) {
    assert.equal(statSync('src/assets/' + m.file).size, m.bytes, m.file)
    assert.equal(readFileSync('src/assets/' + m.file).toString('latin1', 8, 12), 'WEBP')
    bytes += m.bytes
  }
  if (id !== 'plaster') assert.ok(row.mean.every((v) => v > 0.01 && v < 1), id)
}
assert.ok(bytes < 1_000_000, 'finish maps stay under 1 MB: ' + bytes)
assert.deepEqual(finishProblems(facades, finishes, scans), [])
const broken = structuredClone(facades)
broken.families.court.roof = 'thatch'
broken.families.sash.masonry.share = 2
assert.equal(finishProblems(broken, finishes, scans).length, 2)
assert.equal(surfaceCode(undefined), 0)
assert.equal(surfaceCode('unknown'), 0)
assert.equal(shellKind(3, 'brick'), 3 + 8 * finishes.surfaces.brick.code)

// Adding masonry to a family changes no earlier choice for any footprint.
const plain = structuredClone(facades)
for (const f of Object.values(plain.families)) delete f.masonry
let faced = 0
const total = 3000
for (let i = 0; i < total; i++) {
  const x = (i * 37.3) % 911,
    z = -(i * 11.7) % 733
  const a = elevation(x, z, { district: 'balcony' }),
    b = elevation(x, z, { district: 'balcony' }, plain)
  for (const key of ['family', 'pitch', 'seed', 'wall', 'cap', 'awning'])
    assert.equal(a[key], b[key], key)
  assert.equal(b.face, undefined)
  if (a.surface === 'brick') {
    faced++
    assert.ok(facades.families.court.masonry.walls.includes('#' + a.face.toString(16)))
  } else assert.equal(a.surface, 'plaster')
}
const share = facades.families.court.masonry.share
assert.ok(Math.abs(faced / total - share) < 0.03, 'brick share ' + faced / total)

// A second place gets brick walls and clay roofs from data alone: a moved,
// reordered pack routes an unseen district style to an edited family.
const moved = structuredClone(facades)
moved.district = { harbourside: 'tile', ...moved.district }
moved.families.tile.masonry = { share: 1, surface: 'brick', walls: ['#a87466'] }
const kinds = (mesh) => {
  const e = mesh.geometry.getAttribute('elevation')
  const out = new Set()
  for (let i = 0; i < e.count; i++) out.add(e.getZ(i))
  return out
}
for (const angle of [0, 0.9, -2.1]) {
  const style = elevation(-420, 96, { district: 'harbourside' }, moved)
  assert.equal(style.family, 'tile')
  assert.equal(style.surface, 'brick')
  assert.equal(style.roof, 'clay')
  const c = Math.cos(angle),
    s = Math.sin(angle)
  const at = (u, y, v) => [300 + u * c + v * s, y, -80 + u * s - v * c]
  const shell = new WallBatch()
  shell.wall(at(0, 0, 0), at(0, 7, 0), at(12, 7, 0), at(12, 0, 0), style, 4, 2, 0)
  shell.blank(at(12, 0, 0), at(12, 7, 0), at(12, 7, 8), at(12, 0, 8), style)
  assert.ok(gable(shell, [at(0, 7, 0), at(12, 7, 0), at(12, 7, 8), at(0, 7, 8)], style))
  streetTrim(shell, (u, y, d) => at(u * 12, y, -d), 12, 7, 2, style)
  const mesh = shell.mesh(new Group(), new MeshLambertMaterial())
  const brick = 8 * finishes.surfaces.brick.code,
    clay = 8 * finishes.surfaces.clay.code
  assert.deepEqual([...kinds(mesh)].sort((a, b) => a - b), [0, 2 + brick, brick, clay].sort((a, b) => a - b))
  // Wall colour comes from the masonry palette, trim keeps the family colour.
  const colour = mesh.geometry.getAttribute('color')
  assert.ok(Math.abs(colour.getX(0) - 0.3916) < 0.01, 'brick face colour')
}
// A batch without roof support (distant rings) still gets its gable.
const flat = { quads: 0, tris: 0, quad() { this.quads++ }, tri() { this.tris++ } }
assert.ok(gable(flat, [[0, 3, 0], [9, 3, 0], [9, 3, 6], [0, 3, 6]], elevation(1, 2, { land: 'ranch' })))
assert.deepEqual([flat.quads, flat.tris], [2, 2])
console.log('finishes ok', { bytes, brickShare: +(faced / total).toFixed(3) })
