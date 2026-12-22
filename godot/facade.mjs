// Share the browser room intersection, curtain, blind and horizon equations.
// Godot supplies eye and normal in world space and imports the scans flipped.
import { sourceBytes } from './foundation/sources.mjs'
import regionSources from './regions/malibu.json' with { type: 'json' }
import { roomShader } from '../src/windowStudy.js'
import { copyFileSync, readFileSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import assert from 'node:assert/strict'
const out = process.argv[2]
// With pane optics on, the room and the hand-added reflection are balanced
// by Atum World (architecture/pane.gdshaderinc). The renderer supplies the
// sky and the sun, so the far panorama is kept below the horizon, where
// the renderer's sky is empty, with a trace of it and of the glint above.
const blend = 'return mix(room,outside,fresnel)+glint;'
assert(roomShader.includes(blend) && roomShader.includes('float daylight=1.-dark;'))
const room = roomShader
  .slice(roomShader.indexOf('vec3 streetWindow'))
  .replace('eye*mat3(viewMatrix),N=face*mat3(viewMatrix)', 'eye,N=face')
  .replace(
    blend,
    'if(pane_optics>.5)return anka_pane_view(room,outside*(1.-.8*smoothstep(-.02,.18,ray.y)),daylight,facing)+glint*.25;\n  ' + blend,
  )
assert(room.includes('vec3 V=eye,N=face;') && !room.includes('viewMatrix'))
const shader = readFileSync('godot/malibu/facade.gdshader', 'utf8')
writeFileSync(join(out, 'facade.gdshader'), shader.replace('// ROOM', room))
// Keep the original native slot filenames for older scenery scripts.
for (const [role, slot] of Object.entries({
  roomA: 'kiara_interior',
  roomB: 'lythwood_lounge',
  surroundings: 'illovo_beach_balcony',
}))
  writeFileSync(
    join(out, 'data', slot + '.webp.bin'),
    sourceBytes(regionSources.interiors[role], role, 'src/assets'),
  )
for (const name of ['white_stucco', 'white_stucco_nor_gl']) {
  copyFileSync(
    'src/assets/' + name + '.webp',
    join(out, 'data', name + '.webp.bin'),
  )
}
