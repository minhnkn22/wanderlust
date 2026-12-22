// Run from the repo root with node godot/tests/mac_display.mjs.
import assert from 'node:assert/strict'
import { spawnSync } from 'node:child_process'
import { mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join, resolve } from 'node:path'

const dir = mkdtempSync(join(tmpdir(), 'mac-display-'))
const project = 'window/dpi/allow_hidpi=true'
const preset = 'application/high_res=true'
function check(display, options, ok) {
  writeFileSync(join(dir, 'project.godot'), 'config_version=5\n[display]\n' + display + '\n')
  writeFileSync(join(dir, 'export_presets.cfg'),
    '[preset.0]\nname="macOS"\nplatform="macOS"\n[preset.0.options]\n' + options + '\n')
  const result = spawnSync(process.env.GODOT || 'godot', [
    '--headless', '--path', dir, '--quit-after', '2', '--script', resolve('godot/mac_display.gd'),
  ], { encoding: 'utf8', timeout: 30000 })
  assert.equal(result.status, ok ? 0 : 1, result.stderr)
  if (ok) assert.match(result.stdout, /^Mac display OK$/m)
  else assert.match(result.stderr, /Enable display|Enable application|HiDPI feature override/)
}
try {
  check(project, preset, true)
  check(';' + project + '\nwindow/dpi/allow_hidpi=false', preset, false)
  check(project + '\nwindow/dpi/allow_hidpi.release=false', preset, false)
  check(project, ';' + preset, false)
  check(project, preset + '\napplication/high_res=false', false)
  check(project, 'application/high_res=false\n[preset.1]\nname="Other"\n[preset.1.options]\n' + preset, false)
  console.log('Mac display guard passed six fixtures')
} finally {
  rmSync(dir, { recursive: true, force: true })
}
