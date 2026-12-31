// Walk the same clearances as tests/whole_day.gd, using browser keys and
// feedback from the published position. No scene, pose or clock commands.
import assert from 'node:assert/strict'
import { join } from 'node:path'

// Local X and Z to the town frame. The café's court has its own rotation.
function frame([x, , z], yaw = 0) {
  const c = Math.cos(yaw), s = Math.sin(yaw)
  return ([i, , j]) => [x + c * i + s * j, z - s * i + c * j]
}

export function visitor(page, read, record, seconds, photos) {
  const keys = page.keyboard
  const wait = ms => page.waitForTimeout(ms)
  const state = () => page.evaluate(() => window.storyState)
  const until = (fn, timeout = 20000) => page.waitForFunction(fn, null, { timeout })
  const tap = async (key, ms = 350) => {
    await keys.press(key)
    await wait(ms)
  }
  const hold = async (key, action) => {
    await keys.down(key)
    try { await action() } finally { await keys.up(key) }
    await wait(150)
  }
  async function mark(label) {
    const { activeScene, x, z, seated, drivenMetres, hour, cashCents, nextStep, nextStop,
      endCardOpen, freeRoam, previewCount, hands, notice } = await state()
    const visit = { label, elapsed: seconds(), activeScene, x, z, seated, drivenMetres, hour,
      cashCents, nextStep, nextStop, endCardOpen, freeRoam, previewCount, hands, notice }
    record('visits', visit)
    console.log(visit.elapsed, 's', label, Math.round(drivenMetres), 'm', nextStep)
    if (photos) {
      await page.screenshot({ type: 'jpeg', quality: 93, path: join(photos, label + '.jpg') })
    }
    return visit
  }
  async function board() {
    assert((await state()).besideCar, 'Out of reach of the car')
    await tap('KeyF')
    await until(() => window.storyState.seated && !window.storyState.crossing)
    for (let i = 0; i < 4 && (await state()).view !== 'hood'; i++) await tap('KeyC')
    assert.equal((await state()).view, 'hood')
  }
  async function depart() {
    for (let i = 0; i < 3; i++) await tap('Enter')
    await until(() => window.storyState.cardIndex === -1)
    await mark('guest-room')
    // The traveller starts facing the door. Stop short of it even on a
    // machine where the first walking frame takes a long time.
    const { x, z } = await state()
    await hold('KeyW', () => page.waitForFunction(([x, z]) =>
      Math.hypot(window.storyState.x - x, window.storyState.z - z) > 1.45, [x, z]))
    await tap('KeyE', 1100)
    assert((await state()).doorOpen, 'The guest room did not open')
    await hold('KeyW', () => until(() => window.storyState.besideCar))
    await mark('forecourt')
    await board()
    await mark('dewey')
  }

  // Getting out leaves the camera facing along the car. Measure that
  // heading with a small step, then steer in its two local directions.
  async function leave(firstKey) {
    if ((await state()).wordsHidden) await tap('KeyU')
    await tap('KeyF')
    await until(() => !window.storyState.seated && !window.storyState.crossing)
    const out = await state()
    await hold(firstKey, () => page.waitForFunction(([x, z]) =>
      Math.hypot(window.storyState.x - x, window.storyState.z - z) > .22, [out.x, out.z]))
    const stepped = await state()
    const dx = stepped.x - out.x, dz = stepped.z - out.z
    const length = Math.hypot(dx, dz) * (firstKey === 'KeyW' ? 1 : -1)
    const fx = dx / length, fz = dz / length
    async function walk([x, z], radius = .14) {
      const held = new Set()
      let best = Infinity, last = Date.now()
      try {
        for (;;) {
          const here = await state()
          const u = x - here.x, v = z - here.z, d = Math.hypot(u, v)
          if (d < radius || here.endCardOpen) break
          if (d < best - .035) { best = d; last = Date.now() }
          assert(Date.now() - last < 7000,
            `No progress on foot at ${here.x}, ${here.z} towards ${x}, ${z}`)
          const ahead = u * fx + v * fz, right = v * fx - u * fz
          const wanted = new Set()
          if (Math.abs(ahead) > Math.abs(right) * .42) wanted.add(ahead > 0 ? 'KeyW' : 'KeyS')
          if (Math.abs(right) > Math.abs(ahead) * .42) wanted.add(right > 0 ? 'KeyD' : 'KeyA')
          for (const k of held) if (!wanted.has(k)) { await keys.up(k); held.delete(k) }
          for (const k of wanted) if (!held.has(k)) { await keys.down(k); held.add(k) }
          await wait(d < .6 ? 25 : 70)
        }
      } finally {
        for (const k of held) await keys.up(k)
      }
      await wait(100)
    }
    return { walk, out }
  }
  async function breakfast() {
    const place = read('story/sm_bubueys/place.json')
    const [ox, oz] = frame(read('venues/sm_bubueys.json').at)(place.origin)
    const court = frame([ox, 0, oz], place.yaw)
    const { walk, out } = await leave('KeyS')
    const yard = [[-13.5, 0, 4.5], [-13.5, 0, 10.2], [-5, 0, 10.2]].map(court)
    for (const p of yard) await walk(p, .23)
    const { door, order, yard: gate } = place.anchors
    await walk(court(gate))
    await walk(court(door))
    await walk(court(order), .97)
    const before = await mark('counter')
    await tap('KeyQ', 1200)
    assert.equal((await state()).cashCents, before.cashCents - 2013, 'Breakfast bill')
    await walk(court(door))
    await walk(court(gate))
    await walk(court([-3.5, 0, 8.58]), .2)
    await tap('KeyE', 1100)
    await until(() => window.storyState.hands.seated_at_table)
    await tap('Digit3', 3600)
    await until(() => window.storyState.hands.ate)
    await tap('Digit4', 3600)
    await until(() => window.storyState.hands.sipped && window.storyState.nextStop === 'incline')
    await mark('breakfast')
    await tap('KeyE')
    await until(() => !window.storyState.hands.seated_at_table)
    await walk(court(gate))
    for (const p of yard.reverse()) await walk(p, .23)
    if (!(await state()).besideCar) await walk([out.x, out.z], .25)
    await board()
    await mark('leaving-cafe')
  }
  async function checkIn() {
    const { mount, anchors } = read('story/sf_golden_gate/place.json')
    const hotel = frame(mount.at, mount.yaw)
    const { walk } = await leave('KeyW')
    const { door, lobby, checkin, stairs, stairs_top, room_door, room, bedside } = anchors
    for (const p of [[7.35, 0, -9.1], [7.35, 0, -4.8], [door[0], 0, -1.2],
      [door[0], 0, -.2], [door[0], 0, 1.2], lobby, checkin]) await walk(hotel(p), .115)
    await tap('KeyE', 550)
    const desk = await mark('key-at-desk')
    assert(!desk.endCardOpen && desk.nextStep === 'bush/upstairs', 'Take the key before going upstairs')
    for (const p of [[4.3, 0, checkin[2]], [4.4, 0, 7.4], [4.4, 0, stairs[2]], stairs,
      stairs_top, [room_door[0], 4, 7.4], room, bedside, [bedside[0], 4, 1.7], [4.9, 4, 1.7]]) {
      await walk(hotel(p), .115)
    }
    await until(() => window.storyState.endCardOpen)
    await mark('window')
    await tap('Enter', 800)
    await until(() => window.storyState.freeRoam && !window.storyState.endCardOpen)
    return mark('free-roam')
  }
  return { depart, breakfast, checkIn, mark }
}
