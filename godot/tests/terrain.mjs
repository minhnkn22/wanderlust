// Run from the repository root. Only shader generation and the headless
// material parser run here, never the game or the user's project.
import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { cpSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join, resolve } from 'node:path'
import {
  terrainBase,
  terrainNormals,
  terrainTone,
} from '../../src/terrainRelief.js'

const project = mkdtempSync(join(tmpdir(), 'malibu-terrain-'))
try {
  cpSync('godot/malibu/addons', join(project, 'addons'), { recursive: true })
  writeFileSync(
    join(project, 'project.godot'),
    '[application]\nconfig/name="Terrain check"\n',
  )
  const generate = () => {
    execFileSync(process.execPath, [
      'godot/pacific.mjs',
      join(project, 'data'),
      project,
    ])
    return readFileSync(join(project, 'ground.gdshader'), 'utf8')
  }
  const shader = generate()
  assert.equal(generate(), shader)
  assert.doesNotMatch(
    shader,
    /\/\/ (TERRAIN|WAVES|STRAND|BACKWASH|REFLECTION|MOONLIGHT)\b/,
  )
  assert.match(shader, /float waterFilm=0\.;/)
  assert.match(shader, /float sandWeight=beachMask\*grade;/)
  assert.ok(shader.includes('fineGrid=(world+mod(origin,512.))/512.'))
  for (const scan of ['stone', 'grass'])
    assert.ok(shader.includes(`texture(${scan},p*vec2(1.,-1.))`))

  // Undo only the syntax and binding differences to compare complete
  // sections of the generated shader with the production browser equations.
  const glsl = shader
    .replaceAll('stoneScan(', 'texture2D(stoneTex,')
    .replaceAll('brushScan(', 'texture2D(brushTex,')
    .replaceAll('texture(groundTex,', 'texture2D(groundTex,')
    .replace(/mat2\(vec2\(([^)]+)\),vec2\(([^)]+)\)\)/g, 'mat2($1,$2)')
    .replace('1.0e-9', '1.e-9')
  for (const code of [
    terrainBase.slice(terrainBase.indexOf('vec3 variation=')),
    terrainTone.slice(
      terrainTone.indexOf('float rightOfWay='),
      terrainTone.indexOf('// On bare-earth'),
    ),
    terrainNormals.split('vec2 duneGradient=')[0],
  ])
    assert.ok(glsl.includes(code.trim()), code.slice(0, 40))

  execFileSync(
    process.env.GODOT || 'godot',
    [
      '--headless',
      '--audio-driver',
      'Dummy',
      '--path',
      project,
      '--script',
      resolve('godot/tests/terrain.gd'),
      '--',
      resolve('src/assets'),
    ],
    { stdio: 'inherit', timeout: 30000 },
  )
  console.log('Deterministic ground shader', Buffer.byteLength(shader), 'bytes')
} finally {
  rmSync(project, { recursive: true, force: true })
}
