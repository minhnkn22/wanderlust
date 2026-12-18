// Baked trees: pinned inputs, the generated register, the packed mesh and
// atlases, and the renderer-independent placement rules. Runs without WebGL.
import assert from 'node:assert/strict'
import { createHash } from 'node:crypto'
import { readFileSync } from 'node:fs'
import { inflateSync } from 'node:zlib'
import {
  NEAR_TREES,
  nearTrees,
  streetTreeKind,
  treeBlock,
  treeSize,
  treeSpecies,
  validateTrees,
} from '../src/builder/trees.js'
import pack from '../src/builder/trees.json' with { type: 'json' }
import baked from '../src/data/trees.json' with { type: 'json' }
import inputs from '../art/trees/inputs.json' with { type: 'json' }
import sm from '../src/builder/districts/sm.json' with { type: 'json' }

// Register and provenance.
assert.equal(pack.version, 1)
assert.deepEqual(validateTrees(), [])
const broken = structuredClone(pack.species)
broken.jacaranda.model = 'oak'
broken.Bad = { ...pack.species.jacaranda, height: [9, 4], plate: 7, evidence: '' }
assert.equal(validateTrees(broken).length, 5)
assert.equal(treeSpecies('oak'), undefined)
assert.equal(treeSize(2, 6), undefined)

for (const [id, row] of Object.entries(baked)) {
  const source = inputs.trees[id]
  assert.ok(source, id + ' has pinned inputs')
  assert.match(source.license, /^CC0/)
  assert.ok(source.page.startsWith('https://polyhaven.com/a/'))
  for (const f of source.files) {
    assert.match(f.sha256, /^[0-9a-f]{64}$/)
    assert.ok(f.url.startsWith('https://dl.polyhaven.org/'))
    assert.ok(f.bytes > 0)
  }
  assert.equal(row.license, source.license)
  assert.equal(row.version, 1)

  // Outputs are the files the register describes, and they are small.
  let bytes = 0
  for (const [name, o] of Object.entries(row.outputs)) {
    const file = readFileSync('src/assets/trees/' + name)
    assert.equal(file.length, o.bytes, name)
    assert.equal(createHash('sha256').update(file).digest('hex'), o.sha256, name)
    if (name.endsWith('.webp')) assert.equal(file.toString('latin1', 8, 12), 'WEBP')
    bytes += o.bytes
  }
  assert.ok(bytes < 1_000_000, id + ' stays under 1 MB: ' + bytes)
  assert.ok(row.triangles <= 4000, id + ' is a few thousand triangles')
  assert.ok(row.source.triangles > 200 * row.triangles)

  // The mesh kit stream: a card model with wood first, and a stand-in.
  const data = inflateSync(readFileSync('src/assets/trees/' + id + '.bin')),
    blocks = {}
  for (let p = 0; p < data.length; ) {
    const role = data.toString('latin1', p, p + 24).split('\0')[0],
      n = data.readUInt32LE(p + 24),
      count = data.readUInt32LE(p + 28)
    p += 32
    const position = [],
      uv = []
    for (let i = 0; i < n; i++, p += 16) {
      for (let k = 0; k < 3; k++) position.push(data.readInt16LE(p + k * 2) / 600)
      for (let k = 0; k < 2; k++) uv.push(data.readInt16LE(p + 12 + k * 2) / 15000)
    }
    const index = []
    for (let i = 0; i < count; i++, p += 2) index.push(data.readUInt16LE(p))
    blocks[role] = { n, position, uv, index }
  }
  assert.deepEqual(Object.keys(blocks), ['near', 'far'])
  const { near, far } = blocks
  assert.equal(near.index.length / 3, row.triangles)
  assert.equal(near.n, row.wood.vertices + row.cards.count * 4)
  assert.equal(row.wood.triangles + row.cards.triangles, row.triangles)
  assert.deepEqual([far.n, far.index.length], [8, 12])
  for (const b of [near, far]) {
    assert.ok(b.index.every((i) => i < b.n))
    assert.ok(b.uv.every((v) => v >= 0 && v <= 1))
    for (let i = 0; i < b.position.length; i++)
      assert.ok(
        b.position[i] >= row.bounds.min[i % 3] - 2 &&
          b.position[i] <= row.bounds.max[i % 3] + 2,
      )
  }
  // The trunk foot is the planting point; wood stays in the bark cells and
  // cards stay out of them.
  const feet = []
  for (let i = 0; i < row.wood.vertices; i++)
    if (near.position[i * 3 + 1] < 0.3) feet.push(Math.hypot(near.position[i * 3], near.position[i * 3 + 2]))
  assert.ok(feet.length > 3 && Math.max(...feet) < row.footRadius * 2 + 0.2)
  const { grid, barkCells } = inputs.trees[id].settings
  for (let i = 0; i < near.n; i++) {
    const inBark = near.uv[i * 2] > 1 - barkCells / grid && near.uv[i * 2 + 1] > 1 - 1 / grid
    assert.equal(inBark, i < row.wood.vertices, 'vertex ' + i)
  }
  assert.ok(row.stemRadius > 0.1 && row.stemRadius < row.footRadius)
  assert.equal(row.cards.textures, inputs.trees[id].settings.textures * 2)
}

// Sizes: one record drives scale, collision stem and crown reach.
const small = treeSize('jacaranda', 3),
  big = treeSize('jacaranda', 30),
  mid = treeSize('jacaranda', 6.5)
assert.equal(small.height, pack.species.jacaranda.height[0])
assert.equal(big.height, pack.species.jacaranda.height[1])
assert.ok(mid.height > small.height && mid.height < big.height)
assert.ok(Math.abs(mid.scale * baked.jacaranda.height - mid.height) < 1e-9)
assert.ok(mid.stem > 0.2 && mid.stem < 0.6 && mid.reach > 3 && mid.reach < 8)

// Street-tree rule: decided by position alone, so it survives reordering and
// leaves a region without the key untouched.
const rule = sm.streetTrees
assert.ok(treeSpecies(rule.species), 'Santa Monica names a registered species')
assert.ok(rule.speciesShare > 0 && rule.speciesShare <= 1)
assert.equal(streetTreeKind(undefined, 10, 20, 3), 3)
assert.equal(streetTreeKind({ spacing: 17 }, 10, 20, 2), 2)
const points = Array.from({ length: 4000 }, (_, i) => [2000 + (i % 80) * 17.3, 300 + Math.floor(i / 80) * 41.7])
const kinds = points.map(([x, z]) => streetTreeKind(rule, x, z, 1))
const share = kinds.filter((k) => k === rule.species).length / kinds.length
assert.ok(Math.abs(share - rule.speciesShare) < 0.05, 'share ' + share)
assert.deepEqual(points.toReversed().map(([x, z]) => streetTreeKind(rule, x, z, 1)), kinds.toReversed())
assert.ok(kinds.every((k) => k === rule.species || k === 1))
// A second, moved region with its own data-only rule.
const other = { species: 'jacaranda', speciesShare: 0.25 }
const moved = points.map(([x, z]) => streetTreeKind(other, x - 557031, z + 704244, 0))
const quarter = moved.filter((k) => k === 'jacaranda').length / moved.length
assert.ok(Math.abs(quarter - 0.25) < 0.05, 'share ' + quarter)

// Card models: nearest first, capped, steady at the boundary, and the same
// trees wherever the block sits and however its list is ordered.
const row = Array.from({ length: 200 }, (_, i) => ({ id: i, x: (i % 20) * 9, z: Math.floor(i / 20) * 14 }))
const shown = nearTrees(row, 40, 30, 45)
assert.ok(shown.length > 10 && shown.length <= NEAR_TREES)
const dist = (i, list = row, ex = 40, ez = 30) => Math.hypot(list[i].x - ex, list[i].z - ez)
assert.ok(shown.every((i) => dist(i) < 45))
assert.ok(shown.every((i, n) => !n || dist(shown[n - 1]) <= dist(i)))
assert.equal(nearTrees(row, 90, 60, 300).length, NEAR_TREES)
assert.equal(nearTrees(row, 90, 60, 300, [], 5).length, 5)
assert.deepEqual(nearTrees(row, 5000, 5000, 45), [])
const edge = [{ x: 47, z: 0 }]
assert.deepEqual(nearTrees(edge, 0, 0, 45), [])
assert.deepEqual(nearTrees(edge, 0, 0, 45, [0]), [0])
assert.deepEqual(nearTrees([{ x: 50, z: 0 }], 0, 0, 45, [0]), [])
const shifted = row.toReversed().map((t) => ({ ...t, x: t.x - 557031, z: t.z + 704244 }))
assert.deepEqual(
  nearTrees(shifted, 40 - 557031, 30 + 704244, 45).map((i) => shifted[i].id).sort((a, b) => a - b),
  shown.map((i) => row[i].id).sort((a, b) => a - b),
)
assert.notEqual(treeBlock(0, 0), treeBlock(-1, 0))
assert.equal(treeBlock(10, 10), treeBlock(900, 1200))
console.log('Baked trees:', Object.keys(baked).join(', '), '·', baked.jacaranda.triangles, 'triangles ·',
  Object.values(baked.jacaranda.outputs).reduce((a, o) => a + o.bytes, 0), 'bytes')
