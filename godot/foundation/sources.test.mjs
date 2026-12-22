import assert from 'node:assert/strict'
import { mkdtempSync, rmSync, readFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { inflateSync } from 'node:zlib'
import pack from '../regions/malibu.json' with { type: 'json' }
import { bakeSurvey, registration } from './orthophoto.mjs'
import { sourceBytes } from './sources.mjs'

const out = mkdtempSync(join(tmpdir(), 'survey-test-'))
try {
  const assets = 'src/assets'
  const spec = pack.terrain
  const survey = bakeSurvey(spec, assets, out)
  assert.deepEqual(survey.dimensions, [3241, 941])
  // Both the colour image and the existing LiDAR field cover the same samples.
  const height = inflateSync(readFileSync(join(assets, 'pch.bin')))
  assert.equal(height.length, 3241 * 941 * 2)
  assert.deepEqual(survey.rect, [-19000, -3980, 6480, 1880])
  const moved = {
    ...spec,
    firstSample: [10, 50],
    lastSample: [19, 30],
    spacing: [3, 5],
  }
  assert.deepEqual(registration(moved, [4, 5]), [10, 50, 9, -20])
  assert.throws(() => registration(moved, [5, 5]), /extent/)
  assert.throws(
    () => bakeSurvey({ ...spec, sha256: '0'.repeat(64) }, assets, out),
    /changed/,
  )
  assert.throws(() => bakeSurvey({ ...spec, strength: [0, 2] }, assets, out))
  assert.throws(() => bakeSurvey({ ...spec, rights: '' }, assets, out))
  for (const entry of pack.reference)
    assert.throws(
      () => sourceBytes(entry, entry.role, assets),
      /Reference-only/,
    )
  for (const [key, item] of Object.entries({
    ...pack.sky,
    ...pack.interiors,
  })) {
    sourceBytes(item, key, assets)
    assert.throws(() => sourceBytes(item, 'terrain-color', assets), /role/)
  }
  console.log(
    'Malibu ortho + elevation, reversed unequal-spacing grid, eight panorama slots and rejection cases passed',
  )
} finally {
  rmSync(out, { recursive: true, force: true })
}
