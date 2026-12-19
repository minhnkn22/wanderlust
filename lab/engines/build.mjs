import { course } from './course.mjs'
import { lights } from './lighting.mjs'
import { createHash } from 'node:crypto'
import { native } from './native.mjs'
import { gzipSync } from 'node:zlib'
import {
  readFileSync,
  cpSync,
  mkdtempSync,
  rmSync,
  readdirSync,
  statSync,
  writeFileSync,
} from 'node:fs'
import { resolve, join } from 'node:path'
import { execFileSync } from 'node:child_process'
import { build } from 'vite'
const godot = process.env.GODOT || 'godot'
const engine = execFileSync(godot, ['--version'], { encoding: 'utf8' }).trim()
const stage = mkdtempSync(resolve('.release-compare-')),
  project = join(stage, 'game'),
  out = join(stage, 'www')
const run = (...args) =>
  execFileSync(godot, ['--headless', '--path', project, ...args], {
    stdio: 'inherit',
  })
try {
  cpSync('lab/engines/godot', project, {
    recursive: true,
    filter: (path) => !/(driver|native)\.gd$/.test(path),
  })
  if (process.env.SCENE_CACHE)
    cpSync(process.env.SCENE_CACHE, out, { recursive: true })
  else
    execFileSync(process.execPath, ['lab/engines/extract.mjs', out], {
      stdio: 'inherit',
    })
  const replay = course(
    JSON.parse(readFileSync(join(out, 'layout.json'))),
    lights,
  )
  const hash = createHash('sha256').update(JSON.stringify(replay))
  for (const name of ['street', 'walker', 'guest', 'local', 'vehicle'])
    hash.update(readFileSync(join(out, name + '.glb')))
  replay.hash = hash.digest('hex').slice(0, 20)
  writeFileSync(join(out, 'course.json'), JSON.stringify(replay))
  run('--import')
  run('--export-release', 'Web', join(out, 'godot.html'))
  await build({
    configFile: false,
    root: 'lab/engines/web',
    base: './',
    build: { outDir: out, emptyOutDir: false, assetsInlineLimit: 0 },
  })
  for (const name of [
    'street.glb',
    'vehicle.glb',
    'walker.glb',
    'guest.glb',
    'local.glb',
    'layout.json',
    'godot.wasm',
    'godot.pck',
    'godot.js',
    'godot.html',
  ])
    if (!statSync(join(out, name)).size) throw Error(name)
  const size = (file) => statSync(join(out, file)).size
  const sum = (files) => files.reduce((a, f) => a + size(f), 0)
  const stats = {
    engine,
    scene: sum([
      'street.glb',
      'vehicle.glb',
      'walker.glb',
      'guest.glb',
      'local.glb',
      'layout.json',
    ]),
    godot: sum(['godot.wasm', 'godot.pck', 'godot.js', 'godot.html']),
    three: sum(
      readdirSync(join(out, 'assets'))
        .filter((f) => f.startsWith('three-') && f.endsWith('.js'))
        .map((f) => 'assets/' + f),
    ),
  }
  const packed = [
    'street.glb',
    'vehicle.glb',
    'walker.glb',
    'guest.glb',
    'local.glb',
    'godot.wasm',
  ]
  for (const f of packed)
    writeFileSync(
      join(out, f + '.bin'),
      gzipSync(readFileSync(join(out, f)), { level: 7 }),
    )
  stats.packedScene = sum(packed.slice(0, -1).map((f) => f + '.bin'))
  stats.packedWasm = size('godot.wasm.bin')
  if (
    !readFileSync(join(out, 'godot.html'), 'utf8').includes('runtime.js') ||
    !stats.three
  )
    throw Error('Unexpected engine build')
  console.log(stats)
  writeFileSync(join(out, 'sizes.json'), JSON.stringify(stats))
  writeFileSync(
    join(out, 'NOTICES.txt'),
    [
      'dist/NOTICES.txt',
      'src/assets/rocketbox/LICENSE.md',
      'node_modules/three/LICENSE',
      'node_modules/@fontsource/barlow/LICENSE',
      'node_modules/@fontsource-variable/inter/LICENSE',
    ]
      .map((f) => readFileSync(f, 'utf8'))
      .join('\n\n'),
  )
  cpSync(out, 'dist/compare', { recursive: true })
  if (process.env.NATIVE_OUT)
    native('lab/engines/godot', out, resolve(process.env.NATIVE_OUT), godot)
} finally {
  rmSync(stage, { recursive: true, force: true })
}
