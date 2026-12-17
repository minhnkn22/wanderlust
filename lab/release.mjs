import assert from 'node:assert/strict'
import {
  mkdtempSync,
  mkdirSync,
  readFileSync,
  writeFileSync,
  rmSync,
  existsSync,
} from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { publish } from '../tools/release.mjs'

const tmp = mkdtempSync(join(tmpdir(), 'wanderlust-test-'))
const out = join(tmp, 'dist')
const read = (name) => readFileSync(join(out, name), 'utf8')
function release(version, incomplete = false) {
  const stage = mkdtempSync(join(tmp, 'stage-'))
  mkdirSync(join(stage, 'assets'))
  const asset = 'assets/index-' + version.padStart(8, '0')
  writeFileSync(
    join(stage, 'index.html'),
    '<script src="/' + asset + '.js"></script><link href="/' + asset + '.css">',
  )
  writeFileSync(
    join(stage, 'Wanderlust.html'),
    '<script type="module">' + version + '</script><div id="licenses"></div>',
  )
  writeFileSync(join(stage, asset + '.css'), '')
  if (!incomplete) writeFileSync(join(stage, asset + '.js'), version)
  publish(stage, out)
}
try {
  release('a')
  const a = read('Wanderlust.html')
  assert(!existsSync(join(out, 'Wanderlust-previous.html')))
  writeFileSync(join(out, 'report.html'), 'assets/index-0000000a.css')
  writeFileSync(join(out, 'assets', 'fixture.js'), 'keep')
  release('b')
  const b = read('Wanderlust.html')
  release('b')
  assert.throws(() => release('x', true), /Incomplete/)
  assert.equal(read('Wanderlust.html'), b)
  assert.equal(read('Wanderlust-previous.html'), a)
  release('c')
  assert.equal(read('Wanderlust-previous.html'), b)
  assert.equal(read('assets/fixture.js'), 'keep')
  assert.equal(read('assets/index-0000000a.css'), '')
  assert(!existsSync(join(out, 'assets/index-0000000a.js')))
  assert(!existsSync(join(out, 'assets/index-0000000b.js')))
} finally {
  rmSync(tmp, { recursive: true, force: true })
}
