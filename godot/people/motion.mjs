// Convert captured Rocketbox clips (MIT) with their root motion for the
// native transfer into and out of a vehicle. The browser never loads them.
//   node godot/people/motion.mjs <folder of FBX files> <FBX2glTF binary>
// Each .bin holds uint32 frames, uint32 bones, float32 root[frames*3] in
// metres and int16 quaternion[frames*bones*4], like src/assets/rocketbox.
// Nothing is removed from the root, unlike the looping gaits there. Only the
// body is kept: the game solves its own hands and faces.
import assert from 'node:assert/strict'
import { createHash } from 'node:crypto'
import { execFileSync } from 'node:child_process'
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'

const [source, tool] = process.argv.slice(2)
const here = new URL('./motion/', import.meta.url)
const list = JSON.parse(readFileSync(new URL('sources.json', here)))
const scratch = mkdtempSync(join(tmpdir(), 'motion-'))
const digest = (bytes) => createHash('sha256').update(bytes).digest('hex')

function convert(name, clip) {
  const file = clip.path.split('/').pop()
  const input = readFileSync(join(source, file))
  if (clip.sha256) assert.equal(digest(input), clip.sha256, file)
  const out = join(scratch, name)
  execFileSync(tool, ['--binary', '-i', join(source, file), '-o', out], { stdio: 'ignore' })
  const bytes = readFileSync(out + '.glb')
  const length = bytes.readUInt32LE(12)
  const gltf = JSON.parse(bytes.toString('utf8', 20, 20 + length))
  const blob = bytes.subarray(28 + length)
  const read = (index) => {
    const a = gltf.accessors[index]
    const view = gltf.bufferViews[a.bufferView]
    const size = { SCALAR: 1, VEC3: 3, VEC4: 4 }[a.type]
    const start = blob.byteOffset + (view.byteOffset ?? 0) + (a.byteOffset ?? 0)
    return new Float32Array(blob.buffer.slice(start, start + a.count * size * 4))
  }
  const animation = gltf.animations[0]
  const channels = animation.channels.map(({ sampler, target }) => ({
    bone: gltf.nodes[target.node].name,
    path: target.path,
    times: read(animation.samplers[sampler].input),
    values: read(animation.samplers[sampler].output),
  }))
  const duration = Math.max(...channels.map((c) => c.times.at(-1)))
  const frames = Math.round(duration * list.rate) + 1
  const sample = ({ times, values }, size, t) => {
    let i = 0
    while (i < times.length - 2 && times[i + 1] < t) i++
    const k = times.length < 2 ? 0 : Math.min(1, Math.max(0, (t - times[i]) / (times[i + 1] - times[i])))
    const a = values.subarray(i * size, i * size + size)
    const b = times.length < 2 ? a : values.subarray((i + 1) * size, (i + 2) * size)
    const sign = size === 4 && a.reduce((d, x, j) => d + x * b[j], 0) < 0 ? -1 : 1
    const v = Array.from(a, (x, j) => x * (1 - k) + sign * b[j] * k)
    const norm = size === 4 ? Math.hypot(...v) : 1
    return v.map((x) => x / norm)
  }
  const turns = list.bones.map((bone) =>
    channels.find((c) => c.path === 'rotation' && c.bone.replaceAll(' ', '_') === bone),
  )
  assert(turns.every(Boolean), 'Missing body bone in ' + file)
  const root = channels.find((c) => c.path === 'translation' && c.bone === 'Bip01')
  const data = Buffer.alloc(8 + frames * (12 + turns.length * 8))
  data.writeUInt32LE(frames, 0)
  data.writeUInt32LE(turns.length, 4)
  let at = 8
  const times = Array.from({ length: frames }, (_, i) => (i / (frames - 1)) * duration)
  for (const t of times) for (const x of sample(root, 3, t)) at = data.writeFloatLE(x, at)
  for (const t of times)
    for (const c of turns) for (const x of sample(c, 4, t)) at = data.writeInt16LE(Math.round(x * 32767), at)
  writeFileSync(new URL(name + '.bin', here), data)
  Object.assign(clip, {
    sha256: digest(input),
    duration: Number(duration.toFixed(4)),
    frames,
    bytes: data.length,
  })
  console.log(name, clip.duration, frames, data.length)
}
try {
  for (const [name, clip] of Object.entries(list.clips)) convert(name, clip)
} finally {
  rmSync(scratch, { recursive: true })
}
writeFileSync(new URL('sources.json', here), JSON.stringify(list, null, 1) + '\n')
