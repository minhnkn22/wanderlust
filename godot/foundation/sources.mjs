// Inputs have to be cleared by a human before being added as bundled.
// A digest pins that reviewed local derivative. No downloads during a build.
import assert from 'node:assert/strict'
import { createHash } from 'node:crypto'
import { readFileSync } from 'node:fs'
import { join } from 'node:path'

export function sourceBytes(spec, role, assets) {
  assert.equal(
    spec.usage,
    'bundled',
    'Reference-only material cannot be shipped',
  )
  assert.equal(spec.role, role, 'Asset role mismatch')
  assert(
    ['local', 'proxy'].includes(spec.coverage),
    'Identify local or proxy coverage',
  )
  for (const key of ['id', 'credits', 'source', 'rights'])
    assert(spec[key]?.trim(), 'Missing ' + key)
  assert(/^[\w-]+\.webp$/.test(spec.file))
  const bytes = readFileSync(join(assets, spec.file))
  assert.equal(
    createHash('sha256').update(bytes).digest('hex'),
    spec.sha256,
    spec.id + ' has changed since review',
  )
  return bytes
}
