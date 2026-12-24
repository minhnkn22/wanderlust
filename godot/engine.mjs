// Offline by default. Refresh only from a named, committed engine revision.
import { createHash } from 'node:crypto'
import { execFileSync } from 'node:child_process'
import {
  existsSync,
  mkdirSync,
  readFileSync,
  realpathSync,
  readdirSync,
  unlinkSync,
  writeFileSync,
} from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import assert from 'node:assert/strict'

const here = dirname(fileURLToPath(import.meta.url))
// What the game takes from there, and where it lies here. Nothing under these is edited by hand.
export const parts = {
  'addons/anka_world': 'malibu/addons/anka_world',
  'assets/cars/model_y': 'vehicles/model_y',
  'assets/cars/defender_110': 'vehicles/defender_110',
  'assets/cars/porsche_930': 'vehicles/porsche_930',
  'assets/cars/volvo_s90': 'vehicles/volvo_s90',
  'assets/cars/vw_t1': 'vehicles/vw_t1',
  'assets/cars/wrangler_jk': 'vehicles/wrangler_jk',
  'assets/forecourt/charging_post': 'fixtures/charging_post',
  'assets/forecourt/fuel_dispenser': 'fixtures/fuel_dispenser',
  'assets/people/chairs': 'bystanders/chairs',
  'assets/people/lookout': 'bystanders/lookout',
  'assets/people/rocketbox': 'drivers',
  'assets/plants/beach': 'fixtures/beach_plants',
  'assets/sand/beach': 'fixtures/sand',
  'assets/stones/boulders': 'fixtures/boulders',
  'assets/walls/coast': 'fixtures/walls',
}
const addon = 'addons/anka_world'
const lock = join(here, 'atum-world.lock.json')
const repository = 'https://github.com/anka-ventures-labs/atum-world'
const hash = (data) => createHash('sha256').update(data).digest('hex')
function snapshot(part) {
  const root = join(here, parts[part])
  return Object.fromEntries(
    readdirSync(root, { recursive: true, withFileTypes: true })
      .filter((f) => {
        assert(
          !f.isSymbolicLink(),
          'Engine snapshots must not contain symlinks',
        )
        return f.isFile() && !f.name.endsWith('.uid')
      })
      .map((f) => {
        const path = join(f.parentPath, f.name)
        return [path.slice(root.length + 1), hash(readFileSync(path))]
      }),
  )
}
export function verifyEngine() {
  const pin = JSON.parse(readFileSync(lock))
  assert.equal(pin.version, 1)
  assert.equal(pin.repository, repository)
  assert.match(pin.commit, /^[a-f0-9]{40}$/)
  // `files` is the engine itself, `assets` the packs beside it, by their path there.
  const pinned = { [addon]: pin.files, ...pin.assets }
  for (const part in pinned)
    assert.deepEqual(
      snapshot(part),
      pinned[part],
      part + ' changed here. Contribute upstream, then refresh the pin.',
    )
  return pin.commit
}
function engineGit(path, commit, branch = 'main') {
  assert.match(commit, /^[a-f0-9]{40}$/)
  const git = (...args) =>
    execFileSync('git', ['-C', path, ...args], { maxBuffer: 64 * 1024 * 1024 })
  const url = git('remote', 'get-url', 'origin')
    .toString()
    .trim()
    .replace(/\.git$/, '')
    .replace('git@github.com:', 'https://github.com/')
  assert.equal(url, repository)
  git('check-ref-format', 'refs/heads/' + branch)
  const ref = 'refs/remotes/origin/' + branch
  try {
    git('merge-base', '--is-ancestor', commit, ref)
  } catch {
    throw Error(
      'Engine commit is not on origin/' +
        branch +
        '. Fetch origin before checking the pin.',
    )
  }
  return git
}
function update(path, commit, branch) {
  const old = existsSync(lock) ? JSON.parse(readFileSync(lock)) : { files: {} }
  if (existsSync(lock)) verifyEngine()
  const git = engineGit(path, commit, branch)
  const digests = {}
  for (const part in parts) {
    const root = join(here, parts[part])
    const last = part === addon ? old.files : old.assets?.[part]
    assert(last && existsSync(lock) || !existsSync(root), 'Unexpected unpinned engine tree ' + part)
    const files = blobs(git, commit + ':' + part)
    if (part === addon) assert(files.LICENSE && files['lab/frame.gd'])
    // Only retire files owned by the last pin. Game and editor files are never deleted.
    for (const name of Object.keys(last ?? {})) {
      if (!(name in files)) unlinkSync(join(root, name))
    }
    for (const [name, data] of Object.entries(files)) {
      mkdirSync(dirname(join(root, name)), { recursive: true })
      writeFileSync(join(root, name), data)
    }
    digests[part] = Object.fromEntries(
      Object.entries(files).map(([k, v]) => [k, hash(v)]),
    )
  }
  const { [addon]: files, ...assets } = digests
  writeFileSync(
    lock,
    JSON.stringify({ version: 1, repository, commit, files, assets }, null, 2) +
      '\n',
  )
}
function blobs(git, tree) {
  const files = Object.create(null)
  const entries = git('ls-tree', '-rz', tree)
    .toString()
    .split('\0')
    .filter(Boolean)
  for (const entry of entries) {
    const [meta, name] = entry.split('\t')
    assert.match(meta, /^100644 blob /)
    assert.match(name, /^[a-zA-Z0-9_./-]+$/)
    assert(!name.split('/').some((part) => part === '..' || part === '.'))
    files[name] = git('cat-file', 'blob', tree + '/' + name)
  }
  return files
}
if (
  process.argv[1] &&
  realpathSync(process.argv[1]) === fileURLToPath(import.meta.url)
) {
  const args = process.argv.slice(2)
  if (args[0] === 'update' && args.length === 3) update(args[1], args[2])
  else if (args[0] === 'candidate' && args.length === 4)
    update(args[1], args[2], args[3])
  else if (args[0] === 'landed' && args.length === 2)
    engineGit(args[1], verifyEngine())
  else if (args.length)
    throw Error(
      'Usage: engine.mjs [update PATH SHA | candidate PATH SHA BRANCH | landed PATH]',
    )
  console.log('Verified Atum World', verifyEngine())
}
