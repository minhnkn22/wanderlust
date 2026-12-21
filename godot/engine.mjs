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
const root = join(here, 'malibu/addons/anka_world')
const lock = join(here, 'anka-world.lock.json')
const repository = 'https://github.com/anka-ventures-labs/anka-world'
const hash = (data) => createHash('sha256').update(data).digest('hex')
function snapshot() {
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
  assert.deepEqual(
    snapshot(),
    pin.files,
    'Engine snapshot changed. Contribute upstream, then refresh the pin.',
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
  if (existsSync(lock)) verifyEngine()
  else assert(!existsSync(root), 'Unexpected unpinned engine tree')
  const git = engineGit(path, commit, branch)
  const tree = commit + ':addons/anka_world'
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
  assert(files.LICENSE && files['lab/frame.gd'])
  const old = existsSync(lock) ? JSON.parse(readFileSync(lock)).files : {}
  // Only retire files owned by the last pin. Game and editor files are never deleted.
  for (const name of Object.keys(old)) {
    if (!(name in files)) unlinkSync(join(root, name))
  }
  for (const [name, data] of Object.entries(files)) {
    mkdirSync(dirname(join(root, name)), { recursive: true })
    writeFileSync(join(root, name), data)
  }
  const digests = Object.fromEntries(
    Object.entries(files).map(([k, v]) => [k, hash(v)]),
  )
  writeFileSync(
    lock,
    JSON.stringify(
      { version: 1, repository, commit, files: digests },
      null,
      2,
    ) + '\n',
  )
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
  console.log('Verified Anka World', verifyEngine())
}
