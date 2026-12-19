import { copyFileSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import { execFileSync } from 'node:child_process'

// Package the exact bytes read by both browser renderers. Loading at runtime
// avoids editor reimport differences in geometry and material compression.
export function native(project, out, dir, godot) {
  const target = join(dir, 'BushStreet')
  mkdirSync(join(target, 'fixture'), { recursive: true })
  for (const name of ['block.gd', 'native.gd', 'driver.gd'])
    copyFileSync(join(project, name), join(target, name))
  for (const name of ['street', 'vehicle', 'walker', 'guest', 'local'])
    copyFileSync(
      join(out, name + '.glb'),
      join(target, 'fixture', name + '.bin'),
    )
  for (const name of ['course.json', 'NOTICES.txt', 'GODOT.txt'])
    copyFileSync(join(out, name), join(target, 'fixture', name))
  writeFileSync(
    join(target, 'block.tscn'),
    readFileSync(join(project, 'block.tscn'), 'utf8').replace(
      'block.gd',
      'native.gd',
    ),
  )
  writeFileSync(
    join(target, 'project.godot'),
    readFileSync(join(project, 'project.godot'), 'utf8')
      .replace('Wanderlust | Bush Street', 'Wanderlust Engine Lab')
      .replace('viewport_width=640', 'viewport_width=1280')
      .replace('viewport_height=640', 'viewport_height=720')
      .replace(
        '[rendering]',
        '[rendering]\ntextures/vram_compression/import_etc2_astc=true',
      )
      .replace(
        'rendering_method="gl_compatibility"',
        'rendering_method="forward_plus"',
      ),
  )
  writeFileSync(
    join(target, 'export_presets.cfg'),
    `[preset.0]
name="macOS"
platform="macOS"
runnable=true
export_filter="all_resources"
include_filter="fixture/*.bin,fixture/*.json,fixture/*.txt"
exclude_filter=""
export_path="../BushStreet.zip"
[preset.0.options]
binary_format/architecture="universal"
application/bundle_identifier="game.wanderlust.enginelab"
application/short_version="2.0.0"
application/version="2"
application/high_res=false
codesign/codesign=1
notarization/notarization=0
texture_format/s3tc_bptc=true
texture_format/etc2_astc=true
`,
  )
  if (process.env.MAC_EXPORT === '1') {
    execFileSync(godot, ['--headless', '--path', target, '--import'], {
      stdio: 'inherit',
    })
    execFileSync(
      godot,
      [
        '--headless',
        '--path',
        target,
        '--export-release',
        'macOS',
        join(dir, 'BushStreet.zip'),
      ],
      { stdio: 'inherit' },
    )
  }
}
