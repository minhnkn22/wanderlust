// Exercise the importer entirely offline against disposable remote-tracking refs.
import assert from 'node:assert/strict'
import { execFileSync, spawnSync } from 'node:child_process'
import {
  mkdtempSync,
  cpSync,
  mkdirSync,
  writeFileSync,
  readFileSync,
  rmSync,
} from 'node:fs'
import { join } from 'node:path'
import { tmpdir } from 'node:os'
import { parts } from '../engine.mjs'
const root = mkdtempSync(join(tmpdir(), 'anka-pin-'))
const git = (...args) =>
  execFileSync('git', ['-C', root, ...args], { encoding: 'utf8' }).trim()
const run = (ok, ...args) => {
  const r = spawnSync(process.execPath, [join(root, 'engine.mjs'), ...args], {
    encoding: 'utf8',
  })
  assert.equal(r.status, ok ? 0 : 1, r.stderr)
}
try {
  cpSync(new URL('../engine.mjs', import.meta.url), join(root, 'engine.mjs'))
  git('init', '-q')
  git(
    'remote',
    'add',
    'origin',
    'https://github.com/anka-ventures-labs/atum-world.git',
  )
  const tree = join(root, 'addons/anka_world')
  mkdirSync(join(tree, 'lab'), { recursive: true })
  writeFileSync(join(tree, 'LICENSE'), 'fixture')
  writeFileSync(join(tree, 'lab/frame.gd'), 'extends RefCounted')
  for (const part of Object.keys(parts).filter((p) => p.startsWith('assets/'))) {
    mkdirSync(join(root, part), { recursive: true })
    writeFileSync(join(root, part, 'sheet.json'), '{}')
  }
  writeFileSync(join(root, 'README.md'), 'Offline importer fixture')
  git('add', 'addons', 'assets', 'README.md')
  git(
    '-c',
    'user.name=Test',
    '-c',
    'user.email=test@example.invalid',
    '-c',
    'commit.gpgsign=false',
    'commit',
    '-qm',
    'fixture',
  )
  const sha = git('rev-parse', 'HEAD')
  run(false, 'update', root, sha)
  git('update-ref', 'refs/remotes/origin/feature', sha)
  run(false, 'update', root, sha)
  run(true, 'candidate', root, sha, 'feature')
  run(false, 'landed', root)
  git('update-ref', 'refs/remotes/origin/main', sha)
  run(true, 'landed', root)
  run(true, 'update', root, sha)
  run(false, 'udpate', root, sha)
  const file = join(root, 'malibu/addons/anka_world/lab/frame.gd')
  writeFileSync(file, 'local edit')
  run(false)
  run(false, 'update', root, sha)
  assert.equal(readFileSync(file, 'utf8'), 'local edit')
  writeFileSync(file, 'extends RefCounted')
  run(true)
  writeFileSync(join(root, 'vehicles/model_y/sheet.json'), 'local edit')
  run(false)
  console.log('Engine pin checks passed')
} finally {
  rmSync(root, { recursive: true, force: true })
}
