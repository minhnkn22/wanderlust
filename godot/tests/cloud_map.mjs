// The sky shader reads cloud from colour saturation. Lossy WebP stores
// colour in coarse blocks, which appear in play as square patches of cloud.
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'

export const lossless = (webp) =>
  webp.toString('latin1', 0, 4) === 'RIFF' &&
  webp.toString('latin1', 8, 12) === 'WEBP' &&
  webp.includes('VP8L', 12, 'latin1') &&
  !webp.includes('VP8 ', 12, 'latin1')

const { sky } = JSON.parse(readFileSync('godot/regions/malibu.json', 'utf8'))
const old = 'src/assets/kloofendal_48d_partly_cloudy_puresky.webp'
assert(!lossless(readFileSync(old)), 'the lossy browser map must be caught')
assert(
  lossless(readFileSync(`src/assets/${sky.skyDay.file}`)),
  'the native cloud map must be lossless. Run art/pacific/cloud-map.sh',
)
console.log('Cloud map is lossless')
