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
  for (const gait of ['idle', 'walk', 'run']) {
    const c = facts.clips[`${key[0]}_${gait}`]
    const shared = c.bones.filter((n) => bones.has(n)).length
    assert(shared > 20, `${key} ${gait} shares ${shared} driven bones`)
  }
  bytes += a.glb + Object.values(a.textures).reduce((x, y) => x + y, 0)
}
// Variants join two recorded avatars with one skeleton; the player's
// default is a recorded character kept out of the street cast.
const joints = (key) => json(key + '.glb').skins[0].joints.length
for (const [key, v] of Object.entries(facts.variants)) {
  assert(facts.avatars[v.body] && facts.avatars[v.head], key + ' sources')
  assert(facts.avatars[v.body].reserved && facts.avatars[v.head].reserved, key + ' sources stay off the street')
  assert.equal(v.body[0], v.head[0], key + ' sources share a skeleton family')
  assert.equal(joints(v.body), joints(v.head), key + ' joints')
  assert.equal(statSync(`${dir}${key}_head_color.webp`).size, v.head_color)
  assert(v.keep > 1.3 && v.keep < 1.45 && v.label)
  bytes += v.head_color
}
assert(facts.variants[facts.player] || facts.avatars[facts.player], 'player default exists')
let motion = 0
for (const [key, c] of Object.entries(facts.clips)) {
  const b = readFileSync(`${dir}clip_${key}.bin`)
  assert.equal(b.length, c.bytes)
  assert.equal(b.readUInt32LE(0), c.frames)
  assert.equal(b.readUInt32LE(4), c.bones.length)
  assert.equal(b.length, 8 + c.frames * 12 + c.frames * c.bones.length * 8)
  // Gaits travel a plausible stride per cycle; idles stay put.
  if (/idle|sit/.test(key)) assert(c.travel < 0.05)
  else assert(c.travel > 1 && c.travel < 2.6, `${key} travel ${c.travel}`)
  // The root track is in place: it ends where it started.
  const end = 8 + (c.frames - 1) * 12
  for (const k of [0, 8])
    assert(Math.abs(b.readFloatLE(8 + k) - b.readFloatLE(end + k)) < 0.02, key)
  motion += b.length
}
console.log(`Rocketbox passed: ${Object.keys(facts.avatars).length} avatars, ${bytes} bytes; ${Object.keys(facts.clips).length} clips, ${motion} bytes`)
