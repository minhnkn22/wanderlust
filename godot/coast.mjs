// The measured coast in place of the browser game's drawn one: real heights of
// sand and seabed, and real distances to the water. Both games run the same
// source. This changes src/tide.js and src/coast.js on their way into the
// native bake and shaders only. See docs/godot-coast-heights.md.
import { readFileSync } from 'node:fs'
import { inflateSync } from 'node:zlib'

const here = new URL('./regions/malibu_coast/', import.meta.url)
export const coast = JSON.parse(readFileSync(new URL('coast.json', here)))
const [across, down] = coast.size
const bytes = inflateSync(readFileSync(new URL('coast.bin', here)))
if (bytes.length !== across * down * 3) throw Error('Unexpected size of the measured coast')
// Metres from the water's edge plus 127, as tide.js has them.
export const shore = bytes.subarray(0, across * down)
// 0 at the verge to 65535 at the deepest, low byte first.
export const bed = bytes.subarray(across * down)
const fall = coast.verge - coast.deepest
const drop = -0.32 - coast.sea

function swap(source, pairs) {
  for (const [from, to] of pairs) {
    if (source.split(from).length !== 2) throw Error('Missing coast hook ' + from)
    source = source.replace(from, () => to)
  }
  return source
}
const number = (v) => v.toFixed(4)

// GLSL that both the ocean and the ground compile.
export function tideShader(source) {
  source = swap(source, [['return 2.08*smoothstep(', `return ${number(drop)}*smoothstep(`]])
  return source
}
export function beachShader(source) {
  source = swap(source, [['return -.11-(1.73+coastDrop(p.x))*h;', `return ${number(coast.verge)}-${number(fall)}*h;`]])
  if (source.split(',0).x;').length !== 5) throw Error('Missing coast hook texelFetch')
  // Two bytes for a height: one would lay the sand in steps of 3 cm.
  return source.replace(/=texelFetch\((.*?),0\)\.x;/g, '=dot(texelFetch($1,0).xy,vec2(255.,65280.)/65535.);')
}

// The browser modules, as the bake loads them.
export const modules = {
  '**/src/tide.js*': (source) =>
    swap(source, [
      ['const dist = unpack(field)', `const measured = (text) => Uint8Array.from(atob(text), (c) => c.charCodeAt(0))
const dist = measured('${Buffer.from(shore).toString('base64')}')
const depths = new Uint16Array(measured('${Buffer.from(bed).toString('base64')}').buffer)`],
      ['2.08 * T.MathUtils.smoothstep(', `${number(drop)} * T.MathUtils.smoothstep(`],
      ['-0.11 -\n    ((coastDrop(x) + 1.73) *', `${number(coast.verge)} -\n    ((${number(fall)} / 257) *`],
      ['        bed[i],\n        bed[i + 1],\n        bed[i + 1621],\n        bed[i + 1622],', '        depths[i],\n        depths[i + 1],\n        depths[i + 1621],\n        depths[i + 1622],'],
    ]),
  '**/src/coast.js*': (source) =>
    swap(source, [
      ['-0.11 - (coastDrop(x) + 1.73) * slope, t)', '-0.11 + (bedAt(x, z) + 0.11) * T.MathUtils.smoothstep(p.d, 20, 32), t)'],
    ]),
}

// Serve them changed to a page. `also` changes some of them further.
export async function measuredCoast(page, also = {}) {
  for (const [path, change] of Object.entries(modules))
    await page.route(path, async (route) => {
      const response = await route.fetch()
      const body = change(await response.text())
      await route.fulfill({ response, body: also[path]?.(body) ?? body })
    })
}
