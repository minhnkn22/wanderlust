import { Group } from 'three'
import { Batch } from './geometry.js'
import { coffeeFront } from './coffeeFront.js'
import { coffeeRoom } from './coffeeRoom.js'
import { coffeeTables } from './coffeeTables.js'
import { pottedFern } from './rooms.js'
import { walker } from './walker.js'
import { openNow } from './localLife.js'
import { regulars } from './regulars.js'
import { coffeeStops } from './coffeeStops.js'

// Local metre frame shared by door, counter, table positions and the approach.
function forecourt(root, v) {
  const m = new Batch(),
    d = v.apron,
    w = v.room.width
  m.box(0, -0.281, d / 2, w, 0.55, d + 0.08, 0x968878)
  const rows = Math.ceil(d / 0.94),
    cols = Math.ceil(w / 0.94)
  const stone = [0xcabb9e, 0xcbbca4, 0xccbda7, 0xc2b59e, 0xc6b9a1]
  for (let i = 0; i < rows; i++)
    for (let j = 0; j < cols; j++) {
      const x = ((j + 0.5) / cols - 0.5) * w,
        z = ((i + 0.5) * d) / rows
      m.box(
        x,
        -0.012,
        z,
        w / cols - 0.013,
        0.023,
        d / rows - 0.013,
        stone[(i * 7 + j * 3 + i * j * 2) % stone.length],
      )
    }
  for (const side of [-1, 1]) {
    for (let i = 0; i < 2; i++)
      m.box(
        side * (w / 2 - 0.13 - i * 0.052),
        0.001,
        d / 2,
        0.027,
        0.003,
        d,
        v.accent,
      )
  }
  for (let i = 0; i < m.p.length; i += 3) {
    const u = m.p[i],
      z = m.p[i + 2]
    if (z > 0) m.p[i + 2] = (z * v.depthAt(u)) / d
  }
  for (const side of [-1, 1])
    pottedFern(m, side * (w / 2 - 0.48), 0, 0.68, 1.1, side * 200)
  m.mesh(root)
}
function openRoom(parent, v) {
  const root = new Group()
  root.position.set(v.x, v.y, v.z)
  root.rotation.y = v.angle
  root.name = v.uid
  parent.add(root)
  forecourt(root, v)
  coffeeFront(root, v)
  const room = new Group()
  root.add(room)
  coffeeRoom(room, v)
  coffeeTables(room, v)
  const people = new Group()
  people.position.y = v.y
  parent.add(people)
  return { root, room, people }
}
// Keep the three small rooms resident once visited. Only one barista rig is
// active for the local player. No new lights or shadow passes per building.
export function coffeeScene(parent) {
  const built = new Map()
  let actor
  return (p, time, dt, hour, seat, economy) => {
    if (actor) actor.root.visible = false
    for (const v of coffeeStops) {
      let cell = built.get(v)
      const d = Math.hypot(v.x - p.x, v.z - p.z)
      if (!cell && d < 190) {
        cell = openRoom(parent, v)
        built.set(v, cell)
      }
      if (!cell) continue
      cell.root.visible = d < 190
      cell.room.visible = d < 70
      cell.people.visible = d < 38 && openNow(v, hour)
      if (!cell.people.visible) continue
      if (v.locals) {
        cell.patrons ??= regulars(cell.people, {
          locals: v.locals,
          venues: [v],
          shell: { floor: 0 },
        })
        cell.patrons(p, time, dt, true, economy, seat, hour)
      }
      if (!actor) actor = walker(0xffebdb, 0x224540, false, 2, 'Barista')
      if (actor.root.parent !== cell.room) cell.room.add(actor.root)
      actor.root.visible = true
      const q = v.local(p.x, p.z)
      const [rx, rz] = v.room.register
      actor.root.position.set(rx, 0, rz)
      actor.root.rotation.y = Math.max(
        -0.82,
        Math.min(0.82, Math.atan2(q.u - rx, q.v - rz)),
      )
      actor.pose(time, 0, 0, 0, null, null, false, 0, 0, 0, dt)
    }
  }
}
