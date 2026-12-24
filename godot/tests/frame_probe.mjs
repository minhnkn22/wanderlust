// Stage one wet play.gd trip. Instrument only a private copy of the generated project.
import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { copyFileSync, cpSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { basename, join, resolve } from 'node:path'

const source = resolve(process.argv[2])
const dir = mkdtempSync(join(tmpdir(), 'malibu-probe-'))
const exe = process.env.GODOT || 'godot'
function edit(file, before, after) {
  const path = join(dir, file)
  const text = readFileSync(path, 'utf8')
  assert.equal(text.split(before).length, 2, `Expected one match in ${file} for ${before}`)
  writeFileSync(path, text.replace(before, () => after))
}

// Bracket statements in place, including the whole physics step loop.
function time(file, label, line, indent = '\t') {
  edit(file, '\n' + indent + line + '\n',
    `\n${indent}var ${label}_start := Time.get_ticks_usec()\n${indent}${line}\n${indent}Probe.finish("${label}", ${label}_start)\n`)
}

try {
  cpSync(source, dir, { recursive: true })
  edit('project.godot', 'config/custom_user_dir_name="Wanderlust-Malibu-Native"',
    `config/custom_user_dir_name="${basename(dir)}"`)
  for (const name of ['play.gd', 'frame_probe.gd']) copyFileSync('godot/tests/' + name, join(dir, name))
  for (const file of ['main.gd', 'game.gd', 'scenery.gd', 'play.gd']) {
    const base = file === 'play.gd' ? 'SceneTree' : 'Node3D'
    edit(file, 'extends ' + base + '\n', `extends ${base}\nconst Probe = preload("res://frame_probe.gd")\n`)
  }
  // Keep the normal callbacks and measure even early returns.
  for (const [file, method, label] of [
    ['main.gd', '_process(delta)', 'main'],
    ['game.gd', '_physics_process(dt: float)', 'physics'],
  ]) {
    const signature = `func ${method}:`
    edit(file, signature, `${signature}
	var began := Time.get_ticks_usec()
	probed${method.replace(': float', '')}
	Probe.finish("${label}", began)

func probed${method}:`)
  }
  edit('game.gd', 'func probed_physics_process(dt: float):',
    'func probed_physics_process(dt: float):\n\tProbe.physics_calls += 1')
  time('game.gd', 'step', 'for i in n:\n\t\tstep(dt / n, f, side, Input.is_key_pressed(KEY_SHIFT), movement_key(KEY_SPACE))')
  edit("game.gd", "refresh()\n\tsave_timer += dt",
    'var refresh_start := Time.get_ticks_usec()\n\trefresh()\n\tProbe.finish("refresh", refresh_start)\n\tsave_timer += dt')
  time("game.gd", "tick", "tick(dt)")
  time('game.gd', 'flow', 'var cap := flow.update(self, dt)')
  time('game.gd', 'drive', 'drive(dt, forward, -right, brake, cap)', '\t\t')
  time('game.gd', 'wipers', 'wipers.advance(dt, Wipers.OFF if pedestrian else wiper_mode, rain, speed)')
  time('main.gd', 'sync', 'sync_world(delta,false)', '\t\t\t')
  for (const [label, line] of Object.entries({
    stream: 'scenery.stream(eye,cut)',
    animate: 'scenery.animate(game,dt)',
    windshield: 'windshield.show_at(in_cabin, game.rain)',
    lamps: 'update_lamps(dt)',
    lead: 'lead.update_lead(game)',
    panel: 'if panel: panel.update_panel(game, in_cabin, dt, cut)',
    mirrors: 'mirrors.sync(game.car.global_transform, game.camera, in_cabin, game.gear == "R", dt, cut or capture, pacific.daylight)',
    vehicleLights: 'vehicle_lights.sync(scenery.bodywork, dt, awake, slowing, side, pacific.daylight, game.rain, game.lamp_mode, in_cabin)',
    pacific: 'pacific.update_world(game.camera,game.hour,game.rain)',
    people: 'if people: people.update_people(game,dt)',
  })) time('main.gd', label, line)
  if (process.argv.includes('--people')) {
    edit('people.gd', 'extends Node3D\n', 'extends Node3D\nconst Probe = preload("res://frame_probe.gd")\n')
    time('people.gd', 'player', '_play(player, action, delta, distance, fraction)', '\t\t')
    time('people.gd', 'crew', '_update_crew(actor, game.camera.global_position, feet, delta)', '\t\t')
    time('people.gd', 'play', 'anim.play(action, blend)', '\t\t')
    time('people.gd', 'advance', 'anim.advance(dt)', '\t\t')
    const visibility = 'node.visible = node.global_position.distance_to(eye) < walk.range'
    time('people.gd', 'visibility', visibility)
    edit('people.gd', 'var visibility_start', 'var was_visible := node.visible\n\tvar visibility_start')
    edit('people.gd', 'Probe.finish("visibility", visibility_start)', `Probe.finish("visibility", visibility_start)
	if was_visible != node.visible: Probe.visibility.append([spec.name, node.visible])`)
    edit('play.gd', 'if gap_us > longest_us or gap_us > 50000:', 'if gap_us > longest_us or gap_us > 50000 or Probe.visibility:')
    edit('play.gd', 'if gap_us > 50000: gaps.append(sample)', `if gap_us > 50000 or Probe.visibility:
				gaps.append(sample + " visibility=" + JSON.stringify(Probe.visibility))`)
    edit('play.gd', 'Over 50 ms ', 'Slow or visibility change ')
    edit('play.gd', 'if gaps.is_empty():', 'if longest_us <= 50000:')
  }
  edit('scenery.gd', 'loaded.erase(id)', 'loaded.erase(id)\n\t\t\tProbe.removed.append(id)')
  edit('scenery.gd', 'loaded[item[1]] = node', 'loaded[item[1]] = node\n\t\tProbe.added.append(item[1])')
  edit('play.gd', 'var start=Time', 'Probe.reset()\n\tvar start=Time')
  edit('play.gd', 'if gap_us > longest_us or', 'Probe.close_frame(gap_us, tiles-previous_tiles)\n\t\tif gap_us > longest_us or')
  edit('play.gd', 'game.wipers.phase]', 'game.wipers.phase] + Probe.sample()')
  edit('play.gd', 'previous_station = game.station\n\t\tprevious_tiles', 'Probe.reset()\n\t\tprevious_station = game.station\n\t\tprevious_tiles')
  edit('play.gd', 'intervals.sort()', 'print("Independent frame maxima us=", JSON.stringify(Probe.peaks), " section_change_frames=", Probe.changed_frames)\n\tintervals.sort()')
  const args = ['--path', dir, '--audio-driver', 'Dummy']
  if (process.argv.includes('--check-only')) {
    for (const file of ['main.gd', 'game.gd', 'people.gd', 'play.gd'])
      execFileSync(exe, [...args, '--headless', '--check-only', '--script', file], { stdio: 'inherit' })
  } else {
    execFileSync(exe, [...args, '--script', 'play.gd', '--', '--capture-trial', '--rain-test'], { stdio: 'inherit' })
  }
} finally {
  rmSync(dir, { recursive: true, force: true })
}
