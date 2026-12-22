// All models live in the same local frame as the deck. Only player positions,
// shop positions and the returned conversation heading use world space.
import * as T from 'three'
import { localAt, worldAt } from './boarding.js'
import { walker } from './walker.js'
import { dressLocal, regulars } from './regulars.js'
import { picnicSeats } from './builder/picnic.js'
import { railCap, crank, wharfWidth } from './builder/wharf.js'
import { openNow, stroll } from './localLife.js'
import { crowdDetail } from './crowdDetail.js'
import { phaseRate } from './gait.js'
import { pulse } from './rituals.js'
import { Batch } from './geometry.js'
import { strandAt, strandLayout } from './strandWalk.js'
import { communityTrails, moveLocal, greetCommunity } from './community.js'
import { promenadeGear } from './promenadeGear.js'
import book from './builder/community.json' with { type: 'json' }

const { clamp, smoothstep } = T.MathUtils
const delta = (a) => Math.atan2(Math.sin(a), Math.cos(a))
const shirts = [0xf3dfc8, 0x2d807b, 0xd8964b, 0x63748b, 0xbf6954, 0x364956]
const denim = [0x44516b, 0x69534b, 0x5e6856]
function resident(id) {
  let seed = 17
  for (const ch of id) seed = (seed * 31 + ch.codePointAt(0)) % 997
  return { id, seed, phase: seed % 5, chat: 0, offset: 0, distance: 0 }
}

// Keep the skinned rigs lazy on the long pier. Reuse the existing counter
// uniforms, walk clips and skinning LOD at both the plaza and far end.
function rig(group, a) {
  const { vendor, seed } = a
  const face = seed % 4
  const actor = walker(0xffebdc, vendor?.accent, !!a.drink, face, vendor?.staff)
  if (!vendor) {
    dressLocal(
      actor,
      face,
      denim[seed % denim.length],
      shirts[seed % shirts.length],
      a.run || seed % 3 === 1,
    )
    actor.bones.Head.getObjectByName('Driver').userData.cut(
      a.run ? 0 : Math.floor(seed / 7) % 3,
    )
  }
  actor.root.name = a.id
  const height = a.pole ? 1 : vendor ? 0.976 : 0.946 + 0.021 * (seed % 5)
  const width = a.run ? 0.954 : 1 + 0.022 * ((Math.floor(seed / 13) % 7) - 3)
  actor.root.scale.set(height * width, height, height * width)
  const head = actor.bones.Head.getObjectByName('Driver')
  head.scale.x /= width
  head.scale.z /= width
  a.smile = head.userData.smile
  group.add(actor.root)
  a.actor = actor
  a.gear = promenadeGear(a)
  if (a.height && (a.frame === 'street' || a.frame === 'beach')) {
    const root = actor.root
    a.ground = (lateral, forward) => {
      const c = Math.cos(root.rotation.y),
        s = Math.sin(root.rotation.y)
      const x =
        root.position.x +
        c * root.scale.x * lateral +
        s * root.scale.z * forward
      const z =
        root.position.z -
        s * root.scale.x * lateral +
        c * root.scale.z * forward
      return (a.height(x, z) - root.position.y) / root.scale.y
    }
  }
  a.detail = crowdDetail(actor)
  return actor
}

// The couple stay on the plaza apron. Use the same approach and pause
// curve as the walking locals, synchronized by distance along the crossing.
function photoWalk(site) {
  if (!site.letters) return []
  const [x, z] = localAt(site.deck, site.letters)
  const side = Math.sign(x) || 1
  const start = x - side * (site.letters.width * 0.5 + 4)
  const pair = [0, 1].map((i) => {
    const [name, reply, again] =
      site.photoPair?.[i] ?? book.sites[site.id]?.photoPair?.[i] ?? []
    const from = [start - side * i * 1.18, z - 1.28 - i * 1.18],
      to = [x - side * i * 0.91, z - 0.98 - i * 2.74]
    const path = [from, to]
    const distance = Math.hypot(to[0] - from[0], to[1] - from[1])
    return {
      ...resident(site.id + '/photo/' + (name || i)),
      name,
      reply,
      again,
      photo: i,
      from: 0,
      path,
      distance,
    }
  })
  // A duplicate layout in another town may place a seat wall or canopy post
  // here. Skip this optional scene when either walk is obstructed.
  for (const {
    path: [[x0, z0], [x1, z1]],
    distance,
  } of pair) {
    const n = Math.ceil(distance / 0.3)
    for (let i = 0; i <= n; i++) {
      const p = site.pier(x0 + ((x1 - x0) * i) / n, z0 + ((z1 - z0) * i) / n)
      if (!site.at(p)?.pass(0.33)) return []
    }
  }
  for (const a of pair) {
    const mate = pair[1 - a.photo].path[1]
    a.aim = Math.atan2(mate[0] - a.path[1][0], mate[1] - a.path[1][1])
  }
  return pair
}

function poseForShot(a, lift) {
  if (a.phone) a.phone.visible = lift > 0.01
  if (lift <= 0.01) return
  const actor = a.actor
  if (a.photo === 0) {
    a.hand ??= new T.Vector3(-0.41, 1.67, 0.19)
    actor.grip(a.hand, 'Right', lift)
    actor.bones.Head.rotation.z += 0.093 * lift
    return
  }
  if (!a.phone) {
    const m = new Batch()
    m.box(0, 0, 0, 0.084, 0.165, 0.014, 0x20242a)
    m.box(0, 0, -0.008, 0.076, 0.151, 0.003, 0x91abc1)
    m.box(0.024, 0.06, 0.009, 0.024, 0.023, 0.005, 0x101015)
    a.phone = m.mesh(actor.root, undefined, false)
  }
  const hand = a.phone.position
  hand.set(-0.029, 1.04 + 0.48 * lift, 0.27 + 0.19 * lift)
  a.phone.scale.setScalar(smoothstep(lift, 0, 0.34))
  // By its two edges, thumbs on the near side.
  for (const [side, d, weight] of [['Right', -1, 1], ['Left', 1, lift]])
    actor.grip(hand, side, weight, 'small', {
      up: new T.Vector3(0, 0, -1),
      pinch: 0.016,
      at: hand.clone().add(new T.Vector3(0.026 * d, -0.04, 0)),
      rim: 0.004,
      face: new T.Vector3(-d, 0.5, 0).normalize(),
      facing: 0.6,
    })
}

// Only assigned guest seats are used here. Reuse the café regulars' seated
// routine, including light reading, lifting the cup and looking up at visitors.
function lunch(group, site, table, low) {
  const id = site.id + '/picnic/' + table.x + '/' + table.z
  const seats = picnicSeats().map(({ x, z, angle }) => ({
    ...worldAt({ ...table, angle: table.angle ?? 0 }, x, z),
    angle: angle + (table.angle ?? 0) + 0.205,
    patio: true,
    table: { y: 0.79 },
  }))
  const locals = table.guests.map((seat) => ({
    id: id + '/' + seat,
    schedule: (
      table.meals ?? [
        [630, 890],
        [1020, 1155],
      ]
    ).map(([from, until]) => ({ from, until, at: id, seat })),
  }))
  const plan = { locals, venues: [{ id, seats }] }
  let update
  return (x, z, time, dt, hour) => {
    if (!update) {
      if (
        Math.hypot(table.x - x, table.z - z) > (low ? 23 : 48) ||
        !locals[0].schedule.some(
          (m) => hour * 60 >= m.from && hour * 60 < m.until,
        )
      )
        return
      update = regulars(group, plan)
    }
    update({ x, z }, time, dt, true, low, null, hour)
  }
}

// Rest an arm on the rail and occasionally reach for the reel. Keep both
// feet planted and derive the side of the reaching arm from the fishing side.
const stance = { inset: 0.49, along: 0.285 }
function fish(a, time, low) {
  const {
    actor,
    pole: { side },
  } = a
  const reach = low ? 0 : pulse((time + a.seed) % 13, 1, 2.5, 6, 7.2)
  actor.bones.Spine.rotation.x += 0.18 + 0.11 * reach
  actor.bones.Head.rotation.x += 0.11 + 0.17 * reach
  actor.bones.Head.rotation.y += 0.19 * Math.sin(time * 0.57)
  a.hand ??= new T.Vector3()
  a.hand.set(-side * 0.12, railCap.y + railCap.height / 2, stance.inset - railCap.inset - 0.045)
  actor.grip(a.hand, side === 1 ? 'Right' : 'Left', 1, false, {
    flat: true,
    up: new T.Vector3(0, -1, 0.11).normalize(),
    face: new T.Vector3(0, 0, 1),
    facing: 0.06,
    spread: 0,
  })
  if (reach) {
    a.hand.set(
      side * (stance.along - (crank.start + crank.end) / 2),
      crank.y,
      stance.inset - crank.inset,
    )
    actor.grip(a.hand, side === 1 ? 'Left' : 'Right', reach, 'small', {
      up: new T.Vector3(-side, 0, 0), radius: 0.017,
    })
  }
}

export function wharfPeople(group, site, low) {
  const locals = communityTrails(site, strandLayout(site)).map((row) => {
    const a = resident(row.id)
    const clock =
      (row.length / (row.run ? 2.82 : 1.18)) *
      (0.18 + (0.62 * (a.seed % 97)) / 97)
    return { ...a, ...row, clock }
  })
  const pair = photoWalk(site)
  const staff = [
    ...site.vendors,
    ...(site.shops ?? []).filter((s) => s.clerk),
  ].map((vendor) => {
    const anchor = vendor.clerk ?? {
      ...worldAt(vendor, 0, 0.6),
      angle: vendor.angle,
      y: site.level + 0.4,
    }
    const [x, z] = localAt(site.deck, anchor)
    return {
      ...resident(vendor.uid + '/staff'),
      x,
      z,
      vendor,
      anchor,
      y: vendor.clerk ? anchor.y - site.level : 0.4,
    }
  })
  const tables = (site.spec.picnics ?? [])
    .filter((t) => t.guests?.length)
    .map((t) => lunch(group, site, t, low))
  const cast = [...locals, ...pair, ...staff]
  const pole = site.spec.fishing?.[0]
  const [name, reply, again] = book.sites[site.id]?.angler ?? []
  if (pole)
    cast.push({
      ...resident(site.id + '/angler'),
      name,
      reply,
      again,
      pole,
      x: pole.side * (wharfWidth(site.spec, pole.z) / 2 - stance.inset),
      z: pole.z + stance.along,
    })
  const sight = low ? 42 : 75
  let crossing = 1.8
  return (p, time, dt, hour, pack) => {
    const meeting = pack?.locals?.meeting
    const sand = !!strandAt(p)?.sand
    const [u, v] = localAt(site.deck, p)
    const step = Math.min(0.1, Math.max(dt, 0))
    for (const visit of tables) visit(u, v, time, step, hour)
    let contact = null,
      best = 2.25
    let shot
    if (pair.length) {
      // A shared progress value prevents the two visitors drifting apart
      // over successive laps of their slightly different length routes.
      const paused = pair.some(
        (a) =>
          a.chat > time ||
          (a.actor?.root.visible &&
            Math.hypot(
              a.actor.root.position.x - u,
              a.actor.root.position.z - v,
            ) < 0.77),
      )
      if (!paused) crossing += step
      const travel = pair[0].distance / 1.18 + 0.7
      const progress = crossing % (2 * travel + 8)
      const t = clamp(progress - travel, 0, 5.5)
      const pos = stroll(pair[0], (progress - (t * 3) / 5.5) / 180)
      const [[x0], [x1]] = pair[0].path
      shot = {
        f: (pos.x - x0) / (x1 - x0),
        t,
        yaw: pos.yaw,
        speed: paused ? 0 : pos.speed,
      }
    }
    for (const a of cast) {
      const { vendor, seed } = a
      if (a.actor) a.actor.root.visible = false
      let x,
        y = 0,
        z,
        yaw,
        pace = 0,
        lift = 0
      if (vendor) {
        if (!openNow(vendor, hour)) continue
        x = a.x
        z = a.z
        y = a.y
        yaw = a.anchor.angle - site.deck.angle
        const [dx, dz] = localAt(a.anchor, p)
        if (dz > 0.4 && Math.hypot(dx, dz) < 4.6)
          yaw += clamp(Math.atan2(dx, dz), -0.76, 0.76)
        else yaw += 0.38 * Math.sin(0.71 * time + seed)
      } else if (a.pole) {
        if (!openNow(a.pole, hour)) continue
        x = a.x
        z = a.z
        yaw = (a.pole.side * Math.PI) / 2
      } else if (a.photo != null) {
        x = T.MathUtils.lerp(a.path[0][0], a.path[1][0], shot.f)
        z = T.MathUtils.lerp(a.path[0][1], a.path[1][1], shot.f)
        pace = shot.speed
        lift = pulse(shot.t, 0.56, 1.41, 4.32, 5.18)
        yaw = shot.t > 0 && shot.t < 5.5 ? a.aim : shot.yaw
      } else {
        if (!openNow(a, hour) && meeting?.id !== a.id && time >= a.chat)
          continue
        const motion = moveLocal(a, meeting, u, v, step, time < a.chat)
        a.meters = motion.meters
        const [dx, dz] = a.forward
        const q = a.locate(a.meters)
        // Step to the free side of an encounter, within the real footprint of the path.
        if (time >= a.chat && motion.speed > 0.04) {
          const across = (u - q.x) * dz - (v - q.z) * dx
          const along = Math.abs((u - q.x) * dx + (v - q.z) * dz)
          const goal =
            (a.frame === 'beach') === sand && Math.abs(across) < 0.87
              ? -Math.sign(across || 1) *
                (1 - smoothstep(along, 0.7, 2.85)) *
                a.sidestep
              : 0
          const offset = a.offset + clamp(goal - a.offset, -step, step)
          a.offset =
            !offset || a.clear(a.locate(a.meters, offset), 0.32) ? offset : 0
        }
        const posed = a.offset ? a.locate(a.meters, a.offset) : q
        x = posed.x
        y = posed.y
        z = posed.z
        yaw = motion.yaw
        pace = motion.speed
        if (pace === 0 && meeting?.id !== a.id && a.frame === 'deck')
          yaw = (Math.sign(x) * Math.PI) / 2
      }
      const dx = u - x,
        dz = v - z,
        d = Math.hypot(dx, dz)
      if (d > sight || (vendor && d > 32)) continue
      const first = !a.actor
      const { root, pose, bones } = a.actor ?? rig(group, a)
      const talking = a.chat > time && d < 3
      const target = Math.atan2(dx, dz)
      if (talking) {
        pace = 0
        yaw = target
      }
      const run = a.run ? smoothstep(pace, 1.35, 2.72) : 0
      if (first) root.rotation.y = yaw
      else {
        const move = Math.hypot(x - root.position.x, z - root.position.z)
        if (move < 0.4) {
          a.phase += (move * phaseRate(run)) / root.scale.y
          a.distance += move
        }
        if (pace > 0 && move > 1e-4 && move < 0.4)
          yaw = Math.atan2(x - root.position.x, z - root.position.z)
        root.rotation.y +=
          delta(yaw - root.rotation.y) * (1 - Math.exp(-step * 7))
      }
      root.position.set(x, y, z)
      root.visible = true
      a.detail(d, low)
      // The same bottle cap, cup and lip contact as the player. A passerby
      // never changes the player's inventory or emits a consumption event.
      let sip = null
      if (a.drink) {
        const pct = ((time + seed) % (23 + (seed % 9))) / 3.8
        if (pct <= 1)
          sip = {
            kind: a.drink,
            prop: a.drink,
            initial: a.drink === 'water' ? 500 : 3,
            pct,
          }
      }
      pose(
        time + seed,
        a.phase,
        Math.min(1, pace),
        run,
        sip,
        a.drink,
        false,
        0,
        0,
        0,
        step,
        d < 13 ? a.ground : undefined,
      )
      a.gear?.(pace, time)
      const known = !!pack?.locals?.friends?.[a.id]
      if (a.smile)
        a.smile.value = T.MathUtils.damp(
          a.smile.value,
          talking ? 0.9 : known && d < 3 ? 0.71 : d < 2 ? 0.4 : 0.06,
          5,
          step,
        )
      if (
        known &&
        d < 6 &&
        a.locate &&
        !a.gear &&
        !sip &&
        time >= a.chat &&
        Math.cos(target - root.rotation.y) > 0.2
      ) {
        // A returning friend acknowledges us with a brief wave.
        if (!a.wave || time - a.wave > 18) a.wave = time
        const t = time - a.wave
        const weight = pulse(t, 0, 0.37, 1.01, 1.42)
        if (weight) {
          a.hand ??= new T.Vector3()
          a.hand.set(0.376 + 0.069 * Math.sin(11 * t), 1.595, 0.2)
          a.actor.grip(a.hand, 'Left', weight)
        }
      }
      if (talking) bones.Head.rotation.x += 0.068 * Math.sin(4.5 * time)
      else if (!sip && d < 3.5)
        bones.Head.rotation.y +=
          clamp(delta(target - root.rotation.y), -0.48, 0.48) *
          (1 - smoothstep(d, 2, 3.5))
      if (vendor && d < 9) {
        const serve = pulse((time + seed) % 6.8, 0.5, 1.48, 3.57, 4.82)
        if (serve > 0) {
          a.hand ??= new T.Vector3()
          a.hand.set(-0.17 + 0.09 * Math.sin(4 * time), 1.04, 0.45)
          a.actor.grip(a.hand, 'Right', serve)
          bones.Head.rotation.x += serve * 0.17
        }
      }
      if (a.pole) fish(a, time, low)
      if (a.photo != null) poseForShot(a, d < 22 && !talking ? lift : 0)
      // Staff interaction is owned by the kiosk, to keep the order prompt
      // available even with the player directly in front of the window.
      if (a.name && d < best && (a.frame === 'beach') === sand) {
        best = d
        contact = {
          name: a.name,
          id: a.id,
          reply: a.reply,
          again: a.again,
          face: site.deck.angle + target,
          known,
          community: true,
          talk: (state = pack, playerName) => {
            a.chat = time + (a.locate ? 1.65 : 4.5)
            return state
              ? greetCommunity(state, a, site, playerName)
              : { line: a.reply }
          },
        }
      }
    }
    return contact
  }
}

// The clifftop path borrows the same visual rig and equipment as the pier.
export { rig as promenadeRig }
