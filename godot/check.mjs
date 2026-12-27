// Test profile is isolated even if a player is currently using the app.
import { cpSync, mkdirSync, mkdtempSync, readdirSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join, resolve } from 'node:path'
import { execFileSync, spawnSync } from 'node:child_process'
import assert from 'node:assert/strict'
import { verifyEngine } from './engine.mjs'
verifyEngine()
const project = resolve(process.argv[2])
const run = mkdtempSync(join(tmpdir(), 'malibu-test-'))
const exe = process.env.GODOT || 'godot'
try {
  execFileSync(process.execPath, ['godot/tests/architecture.mjs', project], { stdio: 'inherit' })
  execFileSync(process.execPath, ['godot/tests/roadside.mjs', project], { stdio: 'inherit' })
  mkdirSync(join(run, 'data'))
  cpSync('godot/malibu/addons', join(run, 'addons'), { recursive: true })
  cpSync('godot/tests', join(run, 'tests'), { recursive: true })
  cpSync('godot/fixtures/older_trips', join(run, 'tests/older_trips'), { recursive: true })
  cpSync('godot/malibu', join(run, 'malibu'), { recursive: true })
  cpSync(join(project, 'data'), join(run, 'data'), {
    recursive: true,
    filter: (p) =>
      p.endsWith('/data') ||
      p.includes('/data/architecture') ||
      /\/music[12]\.bin$/.test(p) ||
      /\/(?:cab)?map\d+\.(?:webp|png)\.bin$/.test(p) ||
      p.endsWith('r53.glb.bin') ||
      p.endsWith('r61.glb.bin') ||
      p.endsWith('-91_-21.glb.bin') ||
      p.endsWith('white_stucco.webp.bin') ||
      p.endsWith('white_stucco_nor_gl.webp.bin') ||
      p.endsWith('asphalt.webp.bin') ||
      p.endsWith('asphalt_floor.webp.bin') ||
      p.endsWith('brushed_concrete_diff.webp.bin') ||
      p.endsWith('pacific.bin') ||
      /\/sounds\.(?:bin|json)$/.test(p) ||
      p.endsWith('route.json') ||
      p.endsWith('/lot.json') ||
      p.endsWith('/chart.json') ||
      p.includes('/data/guide') ||
      p.endsWith('/yards.json') ||
      p.endsWith('/highway.json') ||
      p.endsWith('/lights.json') ||
      p.endsWith('/kerb.json') ||
      p.endsWith('roadside_cafe.json') ||
      p.endsWith('world.json') ||
      /\/(?:body|cabin|vehicle)\.glb\.bin$/.test(p) ||
      p.endsWith('body.json') ||
      p.endsWith('malibu_traffic.json') ||
      /\/plates\.(?:json|png\.bin)$/.test(p) ||
      p.includes('/data/cars') ||
      p.includes('/data/drivers') ||
      p.endsWith('plate.png.bin') ||
      p.endsWith('.scan.bin') ||
      p.includes('/beach') ||
      p.includes('/sky-') ||
      p.includes('/footing') ||
      p.includes('/data/fronts') ||
      p.includes('/data/hillside') ||
      p.includes('/data/trees') ||
      p.includes('/data/road') ||
      p.includes('/data/shops') ||
      p.includes('people-'),
  })
  // Exercise the same scripts as the current checkout even when the
  // generated data directory was reused from a previous local build.
  for (const file of readdirSync('godot/malibu').filter((name) => name.endsWith('.gd')))
    cpSync('godot/malibu/' + file, join(run, file))
  // The tests load these shaders at res:// as well as res://malibu/.
  // Absolute res:// includes also need a copy at the project root.
  for (const file of readdirSync(join(run, 'malibu')))
    if (file.endsWith('.gdshaderinc'))
      cpSync(join(run, 'malibu', file), join(run, file))
  for (const shader of ['pavement', 'plaster'])
    cpSync('godot/malibu/' + shader + '.gdshader', join(run, shader + '.gdshader'))
  writeFileSync(
    join(run, 'project.godot'),
    '[application]\nconfig/name="Malibu test ' + process.pid + '"\n',
  )
  execFileSync(process.execPath, ['godot/facade.mjs', run])
  execFileSync(process.execPath, ['godot/tests/terrain.mjs'], { stdio: 'inherit' })
  execFileSync(process.execPath, [
    'godot/tests/coastal_depth.mjs',
    join(run, 'data', 'pacific.bin'),
  ], { stdio: 'inherit' })
  for (const name of ['handling', 'traffic', 'wipers', 'parking']) {
    execFileSync(process.execPath, [
      'godot/tests/' + name + '.mjs',
      join(run, 'data', name + '.json'),
    ])
  }
  execFileSync(process.execPath, ['godot/tests/music_audio.mjs', join(run, 'data')], {
    stdio: 'inherit',
  })
  const tests = [
    ['vehicle_lights'],
    ['road_cars', '--capture-trial'],
    ['forecourt', '--capture-trial'],
    ['boulders', '--capture-trial'],
    ['car_park', '--capture-trial'],
    ['yards', '--capture-trial'],
    ['highway'],
    ['lights'],
    ['road_surface'],
    ['kerbs'],
    ['older_trips'],
    ['beach_houses'],
    ['hillside'],
    ['trees'],
    ['beachgoers', '--capture-trial'],
    ['openings'],
    ['anka_architecture'],
    ['buildings', '--expect-records'],
    ['sand_tracks'],
    ['shoe_tracks', '--capture-trial'],
    ['locomotion'],
    ['contact'],
    ['circulation'],
    ['circulation', '--sixty'],
    ['avatars'],
    ['lamp_glow'],
    ['footing'],
    ['coast_access'],
    ['shelter'],
    ['beach_steps', '--capture-trial'],
    ['world_study', '--capture-trial', resolve('godot/regions/malibu_study.json'), '--verify'],
    ['anka_craft'],
    ['anka_audio'],
    ['anka_contact'],
    ['anka_vehicle'],
    ['sound', '--capture-trial'],
    ['anka_environment'],
    ['anka_room'],
    ['station_light'],
    ['anka_vegetation'],
    ['flora'],
    ['anka_shore'],
    ['coast'],
    ['landscape'],
    ['anka_lighting'],
    ['anka_dusk'],
    ['visual_light'],
    ['visual_light', '--economy'],
    ['materials', '--expect-scans'],
    ['handling'],
    ['tyres'],
    ['coachwork'],
    ['post_contact', '--capture-trial'],
    ['parking_arc', '--capture-trial'],
    ['traffic', '--matrix'],
    ['gameplay'],
    ['recovery'],
    ['home'],
    ['resume', 'write'],
    ['resume', 'read'],
    ['check_people'],
    ['anka_people'],
    ['anka_display'],
    ['people_look'],
    ['people_look', '--economy'],
    ['people_look', '--compatibility'],
    ['expression', '--capture-trial'],
    ['crew_activation', '--capture-trial'],
    ['crew_activation', '--capture-trial', '--waiting'],
    ['counter'],
    ['boarding', '--pf'],
    ['boarding', '--pm'],
    ['window'],
    ['late_road'],
    ['keeping'],
    ['panels'],
    ['sealed'],
    ['lean_clearance_skin', '--capture-trial'],
    ['wipers'],
    ['parking', '--capture-trial'],
    ['mirror_dip', '--capture-trial'],
    ['mirror_glass', '--capture-trial'],
    ['music_audio'],
    ['music_controls', '--capture-trial'],
    ['mirror_prefs', 'write'],
    ['mirror_prefs', '--capture-trial'],
    ['mirror_prefs', 'read'],
  ]
  // --shard 1/3 runs a third of them. Rows with one name stay together and in
  // order, because some write a save that the next reads.
  const [part, parts] = process.argv.includes('--shard')
    ? process.argv[process.argv.indexOf('--shard') + 1].split('/').map(Number)
    : [1, 1]
  assert(Number.isInteger(part) && Number.isInteger(parts) && part >= 1 && part <= parts, 'Use --shard 1/3')
  // The two boarding halves are independent and long.
  const group = (row) => row[0] === 'boarding' ? row.join(' ') : row[0]
  const names = [...new Set(tests.map(group))]
  // --only NAME runs one test, for a quick second look.
  const only = process.argv.includes('--only') && process.argv[process.argv.indexOf('--only') + 1]
  assert(!only || tests.some(([name]) => name === only), 'No test named ' + only)
  // These open the whole place, which the light copy above leaves out.
  const whole = ['coast', 'mirror_glass', 'road_cars', 'forecourt', 'boulders', 'car_park', 'yards', 'beachgoers', 'lights', 'late_road', 'keeping', 'panels']
  // One failure must not hide the next.
  const failed = []
  for (const row of tests) {
    const [test, ...args] = row
    if (only ? test !== only : names.indexOf(group(row)) % parts !== part - 1) continue
    const result = spawnSync(
      exe,
      [
        '--headless',
        ...(args.includes('--compatibility') ? ['--rendering-method', 'gl_compatibility'] : []),
        '--path',
        whole.includes(test) ? project : run,
        '--script',
        whole.includes(test) ? resolve('godot/tests/' + test + '.gd') : 'res://tests/' + test + '.gd',
        '--',
        ...args,
      ],
      { encoding: 'utf8', timeout: 240000 },
    )
    console.log(test, ...args, result.stdout.trim())
    if (result.stderr) console.error(result.stderr)
    const passed = { people_look: /^People look passed/m, world_study: /^Study passed 18 samples$/m }[test]
    if (result.status !== 0 || /(?:SCRIPT )?ERROR:/.test(result.stderr) || (passed && !passed.test(result.stdout)))
      failed.push(row.join(' ') + (result.error ? ' (' + result.error.code + ')' : ''))
  }
  assert(!failed.length, 'Failed: ' + failed.join(', '))
  // Opt in on a graphics host. Keep ordinary CI headless.
  if (process.argv.includes('--metal')) for (const lab of ['vegetation', 'shore', 'room', 'people', 'coast', 'flashes']) {
    const whole = lab === 'coast' || lab === 'flashes'
    const shots = join(run, lab)
    mkdirSync(shots)
    const result = spawnSync(exe, [
      '--audio-driver', 'Dummy', '--path', whole ? project : run, '--quit-after', '1200',
      '--script', whole ? resolve(`godot/tests/${lab}_views.gd`) : `res://tests/anka_${lab}_views.gd`, '--', shots,
      '-NSAppSleepDisabled', 'YES',
    ], { encoding: 'utf8', timeout: 180000 })
    console.log(result.stdout)
    if (result.stderr) console.error(result.stderr)
    assert.equal(result.status, 0)
    assert(!result.stderr.includes('ERROR:'))
    assert(result.stdout.includes(lab === 'coast' ? 'COAST VIEWS OK' : `ANKA ${lab.toUpperCase()} VIEWS OK`))
  }
} finally {
  rmSync(run, { recursive: true, force: true })
}
