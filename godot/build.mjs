// The source checkout stays clean. The browser and standalone game in dist
// are never touched by this optional native target.
import { coast, id } from './coast.mjs'
import { id as lot } from './lot.mjs'
import {
  mkdirSync,
  cpSync,
  rmSync,
  readdirSync,
  existsSync,
  writeFileSync,
  readFileSync,
  statSync,
  copyFileSync,
} from 'node:fs'
import { createHash } from 'node:crypto'
import { join, resolve } from 'node:path'
import { execFileSync, spawnSync } from 'node:child_process'
import assert from 'node:assert/strict'
import { verifyEngine } from './engine.mjs'
import { credits } from './guide.mjs'
import { flows } from './signals.mjs'
verifyEngine()

const root = resolve(process.argv[2])
assert(
  !root.startsWith(process.cwd() + '/') && root !== process.cwd(),
  'Use an output folder outside the checkout',
)
const out = join(root, 'MalibuOne'),
  data = join(out, 'data')
const cache = process.env.MALIBU_CACHE
  ? resolve(process.env.MALIBU_CACHE)
  : join(root, 'scenery')
const run = (file, ...args) =>
  execFileSync(process.execPath, ['godot/' + file + '.mjs', ...args], {
    stdio: 'inherit',
  })
const exe = process.env.GODOT || 'godot'
const version = execFileSync(exe, ['--version'], { encoding: 'utf8' }).trim()
assert(version.startsWith('4.7.'), 'Use the tested Godot 4.7 series')
if (existsSync(out) && !existsSync(join(out, 'malibu.generated')))
  throw Error('Choose an empty output path')
mkdirSync(data, { recursive: true })
writeFileSync(join(out, 'malibu.generated'), version + '\n')
cpSync('godot/malibu', out, {
  recursive: true,
  filter: (path) =>
    !path.includes('/.godot/') &&
    !path.endsWith('/.godot') &&
    !path.endsWith('.uid'),
})
if (!process.env.MALIBU_CACHE) {
  run('export', cache)
  run('beach', cache)
}
for (const row of JSON.parse(readFileSync(join(cache, 'beaches.json')))) {
  assert.equal(row.coast, id, 'The walkers\' beach in the scenery cache is of another coast. Rebuild without MALIBU_CACHE.')
  assert.equal(
    statSync(join(cache, row.file)).size,
    2 * row.width * (1 + 2 * (row.end - row.start)),
  )
  copyFileSync(join(cache, row.file), join(data, row.file))
}
const world = JSON.parse(readFileSync(join(cache, 'world.json')))
assert(world.excludesPortraits, 'Rebuild scenery without MALIBU_CACHE to remove static portrait parts')
assert(world.excludesForecourt, 'Scenery cache still holds the box pumps and chargers. Rebuild without MALIBU_CACHE.')
assert(world.excludesReefs, 'Scenery cache still holds the stretched reefs. Rebuild without MALIBU_CACHE.')
assert(existsSync(join(cache, 'sand_plants.json')), 'Scenery cache still holds the tufts of spikes on the dunes. Rebuild without MALIBU_CACHE.')
assert.equal(world.measuredCoast, id, 'Scenery cache holds another beach. Rebuild without MALIBU_CACHE.')
assert.equal(world.roomForLot, lot, 'Scenery cache was baked around another car park. Rebuild without MALIBU_CACHE.')
assert(
  readFileSync('godot/malibu/sea.gd', 'utf8').includes('const LEVEL := ' + coast.sea + '\n'),
  'malibu/sea.gd and the measured coast disagree about the sea',
)
assert.deepEqual(world.origin, [-15000, 0, -3000])
// The measured car would be drawn inside the browser's.
assert(
  !Object.values(world.rig).some((part) => part.role === 'wheel'),
  'Scenery cache still holds the browser car. Rebuild without MALIBU_CACHE.',
)
const ids = new Set(world.parts.map((p) => p.id))
assert.equal(ids.size, world.parts.length)
for (let i = Math.floor(15100 / 288); i <= Math.floor(18000 / 288); i++)
  assert(ids.has('r' + i), 'Missing road ' + i)
for (const [k, v] of Object.entries(world.specs))
  if (v.map) assert(existsSync(join(cache, v.map)), k)
for (const id of [...ids, 'vehicle']) {
  const bytes = readFileSync(join(cache, id + '.glb'))
  assert.equal(bytes.toString('ascii', 0, 4), 'glTF')
  assert.equal(bytes.readUInt32LE(8), bytes.length)
  const model = JSON.parse(
    bytes.toString('utf8', 20, 20 + bytes.readUInt32LE(12)),
  )
  for (const m of model.materials) assert(world.specs[m.name], m.name)
  // prepare_meshes rebuilds the sole glass surface. Reject incompatible
  // exports before Godot can discard another primitive or reorder corners.
  for (const mesh of model.meshes) {
    for (const primitive of mesh.primitives) {
      const material = model.materials[primitive.material]
      if (world.specs[material?.name]?.kind !== 'glass') continue
      assert.equal(mesh.primitives.length, 1, 'Multi-surface glazing in ' + id)
      assert.equal(primitive.indices, undefined, 'Indexed glazing in ' + id)
      assert.equal(primitive.mode ?? 4, 4, 'Expected glass triangles in ' + id)
      assert.equal(model.accessors[primitive.attributes.POSITION].count % 6, 0, 'Incomplete glass quad in ' + id)
    }
  }
  for (const a of model.accessors)
    for (const n of [...(a.min ?? []), ...(a.max ?? [])])
      assert(Number.isFinite(n), 'Invalid ' + id)
}
for (const file of readdirSync(cache)) {
  if (!/^[\w-]+\.(glb|png|webp|json)$/.test(file)) continue
  // The browser's cabin and road cars. The native game has its own.
  if (/^(cockpit|cabin|traffic)\./.test(file)) continue
  copyFileSync(
    join(cache, file),
    join(data, file.endsWith('.json') ? file : file + '.bin'),
  )
}
execFileSync(
  exe,
  [
    '--headless',
    '--script',
    resolve('godot/icon.gd'),
    '--',
    resolve('src/assets/compass.svg'),
    out,
  ],
  { stdio: 'inherit' },
)
for (const scan of ['cotton_jersey','oak_wood_planks','japanese_cedar_planks'])
  for (const map of ['diff','nor_gl']) {
    const file = scan + '_' + map + '.webp'
    copyFileSync(join('src/assets',file),join(data,file+'.bin'))
  }
for (const id of ['pier', 'gold', 'blue'])
  copyFileSync(
    'records/runs/engines/california-light/final/' + id + '.webp',
    join(data, 'art_' + id + '.webp.bin'),
  )
for (const deck of ['low', 'high'])
  copyFileSync(`godot/sky/${deck}.webp`, join(data, `sky-${deck}.webp.bin`))
// The player's car: Atum World's own, pinned with the engine. See docs/godot-car.md. The same body drives among the others, and is there once.
mkdirSync(join(data, 'cars/model_y'), { recursive: true })
for (const [from, to] of [
  ['body.glb.bin', 'cars/model_y/body.glb.bin'],
  ['cabin.glb.bin', 'cabin.glb.bin'],
  ['sheet.json', 'body.json'],
])
  copyFileSync('godot/vehicles/model_y/' + from, join(data, to))
for (const scan of readdirSync('godot/vehicles/model_y/scans'))
  copyFileSync('godot/vehicles/model_y/scans/' + scan, join(data, scan))
// The other cars on the road, by godot/regions/malibu_traffic.json.
copyFileSync('godot/regions/malibu_traffic.json', join(data, 'malibu_traffic.json'))
for (const { car, driver } of JSON.parse(readFileSync('godot/regions/malibu_traffic.json')).cars) {
  mkdirSync(join(data, 'cars', car), { recursive: true })
  for (const file of ['body.glb.bin', 'sheet.json'])
    copyFileSync(join('godot/vehicles', car, file), join(data, 'cars', car, file))
  mkdirSync(join(data, 'drivers', driver), { recursive: true })
  for (const file of ['person.glb.bin', 'person.webp.bin'])
    copyFileSync(join('godot/drivers', driver, file), join(data, 'drivers', driver, file))
}
// The pumps and charging posts, by godot/regions/malibu_forecourt. A pump there shows that place's own pictures.
const forecourt = JSON.parse(readFileSync('godot/regions/malibu_forecourt/forecourt.json'))
mkdirSync(join(data, 'forecourt'), { recursive: true })
copyFileSync('godot/regions/malibu_forecourt/forecourt.json', join(data, 'forecourt/forecourt.json'))
const fixtures = [...new Set(forecourt.things.map((row) => row.kind))]
for (const [from, to] of [
  ...fixtures.map((kind) => ['godot/fixtures/' + kind, kind]),
  ...Object.keys(forecourt.pictures).map((id) => ['godot/regions/malibu_forecourt/' + id, id]),
]) {
  mkdirSync(join(data, 'forecourt', to), { recursive: true })
  for (const file of readdirSync(from))
    if (!file.endsWith('.md')) copyFileSync(join(from, file), join(data, 'forecourt', to, file))
}
// The car park beside the pier, by godot/regions/malibu_lot.
copyFileSync('godot/regions/malibu_lot/lot.json', join(data, 'lot.json'))
// The surface of the highway, off a photograph of it, by godot/regions/malibu_road.
mkdirSync(join(data, 'road'), { recursive: true })
copyFileSync('godot/regions/malibu_road/worn.json', join(data, 'road/worn.json'))
copyFileSync('godot/regions/malibu_road/worn.webp', join(data, 'road/worn.webp.bin'))
copyFileSync('godot/regions/malibu_road/asphalt_floor.webp', join(data, 'asphalt_floor.webp.bin'))
// The yards before the shops across the road, by godot/regions/malibu_yards.
copyFileSync('godot/regions/malibu_yards/lot.json', join(data, 'yards.json'))
// Who is on the beach and the pier, by godot/regions/malibu_beach, and the people themselves.
for (const file of ['gathering.json', 'pier.json']) copyFileSync('godot/regions/malibu_beach/' + file, join(data, file))
const crowd = ['gathering.json', 'pier.json'].flatMap((file) => JSON.parse(readFileSync('godot/regions/malibu_beach/' + file)).people.map((row) => row.who))
// Those who can walk cross at the lights, if there are any.
if (!flows) crowd.push(...['f03', 'f08', 'f13', 'm04', 'm06', 'm09'].map((who) => 'lookout/' + who))
for (const who of new Set(crowd)) {
  mkdirSync(join(data, 'people', who), { recursive: true })
  for (const file of readdirSync(join('godot/bystanders', who))) copyFileSync(join('godot/bystanders', who, file), join(data, 'people', who, file))
}
// Far copies of the cars that stand there.
for (const car of new Set(JSON.parse(readFileSync('godot/regions/malibu_traffic.json')).cars.map((row) => row.car)))
  copyFileSync(join('godot/vehicles', car, 'far.glb.bin'), join(data, 'cars', car, 'far.glb.bin'))
// The coast's own boulders, by godot/regions/malibu_boulders.
mkdirSync(join(data, 'boulders/scans'), { recursive: true })
copyFileSync('godot/regions/malibu_boulders/stones.json', join(data, 'boulders/stones.json'))
// Relief of the sand from scans, and the plants on it from photographs.
for (const kind of ['sand', 'beach_plants']) {
  mkdirSync(join(data, kind), { recursive: true })
  for (const file of readdirSync('godot/fixtures/' + kind))
    if (!file.endsWith('.md')) copyFileSync(join('godot/fixtures', kind, file), join(data, kind, file))
}
for (const file of readdirSync('godot/fixtures/boulders'))
  if (!file.endsWith('.md')) copyFileSync(join('godot/fixtures/boulders', file), join(data, 'boulders/scans', file))
for (const scan of Object.keys(JSON.parse(readFileSync('godot/fixtures/walls/sheet.json')))) {
  mkdirSync(join(data, 'walls', scan), { recursive: true })
  for (const file of readdirSync(join('godot/fixtures/walls', scan))) copyFileSync(join('godot/fixtures/walls', scan, file), join(data, 'walls', scan, file))
}
for (const file of ['plates.json', 'plates.png.bin'])
  copyFileSync(join('godot/regions/malibu_plates', file), join(data, file))
copyFileSync('godot/regions/malibu_plate.png', join(data, 'plate.png.bin'))
copyFileSync('godot/regions/roadside_cafe.json', join(data, 'roadside_cafe.json'))
// Recordings packed by Atum World's tools/sound_bank.py. See docs/godot-sound.md.
const written = readFileSync('godot/sound/recipe.json')
const recipe = JSON.parse(written)
const sounds = JSON.parse(readFileSync('godot/sound/sounds.json'))
assert.equal(sounds.recipe, createHash('sha256').update(written).digest('hex'), 'Pack the sounds again')
const credited = readFileSync('DATA.md', 'utf8')
for (const [id, source] of Object.entries(recipe.sources)) {
  assert(credited.includes(source.page), 'DATA.md does not credit ' + source.page)
}
for (const file of ['sounds.bin', 'sounds.json'])
  copyFileSync('godot/sound/' + file, join(data, file))
run('route', join(data, 'route.json'))
// The real width of the road, before anything is read off the sections.
run('highway', data)
// The measured houses on the beach side, in place of the browser's blocks.
run('fronts', data)
// The surveyed trees, in place of the browser's.
run('trees', data)
// The letters over the shops. What they say is in the styles of the houses.
rmSync(join(data, 'shops'), { recursive: true, force: true })
cpSync('godot/regions/malibu_shops/fonts', join(data, 'shops'), { recursive: true, filter: (f) => !f.endsWith('.txt') })
run('apron', out)
run('facade', out)
run('architecture', out)
run('views', data)
run('pacific', data, out)
run('waterfront', data)
// The map in the corner and the guide's cards.
run('chart', data)
run('guide', data)
// Walkers stand on the drawn slab, kerb and shoulder. See godot/footing.gd.
execFileSync(
  exe,
  ['--headless', '--path', out, '--script', resolve('godot/footing.gd'), '--', data],
  { stdio: 'inherit' },
)
assert(existsSync(join(data, 'footing.bin')), 'Footing bake failed')
run('people', data)
// The cast's own shade, hair normals and the staff aprons.
// A script error can still exit 0 at --quit-after. Old files may also
// remain in a reused output folder, so require this run's completion log.
const bake = spawnSync(exe, ['--headless', '--path', out, '--quit-after', '5', '--script', 'res://people_bake.gd'], { encoding: 'utf8', timeout: 120000 })
if (bake.error) throw bake.error
process.stdout.write(bake.stdout)
process.stderr.write(bake.stderr)
assert(bake.status === 0 && !bake.stderr.includes('ERROR:'), 'Character bake failed')
const baked = new Set([...bake.stdout.matchAll(/^BAKED (\S+) /gm)].map((row) => row[1]))
for (const key of Object.keys(JSON.parse(readFileSync(join(data, 'people-cast.json'))).actors))
  assert(baked.has(key) && statSync(join(data, `people-${key}.shade.bin`)).size > 0, 'Character bake failed for ' + key)
run('music', data)
const roadCars = JSON.parse(readFileSync('godot/regions/malibu_traffic.json')).cars.map((row) => row.car)
const notices = [
  'DATA.md',
  ...[...new Set(roadCars)].map((car) => `godot/vehicles/${car}/CREDITS.md`),
  'godot/drivers/CREDITS.md',
  'godot/bystanders/lookout/CREDITS.md',
  'godot/bystanders/chairs/CREDITS.md',
  ...[...fixtures, 'boulders', 'sand', 'beach_plants', 'walls'].map((kind) => `godot/fixtures/${kind}/CREDITS.md`),
  'godot/regions/malibu_trees/plants/CREDITS.md',
  'godot/regions/malibu_hedges/plants/CREDITS.md',
  'godot/regions/malibu_shops/CREDITS.md',
  ...['abril-fatface', 'bebas-neue', 'josefin-sans', 'lobster', 'pacifico', 'righteous'].map((font) => `godot/regions/malibu_shops/fonts/${font}.OFL.txt`),
  'godot/malibu/addons/anka_world/LICENSE',
  ...['barlow', 'inter'].map((font) => `godot/malibu/addons/anka_world/interface/fonts/${font}/LICENSE`),
  'src/assets/rocketbox/LICENSE.md',
  'node_modules/three/LICENSE',
  'lab/engines/web/public/GODOT.txt',
]
  .map((f) => readFileSync(f, 'utf8'))
  .concat(credits)
  .join('\n\n')
writeFileSync(join(data, 'NOTICES.txt'), notices)
writeFileSync(join(root, 'NOTICES.txt'), notices)
// A Mac package takes only these from data. Anything else works from the
// folder, as every check here does, and is missing from the app.
const packed = [...readFileSync(join(out, 'export_presets.cfg'), 'utf8').match(/^include_filter="(.*)"$/m)[1].matchAll(/data\/\*(\.\w+)/g)].map((m) => m[1])
const left = readdirSync(data, { recursive: true, withFileTypes: true })
  .filter((entry) => entry.isFile() && !packed.some((end) => entry.name.endsWith(end)))
  .map((entry) => entry.name)
assert.deepEqual(left, [], 'Not in the packaged app: ' + left)
console.log(
  out,
  world.parts.length,
  'sections',
  readdirSync(data, { recursive: true, withFileTypes: true })
    .filter((entry) => entry.isFile())
    .reduce((n, entry) => n + statSync(join(entry.parentPath, entry.name)).size, 0),
  'bytes',
)
if (process.env.MAC_EXPORT === '1') {
  // Either setting alone leaves the app stretched on a Retina screen.
  const display = execFileSync(exe, [
    '--headless', '--path', out, '--quit-after', '2', '--script', resolve('godot/mac_display.gd'),
  ], { encoding: 'utf8', timeout: 30000 })
  assert.match(display, /^Mac display OK$/m)
  const template = process.env.MAC_TEMPLATE
  if (template) {
    const preset = join(out, 'export_presets.cfg')
    writeFileSync(
      preset,
      readFileSync(preset, 'utf8').replace(
        'custom_template/release=""',
        'custom_template/release=' + JSON.stringify(resolve(template)),
      ),
    )
  }
  const godot = (...args) =>
    execFileSync(exe, ['--headless', '--path', out, ...args], {
      stdio: 'inherit',
    })
  godot('--import')
  const zip = join(root, 'MalibuOne.zip')
  godot('--export-release', 'macOS', zip)
  // The game names this file for its credits, and nobody can open the one inside the app.
  execFileSync('zip', ['-jq', zip, join(root, 'NOTICES.txt')])
  assert.match(execFileSync('unzip', ['-Z1', zip], { encoding: 'utf8' }), /^NOTICES\.txt$/m)
}
