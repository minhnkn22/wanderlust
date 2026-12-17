// Stage the playable game independently of comparison galleries. A failed
// compiler, offline pack or lab report must leave the previous game playable.
import { execFileSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import {
  existsSync,
  linkSync,
  mkdirSync,
  mkdtempSync,
  readFileSync,
  readdirSync,
  renameSync,
  rmSync,
  unlinkSync,
} from 'node:fs'
import { join, resolve } from 'node:path'
import { pathToFileURL } from 'node:url'

const current = 'Wanderlust.html'
const previous = 'Wanderlust-previous.html'
const entry = 'index.html'
const digest = (path) =>
  createHash('sha256').update(readFileSync(path)).digest('hex')
const bundle = /^index-[\w-]{8}\.(js|css)$/

export function publish(stage, out) {
  const html = readFileSync(join(stage, entry), 'utf8')
  const standalone = readFileSync(join(stage, current), 'utf8')
  const assets = [...html.matchAll(/(?:src|href)="\/assets\/([^"]+)"/g)].map(
    (m) => m[1],
  )
  if (
    !assets.some((a) => a.endsWith('.js')) ||
    !assets.some((a) => a.endsWith('.css')) ||
    !assets.every((a) => existsSync(join(stage, 'assets', a))) ||
    !standalone.includes('<script type="module">') ||
    !standalone.includes('id="licenses"') ||
    standalone.includes('crossorigin src="/assets/')
  ) {
    throw new Error('Incomplete game build')
  }

  const live = join(out, current)
  const rotate =
    existsSync(live) && digest(live) !== digest(join(stage, current))
  // Files are on the same filesystem. Atomic renames leave the old copy
  // intact while the new game and its assets are being generated.
  function install(from, to) {
    mkdirSync(to, { recursive: true })
    for (const file of readdirSync(from, { withFileTypes: true })) {
      if (from === stage && [entry, current, previous].includes(file.name))
        continue
      const src = join(from, file.name)
      const dst = join(to, file.name)
      if (file.isDirectory()) install(src, dst)
      else renameSync(src, dst)
    }
  }
  install(stage, out)
  if (rotate) {
    linkSync(live, join(stage, previous))
    renameSync(join(stage, previous), join(out, previous))
  }
  renameSync(join(stage, current), live)
  renameSync(join(stage, entry), join(out, entry))

  // Only retire generated entry chunks. Preserve assets used by any HTML
  // report as well as the game, and leave unrelated files alone.
  const keep = new Set(assets)
  for (const file of readdirSync(out, { recursive: true })) {
    if (!file.endsWith('.html')) continue
    const refs = readFileSync(join(out, file), 'utf8').matchAll(
      /index-[\w-]{8}\.(?:js|css)\b/g,
    )
    for (const [name] of refs) keep.add(name)
  }
  const dir = join(out, 'assets')
  const retired = readdirSync(dir).filter(
    (name) => bundle.test(name) && !keep.has(name),
  )
  for (const name of retired) unlinkSync(join(dir, name))
  console.log(
    'Published Wanderlust. Rotated rollback:',
    rotate,
    'Retired chunks:',
    retired.length,
  )
}

if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  const stage = mkdtempSync(resolve('.release-'))
  try {
    const { build } = await import('vite')
    await build({ build: { outDir: stage } })
    execFileSync(process.execPath, ['standalone.mjs', stage], {
      stdio: 'inherit',
    })
    mkdirSync('dist', { recursive: true })
    execFileSync('npm', ['run', 'build:reports'], { stdio: 'inherit' })
    publish(stage, 'dist')
  } finally {
    rmSync(stage, { recursive: true, force: true })
  }
}
