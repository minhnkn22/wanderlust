// Compile the same wear and stall markings as the browser with the saved
// station coordinates as UVs. Reject unknown template variables.
import { readFileSync, writeFileSync, copyFileSync } from 'node:fs'
import { join } from 'node:path'
import * as layout from '../src/serviceLayout.js'
const source = readFileSync('src/forecourt.js', 'utf8')
const recipe = source
  .match(/const paving = .*?`([\s\S]*?)`/)[1]
  .replace(/\$\{(\w+)\}/g, (_, key) => {
    if (!Number.isFinite(layout[key])) throw Error('Missing ' + key)
    return Number.isInteger(layout[key])
      ? layout[key].toFixed(1)
      : String(layout[key])
  })
  .replaceAll('texture2D(', 'texture(')
  .replace('stationP.xz', 'UV')
  .replace('vColor.rg', 'vec2(0.37, 0.61)')
  // Compensate the native diffuse response before blending in road and paint.
  .replace('vec3 concrete=', 'vec3 concrete=concreteGain*')
  .replace('diffuseColor.rgb=base;', 'ALBEDO=base;')
if (!recipe.includes('concreteGain*')) throw Error('Check native slab calibration')
const folder = process.argv[2]
const template = readFileSync('godot/malibu/apron.gdshader', 'utf8')
writeFileSync(
  join(folder, 'apron.gdshader'),
  template.replace('// FORECOURT', recipe),
)
copyFileSync(
  'src/assets/brushed_concrete_diff.webp',
  join(folder, 'data/brushed_concrete_diff.webp.bin'),
)
