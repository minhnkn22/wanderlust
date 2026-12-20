// Share the browser room intersection, curtain, blind and horizon equations.
// Godot supplies eye and normal in world space and imports the scans flipped.
import { roomShader } from '../src/windowStudy.js'
import { copyFileSync, readFileSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import assert from 'node:assert/strict'
const out = process.argv[2]
const room = roomShader
  .slice(roomShader.indexOf('vec3 streetWindow'))
  .replace('eye*mat3(viewMatrix),N=face*mat3(viewMatrix)', 'eye,N=face')
assert(room.includes('vec3 V=eye,N=face;') && !room.includes('viewMatrix'))
const shader = readFileSync('godot/malibu/facade.gdshader', 'utf8')
writeFileSync(join(out, 'facade.gdshader'), shader.replace('// ROOM', room))
for (const name of [
  'kiara_interior',
  'lythwood_lounge',
  'illovo_beach_balcony',
  'white_stucco',
  'white_stucco_nor_gl',
]) {
  copyFileSync(
    'src/assets/' + name + '.webp',
    join(out, 'data', name + '.webp.bin'),
  )
}
