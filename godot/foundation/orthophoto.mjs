// Axis-aligned, sample-centred sRGB terrain surveys. Rows can advance in
// either direction. The image is never vertically flipped after import.
import assert from 'node:assert/strict'
import { sourceBytes } from './sources.mjs'
import { writeFileSync } from 'node:fs'
import { join } from 'node:path'

export function registration(spec, dimensions) {
  assert.equal(spec.frame, 'route-xz-metres')
  const { firstSample: first, lastSample: last, spacing } = spec
  for (const pair of [first, last, spacing, dimensions])
    assert(
      Array.isArray(pair) && pair.length === 2 && pair.every(Number.isFinite),
    )
  const span = dimensions.map((n, i) => {
    assert(Number.isInteger(n) && n > 1 && spacing[i] > 0)
    const size = last[i] - first[i]
    assert(
      Math.abs(Math.abs(size) - (n - 1) * spacing[i]) < 1e-5,
      'Grid extent mismatch',
    )
    return size
  })
  return [...first, ...span]
}

export function bakeSurvey(spec, assets, out) {
  const bytes = sourceBytes(spec, 'terrain-color', assets)
  // Narrow format used by the existing terrain assets. Reject other WebP
  // containers instead of guessing their resolution.
  assert.equal(bytes.toString('ascii', 0, 4), 'RIFF')
  assert.equal(bytes.toString('ascii', 8, 16), 'WEBPVP8 ')
  assert.equal(bytes.readUInt32LE(4) + 8, bytes.length)
  assert.equal(bytes.readUIntLE(23, 3), 0x2a019d)
  const dimensions = [26, 28].map((i) => bytes.readUInt16LE(i) & 0x3fff)
  const rect = registration(spec, dimensions)
  for (const pair of [spec.vergeFade, spec.distanceFade, spec.strength])
    assert(
      pair.length === 2 &&
        pair.every(Number.isFinite) &&
        pair[0] >= 0 &&
        pair[1] > pair[0],
    )
  assert(spec.strength[1] <= 1)
  const meta = { ...spec, dimensions, rect }
  writeFileSync(join(out, 'ground-survey.webp.bin'), bytes)
  writeFileSync(join(out, 'ground-survey.json'), JSON.stringify(meta))
  return meta
}
