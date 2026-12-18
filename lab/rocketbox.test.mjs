// Trial avatars: every recorded file exists at its recorded size and the
// converted meshes share one skeleton naming with the clips.
import assert from 'node:assert/strict'
import { readFileSync, statSync } from 'node:fs'
const facts = JSON.parse(readFileSync('src/data/rocketbox.json'))
const dir = 'src/assets/rocketbox/'
const json = (file) => {
  const b = readFileSync(dir + file)
  return JSON.parse(b.subarray(20, 20 + b.readUInt32LE(12)))
}
assert.match(facts.license, /^MIT/)
assert.match(readFileSync(dir + 'LICENSE.md', 'utf8'), /MIT License/)
let bytes = 0
for (const [key, a] of Object.entries(facts.avatars)) {
  assert.equal(statSync(dir + key + '.glb').size, a.glb)
  for (const [part, size] of Object.entries(a.textures))
    assert.equal(statSync(`${dir}${key}_${part}.webp`).size, size)
  const g = json(key + '.glb')
  const tris = g.meshes[0].primitives.reduce(
    (n, p) => n + g.accessors[p.indices].count / 3,
    0,
  )
  assert(tris > 5000 && tris < 12000, key + ' triangles ' + tris)
  const bones = new Set(g.nodes.map((n) => n.name))
  const clip = json(`clip_${key[0]}_walk.glb`)
  const driven = clip.animations[0].channels
    .filter((c) => c.target.path === 'rotation')
    .map((c) => clip.nodes[c.target.node].name)
  const shared = driven.filter((n) => bones.has(n)).length
  assert(shared > 20, `${key} shares ${shared} driven bones`)
  bytes += a.glb + Object.values(a.textures).reduce((x, y) => x + y, 0)
}
for (const [key, c] of Object.entries(facts.clips))
  assert.equal(statSync(`${dir}clip_${key}.glb`).size, c.glb)
console.log(`Rocketbox trial passed: ${Object.keys(facts.avatars).length} avatars, ${bytes} bytes`)
