// Upgrade a copy of the retained v1 cache without re-exporting the world.
// The 8fe2a3a PNG decodes identically to the source scan. Unknown encodings
// need a fresh export, never guess from a material name or texture index.
import assert from 'node:assert/strict'
import { createHash } from 'node:crypto'
import {
  copyFileSync,
  cpSync,
  mkdirSync,
  readFileSync,
  writeFileSync,
} from 'node:fs'
import { join } from 'node:path'

const source = process.env.MALIBU_CACHE
const out = process.argv[2]
assert(
  source && out,
  'MALIBU_CACHE=<legacy> node godot/coastal-rock.mjs <new directory>',
)
const world = JSON.parse(readFileSync(join(source, 'world.json')))
assert.equal(world.version, 1)
const specs = Object.values(world.specs)
const legacy = specs.filter((s) => {
  if (s.kind !== 'solid' || !s.map?.endsWith('.png') || s.vertex || s.unlit)
    return false
  const bytes = readFileSync(join(source, s.map))
  return (
    createHash('sha256').update(bytes).digest('hex') ===
    '36b4e5fd9f508d911f510f1cee6c2f2f867a99651f868cbae33ec17dd34a52ae'
  )
})
assert.equal(
  legacy.length,
  1,
  'Expected one legacy reef scan. Check for an updated export.',
)
const [rock] = legacy
const old = join(source, rock.map)
assert.equal(specs.filter((s) => s.map === rock.map).length, 1)
mkdirSync(out)
cpSync(source, out, { recursive: true, filter: (path) => path !== old })
function scan(suffix) {
  const file = 'coast_rocks_02' + suffix + '.webp'
  copyFileSync(join('src/assets', file), join(out, file))
  return file
}
Object.assign(rock, {
  kind: 'coastalRock',
  map: scan(''),
  normalMap: scan('_n'),
  normalScale: 1,
  roughnessMap: null,
})
writeFileSync(join(out, 'world.json'), JSON.stringify(world))
console.log('Staged coastal rock scans in', out)
