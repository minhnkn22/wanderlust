// Only transfer committed, reviewed work to the original private repository.
// Never stage files, force a branch update or create a new remote.
import { execFileSync } from 'node:child_process'
import { fileURLToPath } from 'node:url'
import assert from 'node:assert/strict'

const cwd = fileURLToPath(new URL('../', import.meta.url))
const repo = 'minhnkn22/wanderlust'
const ref = 'refs/heads/main'
const options = { cwd, encoding: 'utf8', stdio: ['ignore', 'pipe', 'inherit'] }
const git = (...args) => execFileSync('git', args, options).trim()
const urls = git('remote', 'get-url', '--push', '--all', 'origin').split('\n')
const approved = [
  'https://github.com/' + repo,
  'https://github.com/' + repo + '.git',
]
assert(
  urls.length === 1 && approved.includes(urls[0]),
  'Expected the private Wanderlust HTTPS origin',
)
assert.equal(
  git('symbolic-ref', 'HEAD'),
  ref,
  'Switch to the reviewed main branch',
)
assert(
  !git('status', '--porcelain'),
  'Review and commit outstanding files before backing up',
)
for (const file of [
  'PROJECT_STATE.md',
  'DEVELOPMENT_LOG.md',
  'VISION.md',
  'AGENTS.md',
  'src/assets/driver.bin',
]) {
  git('cat-file', '-e', 'HEAD:' + file)
}
const head = git('rev-parse', 'HEAD')
const read = () => git('ls-remote', urls[0], ref).split(/\s/)[0]
const metadata = JSON.parse(
  execFileSync(
    'gh',
    ['api', '--hostname', 'github.com', 'repos/' + repo],
    options,
  ),
)
assert(
  metadata.id === 1500665924 &&
    metadata.private === true &&
    metadata.visibility === 'private' &&
    metadata.full_name === repo,
  'Cannot verify the private backup destination',
)
const remote = read()
if (process.argv.includes('--check')) {
  assert.equal(remote, head, 'GitHub does not match the current commit')
} else if (remote !== head) {
  assert(metadata.permissions?.push, 'No verified write access')
  assert(
    remote,
    'Remote main is missing. Check the repository before continuing.',
  )
  git('fetch', '--no-tags', 'origin', ref)
  git('merge-base', '--is-ancestor', 'FETCH_HEAD', head)
  git('push', 'origin', head + ':' + ref)
}
assert.equal(read(), head, 'Remote verification failed')
console.log(
  'Verified private main at https://github.com/' + repo + '/commit/' + head,
)
