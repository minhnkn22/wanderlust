// Use copies of generated projects so the standard 15 release views stay intact.
import { copyFileSync, mkdirSync, readFileSync } from 'node:fs'
import { execFileSync } from 'node:child_process'
import { join, resolve } from 'node:path'
import assert from 'node:assert/strict'
const poses = 'records/runs/engines/architecture/views.json'
const [before, after, dest] = process.argv.slice(2).map((p) => resolve(p))
assert(
  before && after && dest && before !== after,
  'Expected two scratch projects and a new output directory',
)
mkdirSync(dest)
function capture(project, name) {
  const out = join(dest, name)
  mkdirSync(out)
  const views = join(project, 'data/views.json')
  const backup = join(dest, name + '-original.json')
  copyFileSync(views, backup)
  try {
    copyFileSync(poses, views)
    execFileSync(
      process.env.GODOT || 'godot',
      [
        '--path',
        project,
        '--audio-driver',
        'Dummy',
        '--quit-after',
        '250',
        '--',
        '--capture',
        out,
      ],
      { stdio: 'inherit' },
    )
    return JSON.parse(readFileSync(join(out, 'metrics.json')))
  } finally {
    copyFileSync(backup, views)
  }
}
const a = capture(before, 'previous')
const b = capture(after, 'combined')
for (const { id } of JSON.parse(readFileSync(poses))) {
  for (const key of ['camera', 'fov', 'tiles', 'primitives'])
    assert.deepEqual(a[id][key], b[id][key], id + ' ' + key)
  console.log(id, 'draw call change', b[id].calls - a[id].calls)
}
