// A hand closing on something: round a cup, a bottle or a wheel rim; with the
// thumb against the fingers on a packet, a burger or a chip (`pinch`); or with
// a cigarette between the first two fingers (`slot`).
// Everything is solved on the wearer's own skeleton, from its own measured
// arm, palm and finger lengths, so one description of the held thing serves
// any avatar. Renderer-independent: bones are plain Object3Ds.
//
// A round thing leaves one freedom, the side the hand comes from. The solve
// searches that angle together with the elbow's swing for the pose with the
// straightest wrist, then closes each finger until it touches the surface.
import * as T from 'three'

const vec = () => new T.Vector3()
const clamp = (x, a, b) => Math.min(b, Math.max(a, x))
// A right-handed rotation with X along `x` and Y as near `y` as it can be.
const basis = (x, y, out) => {
  const yy = vec().copy(y).addScaledVector(x, -y.dot(x)).normalize()
  return out.setFromRotationMatrix(
    new T.Matrix4().makeBasis(x, yy, vec().crossVectors(x, yy)),
  )
}

// One arm's anatomy, measured once at rest in `root` space. `bones` maps
// Biped names to bones; `side` is 'L' or 'R'. The model must be in its rest
// pose and already at its worn scale.
export function limb(root, bones, side) {
  const part = (n) => bones[`Bip01_${side}_${n}`]
  const upper = part('UpperArm'),
    fore = part('Forearm'),
    hand = part('Hand')
  if (!upper || !fore || !hand || !part('Finger2')) return null
  root.updateMatrixWorld(true)
  const at = (o) => root.worldToLocal(o.getWorldPosition(vec()))
  const sign = side === 'L' ? 1 : -1
  // Joint offsets do not change with the pose, so lengths and the hand's
  // own directions can be read from them whatever the arm is doing.
  const scale = hand.getWorldScale(vec()).x / root.getWorldScale(vec()).x
  const local = (v) => v
  // The hand's own directions: along the palm, across it to the thumb side,
  // and out of the palm.
  const fwd = part('Finger2').position.clone()
  const palmLength = fwd.length() * scale
  fwd.normalize()
  const across = part('Finger1').position.clone().sub(part('Finger4').position)
  across.addScaledVector(fwd, -across.dot(fwd)).normalize()
  const normal = sign > 0 ? vec().crossVectors(fwd, across) : vec().crossVectors(across, fwd)
  const size = palmLength / 0.095
  const me = {
    side,
    sign,
    root,
    upper,
    fore,
    hand,
    scale,
    a: fore.position.length() * scale,
    b: hand.position.length() * scale,
    size,
    palmLength,
    // Where a held surface meets the palm, in along / across / out-of-palm
    // coordinates from the wrist.
    palm: [0.74 * palmLength, 0, 0.017 * size],
    // Between the first two fingertips of an easy hand, in the same
    // coordinates: where something slim is held.
    tips: [1.78 * palmLength, 0.012 * size, 0.03 * size],
    // Half a finger's thickness: bone lines stop this far off a surface.
    pad: 0.0085 * size,
    frame: basis(local(fwd.clone()), local(across.clone()), new T.Quaternion()),
    fwd: local(fwd.clone()),
    across: local(across.clone()),
    normal: local(normal.clone()),
    fingers: [],
    wraps: new Map(),
    state: null,
  }
  // Finger chains in the hand's own space: where each joint sits and how it
  // is turned at rest. The last bone has no child, so its tip is estimated.
  for (let f = 0; f < 5; f++) {
    const chain = ['', '1', '2'].map((n) => part(`Finger${f}${n}`))
    if (chain.some((b) => !b)) continue
    const steps = chain.map((b, i) => ({
      bone: b,
      rest: b.quaternion.clone(),
      offset: b.position.clone(),
      reach: i < 2 ? chain[i + 1].position.clone() : chain[2].position.clone().multiplyScalar(0.85),
    }))
    me.fingers.push({ thumb: f === 0, steps })
  }
  me.restTwist = twistAtRest(me, at)
  return me
}
// How far the hand is turned about the forearm in the rest pose, where the
// skin was bound: the forearm bone takes part of any turn away from this.
function twistAtRest(me, at) {
  const s = at(me.upper),
    e = at(me.fore),
    w = at(me.hand)
  const u = e.clone().sub(s).normalize(),
    f = w.clone().sub(e).normalize()
  const h = vec().crossVectors(f, u).normalize()
  const q = me.root
    .getWorldQuaternion(new T.Quaternion())
    .invert()
    .multiply(me.hand.getWorldQuaternion(new T.Quaternion()))
  return wristAngles(
    f,
    h,
    me.fwd.clone().applyQuaternion(q),
    me.across.clone().applyQuaternion(q),
    me.sign,
  ).twist
}
// The wrist as anatomy has it: turn about the forearm (0 with the thumb up
// and the elbow bent ahead), bend toward the palm (flex, negative is back),
// and tilt toward the thumb (deviation). `f` is the forearm's direction, `h`
// the elbow's hinge, `fwd` and `across` the hand's own lines.
const sw = vec(),
  ar = vec(),
  t0 = vec(),
  tmp = vec()
export function wristAngles(f, h, fwd, across, sign, out = {}) {
  const c = clamp(f.dot(fwd), -1, 1),
    bend = Math.acos(c)
  sw.crossVectors(f, fwd)
  const s = sw.length()
  ar.copy(across)
  if (s > 1e-6) {
    sw.multiplyScalar(1 / s)
    // The thumb line with the bend taken out, to read the turn alone.
    ar.applyAxisAngle(sw, -bend)
  } else sw.set(0, 0, 0)
  t0.crossVectors(f, h)
  out.twist = Math.atan2(tmp.crossVectors(t0, ar).dot(f), t0.dot(ar))
  out.bend = bend
  out.flex = sign * -bend * sw.dot(ar)
  out.deviation = bend * sw.dot(tmp.crossVectors(f, ar))
  return out
}

// Finger turns that close this hand on a round thing of `radius`, cached:
// the hand always meets the surface the same way, whatever side it comes from.
// `along` lays the thumb up a rail instead of round it, as a driver rests it.
function wrap(me, radius, spread = 1, lean = 0, along = false) {
  // The cylinder can run diagonally across the palm. Bucket the eased
  // angle to keep the cached finger poses bounded during a moving grasp.
  lean = Math.round(lean * 20) / 20
  const id = Math.round(radius * 1000) + ':' + spread + ':' + lean + (along ? ':along' : '')
  if (me.wraps.has(id)) return me.wraps.get(id)
  // Joint offsets are in the model's own units; bring the rest to them.
  const k = 1 / me.scale
  const [pf, pa, pn] = me.palm
  const line = me.across.clone().multiplyScalar(Math.cos(lean)).addScaledVector(me.fwd, me.sign * Math.sin(lean))
  const centre = vec()
    .addScaledVector(me.fwd, pf * k)
    .addScaledVector(me.across, pa * k)
    .addScaledVector(me.normal, (pn + radius) * k)
  const want = (radius + me.pad) * k
  const off = (p) => {
    tmp.copy(p).sub(centre)
    return tmp.addScaledVector(line, -tmp.dot(line)).length()
  }
  const turns = []
  for (const finger of me.fingers) {
    if (finger.thumb && along) {
      turns.push(...laid(me, finger, centre, line, radius, k))
      continue
    }
    let turned = new T.Quaternion(),
      joint = null,
      hinge = null
    const limits = finger.thumb ? [1.25, 0.8, 1.0] : [1.5, 1.75, 1.3]
    finger.steps.forEach((step, k) => {
      joint = joint ? joint : step.offset.clone()
      const base = turned.clone().multiply(step.rest)
      const dir = step.reach.clone().applyQuaternion(base)
      // A segment touches with its end or, on something slim, its middle.
      const gap = (a, axis) => {
        const to = dir.clone().applyAxisAngle(axis, a)
        return (
          Math.min(off(joint.clone().add(to)), finger.thumb ? Infinity : off(joint.clone().addScaledVector(to, 0.5))) - want
        )
      }
      // Toward the thing's axis, square to it.
      const inward = centre.clone().sub(joint)
      inward.addScaledVector(line, -inward.dot(line))
      // Fingers hinge across the palm and close toward it, every joint
      // about the line the first one turns on. A thumb lying inside the
      // thing first swings out of the palm to clear it; after that its
      // joints close on whatever is there.
      const within = gap(0, me.across) < 0
      hinge ??= vec().crossVectors(dir, me.normal).normalize()
      const axis = !finger.thumb
        ? hinge
        : k === 0 && within
          ? vec().crossVectors(dir, me.normal).normalize()
          : vec().crossVectors(dir, inward).normalize()
      // Open (or swing clear) while inside the surface, else close to touch.
      const way = within && !(finger.thumb && k === 0) ? -1 : 1
      const most = way < 0 ? 0.5 : limits[k]
      const clear = (a) => (within ? gap(a, axis) >= 0 : gap(a, axis) <= 0)
      let best = null
      for (let a = 0.05; a <= most + 1e-6; a += 0.05) {
        if (!clear(way * a)) continue
        let lo = a - 0.05,
          hi = a
        for (let i = 0; i < 12; i++) {
          const mid = (lo + hi) / 2
          if (clear(way * mid)) hi = mid
          else lo = mid
        }
        best = way * hi
        break
      }
      if (best === null) {
        // Nothing to touch within reach: stop where it comes nearest.
        let near = Infinity
        for (let a = 0; a <= most + 1e-6; a += 0.05) {
          const d = Math.abs(gap(way * a, axis))
          if (d < near) {
            near = d
            best = way * a
          }
        }
      }
      best *= spread
      const now = new T.Quaternion().setFromAxisAngle(axis, best).multiply(base)
      turns.push({ bone: step.bone, turn: turned.clone().invert().multiply(now) })
      joint = joint.clone().add(dir.clone().applyAxisAngle(axis, best))
      turned = now
    })
  }
  me.wraps.set(id, turns)
  return turns
}

// A thumb laid along a rail. Each joint sits its own thickness off the
// surface, on the side the fingers do not close over, and the length left
// over runs up the rail. Seen in photographs of hands at nine and three.
const LAID = [[0.5, 0.0125], [1.2, 0.011], [1.5, 0.0095]]
function laid(me, finger, centre, line, radius, k) {
  // Round the rail from the palm toward the back of the hand's reach.
  const low = me.normal.clone().negate()
  low.addScaledVector(line, -low.dot(line)).normalize()
  const front = me.fwd.clone().negate()
  front.addScaledVector(line, -front.dot(line)).addScaledVector(low, -front.dot(low)).normalize()
  let joint = finger.steps[0].offset.clone(),
    turned = new T.Quaternion()
  return finger.steps.map((step, i) => {
    const base = turned.clone().multiply(step.rest)
    const dir = step.reach.clone().applyQuaternion(base)
    const [angle, skin] = LAID[i]
    const off = (radius + skin * me.size) * k
    const from = joint.clone().sub(centre)
    const up = from.dot(line)
    from.addScaledVector(line, -up)
    const spot = low.clone().multiplyScalar(Math.cos(angle) * off).addScaledVector(front, Math.sin(angle) * off)
    const across = spot.clone().sub(from)
    const length = dir.length()
    if (across.length() > length * 0.96) across.setLength(length * 0.96)
    const to = across.addScaledVector(line, Math.sqrt(length * length - across.lengthSq())).normalize()
    const now = new T.Quaternion().setFromUnitVectors(dir.normalize(), to).multiply(base)
    const turn = turned.clone().invert().multiply(now)
    joint = joint.clone().addScaledVector(to, length)
    turned = now
    return { bone: step.bone, turn }
  })
}

// One finger bent at its joints by `angles`, in the hand's own space: the
// turns, and where each joint and the tip come to.
function bent(me, finger, angles) {
  const hinge = vec()
  let joint = finger.steps[0].offset.clone(),
    turned = new T.Quaternion()
  const points = [joint.clone()],
    turns = []
  finger.steps.forEach((step, k) => {
    const base = turned.clone().multiply(step.rest)
    const dir = step.reach.clone().applyQuaternion(base)
    if (!k) hinge.crossVectors(dir, me.normal).normalize()
    const now = new T.Quaternion().setFromAxisAngle(hinge, angles[k]).multiply(base)
    turns.push({ bone: step.bone, turn: turned.clone().invert().multiply(now) })
    joint = joint.clone().add(step.reach.clone().applyQuaternion(now))
    points.push(joint)
    turned = now
  })
  return { turns, points }
}
// A point of the hand's own space as along / across / out-of-palm metres.
const coords = (me, p) => [p.dot(me.fwd), p.dot(me.across), p.dot(me.normal)].map((x) => x * me.scale)
const easy = (f) => [0.3 + 0.1 * f, 0.4 + 0.08 * f, 0.22 + 0.04 * f]
// Thumb on one side, fingers flat on the other, of something `thick`. Slim
// things meet at the first two fingertips, the other fingers easy.
function pinch(me, thick) {
  const id = 'pinch' + Math.round(thick * 1000)
  if (me.wraps.has(id)) return me.wraps.get(id)
  const slim = thick < 0.02
  // For a wide grip the knuckles fold under the edge. Work in the plane
  // of the package, then rotate the contact points back into palm space.
  const tilt = clamp((thick - 0.045) * 16, 0, 0.48)
  const c = Math.cos(tilt),
    s = Math.sin(tilt)
  const face = Math.max(0.012 * me.size, 0.046 * me.size - thick / 2) - s * me.palmLength
  const point = (x, y, z) => [c * x - s * z, y, s * x + c * z]
  const turns = []
  const tips = []
  for (const [i, finger] of me.fingers.entries()) {
    if (finger.thumb) continue
    if (slim && i > 2) {
      turns.push(...bent(me, finger, easy(i)).turns)
      continue
    }
    // Curl until the tip's pad is on that side.
    const at = (k) => bent(me, finger, [tilt + 0.75 * k, 0.8 * k, 0.45 * k])
    const out = (k) => {
      const [x, , z] = coords(me, at(k).points[3])
      return c * z - s * x - (face - me.pad)
    }
    let lo = tilt ? -0.85 : -0.35,
      hi = 1.2
    for (let n = 0; n < 24; n++) {
      const mid = (lo + hi) / 2
      if (out(mid) > 0) hi = mid
      else lo = mid
    }
    const got = at(hi)
    turns.push(...got.turns)
    if (i < 3) tips.push(coords(me, got.points[3]))
  }
  const tip = tips[0].map((x, i) => (x + tips[1][i]) / 2)
  const middle = face + thick / 2
  const along = tilt ? c * me.palmLength + 0.023 : tip[0]
  // Grip thin items at the fingertips. Draw thick items back toward the knuckles.
  const thumb = me.fingers.find((f) => f.thumb)
  if (thumb) {
    const [x, y, z] = point(
      along - (tilt ? 0.018 : 0.004 + 0.45 * thick),
      tip[1] + (tilt ? 0.023 : 0.1 * thick),
      face + thick + me.pad,
    )
    const goal = vec()
      .addScaledVector(me.fwd, x / me.scale)
      .addScaledVector(me.across, y / me.scale)
      .addScaledVector(me.normal, z / me.scale)
    // Keep the last thumb joint behind the edge. Otherwise the tip can
    // reach the far plane by going straight through the side of the box.
    const corner = goal.clone()
      .addScaledVector(me.fwd, -0.032 * c / me.scale)
      .addScaledVector(me.normal, -0.032 * s / me.scale)
    const own = thumb.steps.map(() => new T.Quaternion()),
      most = tilt ? [1.65, 0.85, 1.32] : [1.3, 0.75, 0.8]
    const chain = () => {
      const turned = new T.Quaternion(),
        joint = thumb.steps[0].offset.clone(),
        out = [joint.clone()],
        frames = []
      thumb.steps.forEach((step, k) => {
        turned.multiply(own[k]).multiply(step.rest)
        frames.push(turned.clone())
        joint.add(step.reach.clone().applyQuaternion(turned))
        out.push(joint.clone())
      })
      return { out, frames }
    }
    for (let n = 0; n < 60; n++)
      for (let k = 2; k >= 0; k--) {
        const { out, frames } = chain()
        const edge = tilt && k < 2
        const a = out[edge ? 2 : 3].clone().sub(out[k]).normalize(),
          b = (edge ? corner : goal).clone().sub(out[k]).normalize()
        const by = new T.Quaternion().slerp(new T.Quaternion().setFromUnitVectors(a, b), 0.5)
        // `own` turns a joint in its parent's frame.
        const above = k ? frames[k - 1] : new T.Quaternion()
        own[k].premultiply(above.clone().invert().multiply(by).multiply(above))
        const angle = 2 * Math.acos(Math.min(1, Math.abs(own[k].w)))
        if (angle > most[k]) own[k].slerp(new T.Quaternion(), 1 - most[k] / angle)
      }
    thumb.steps.forEach((step, k) => turns.push({ bone: step.bone, turn: own[k].clone().multiply(step.rest) }))
  }
  const way = { turns, point: point(along, tip[1], middle), tilt }
  me.wraps.set(id, way)
  return way
}
// Something slim between the first two fingers, near their last joints, the
// other fingers curled a little more.
function slot(me) {
  if (me.wraps.has('slot')) return me.wraps.get('slot')
  const turns = [],
    at = [0, 0, 0],
    bend = [0.1, 0.14, 0.12]
  for (const [i, finger] of me.fingers.entries()) {
    if (finger.thumb) continue
    const got = bent(me, finger, i < 3 ? bend : easy(i + 1))
    turns.push(...got.turns)
    if (i < 3)
      coords(me, got.points[1].clone().lerp(got.points[2], 0.85)).forEach((x, j) => (at[j] += x / 2))
  }
  // Those fingers are bent here, so the thing leans with them.
  const way = { turns, point: at, tilt: bend[0] + bend[1] }
  me.wraps.set('slot', way)
  return way
}

// Per-candidate scratch.
const S = vec(),
  D = vec(),
  Dn = vec(),
  P = vec(),
  W = vec(),
  E = vec(),
  pole = vec(),
  side2 = vec(),
  b1 = vec(),
  b2 = vec(),
  e = vec(),
  fw = vec(),
  ac = vec(),
  u = vec(),
  f = vec(),
  h = vec(),
  away = vec(),
  grip = vec(),
  b3 = vec(),
  angles = {}
function candidate(me, target, theta, phi, lean, keep) {
  // The palm faces the axis from angle `theta` around it. The knuckles may
  // lie a little oblique to the axis (`lean`), as a real grasp does.
  if (target.flat) {
    // A hand laid on something: the palm faces `up`; `theta` turns the
    // hand about that line.
    e.copy(target.up).multiplyScalar(lean || 1)
    ac.copy(b1).multiplyScalar(Math.cos(theta)).addScaledVector(b2, Math.sin(theta))
  } else {
    e.copy(b1).multiplyScalar(Math.cos(theta)).addScaledVector(b2, Math.sin(theta))
    ac.copy(target.up)
    if (lean) ac.multiplyScalar(Math.cos(lean)).addScaledVector(away.crossVectors(e, target.up), Math.sin(lean))
  }
  if (me.sign > 0) fw.crossVectors(ac, e)
  else fw.crossVectors(e, ac)
  const { way } = target
  const [pf, pa, pn] = way ? way.point : target.tips ? me.tips : me.palm
  P.copy(target.at).addScaledVector(e, target.flat ? 0 : -target.radius)
  // Held by its edge: the fingers stop short of the middle.
  if (target.rim) P.addScaledVector(fw, -target.rim)
  grip.copy(target.flat ? fw : e)
  if (way?.tilt) {
    // From the fingers' line to the palm's.
    const c = Math.cos(way.tilt),
      s = Math.sin(way.tilt)
    b3.copy(fw)
    fw.multiplyScalar(c).addScaledVector(e, -s)
    e.multiplyScalar(c).addScaledVector(b3, s)
  }
  W.copy(P).addScaledVector(fw, -pf).addScaledVector(ac, -pa).addScaledVector(e, -pn)
  D.copy(W).sub(S)
  const far = D.length(),
    d = clamp(far, Math.abs(me.a - me.b) + 0.004, me.a + me.b - 0.004)
  Dn.copy(D).multiplyScalar(1 / Math.max(1e-6, far))
  const along = (me.a * me.a + d * d - me.b * me.b) / (2 * d),
    out = Math.sqrt(Math.max(1e-8, me.a * me.a - along * along))
  // The elbow hangs down and a little out and back; `phi` swings it round.
  pole.set(me.sign * 0.3, -1, -0.25)
  pole.addScaledVector(Dn, -pole.dot(Dn)).normalize()
  side2.crossVectors(Dn, pole)
  E.copy(S)
    .addScaledVector(Dn, along)
    .addScaledVector(pole, out * Math.cos(phi))
    .addScaledVector(side2, out * Math.sin(phi))
  u.copy(E).sub(S).normalize()
  // The wrist the arm can actually reach.
  W.copy(S).addScaledVector(Dn, d)
  f.copy(W).sub(E).normalize()
  h.crossVectors(f, u).normalize()
  wristAngles(f, h, fw, ac, me.sign, angles)
  if (keep) return
  const { flex, deviation, twist } = angles
  // A relaxed grasp sits a little bent back; sideways tilt is the scarce one.
  let cost =
    (flex + 0.22) ** 2 +
    0.6 * deviation ** 2 +
    6 * Math.max(0, Math.abs(deviation) - 0.2) ** 2 +
    0.1 * twist ** 2 +
    30 * Math.max(0, Math.abs(twist) - 1.35) ** 2 +
    0.06 * phi * phi +
    (target.flat ? 0 : 0.8 * lean * lean) +
    200 * Math.max(0, far - d) ** 2
  // Elbows stay well below the shoulder and outside the ribs, unless the
  // caller says where this one rests (a sill, a roof edge).
  if (target.elbow) cost += 40 * E.distanceToSquared(target.elbow)
  else cost += 5 * Math.max(0, E.y - (S.y - 0.16)) ** 2 + 80 * Math.max(0, E.y - (S.y - 0.03)) ** 2
  // A side the palm would rather face, for things gripped the same way
  // every time (a wheel rim from outside).
  if (target.face) cost += target.facing * (1 - (target.flat ? grip : e).dot(target.face))
  // Two ways up for the same hold: keep to the one it has.
  if (target.flip && me.state && me.state.lean !== lean) cost += 0.3
  const inside = target.half - me.sign * (E.x - target.middle)
  if (inside > 0 && E.z < target.front) cost += 90 * inside * inside
  // The hand never sits between the thing and the mouth it is going to.
  if (target.mouth) {
    away.copy(target.mouth).sub(target.at)
    if (!target.flat) away.addScaledVector(ac, -away.dot(ac))
    const span = away.length()
    if (span > 1e-4) cost += 2.5 * target.sip * Math.max(0, -grip.dot(away) / span) ** 2
  }
  return cost
}

// What a hand meets on a held thing, from the thing's own `userData.hold`, in
// its parent's space: a round surface, or two sides a thumb and fingers close
// on. `change` overrides parts of it for one use.
export function holdOf(obj, change) {
  if (!obj.userData.hold) return null
  const own = { ...obj.userData.hold, ...change }
  const size = own.scale ?? 1
  const line = (v) => new T.Vector3(...v).applyQuaternion(obj.quaternion)
  if (!own.pinch) {
    const up = line([0, 1, 0])
    return {
      up,
      radius: own.radius * size,
      lean: own.lean,
      at: obj.position.clone().addScaledVector(up, own.at * size),
      thing: obj,
    }
  }
  return {
    up: line(own.normal),
    pinch: own.pinch * size,
    rim: own.rim * size,
    face: own.into ? line(own.into) : null,
    facing: own.into ? 0.8 : 0.25,
    at: obj.position.clone().add(line(own.centre ?? [0, 0, 0])),
    thing: obj,
  }
}

// Close `me` on `target`: { at, up, radius } in root space (a point on the
// axis at grip height, the axis toward the thumb, the surface radius). Or
// { at, up, pinch } for something that thick, `up` square to the side the
// fingers lie on and out of the palm (`flip`: either way up), gripped `rim`
// metres short of `at`; or { at, up, slot } for something slim along `up`,
// its near end out of the palm. `face` is then where the fingers point.
// With optional { mouth, sip }, the body's { middle, half, front } to keep the
// elbow clear of, and { swing } to hold the elbow near where it hangs.
// `weight` blends from the pose the bones already hold. A smaller
// `closure` lets the fingers relax while the wrist is still guided.
// Returns what was reached, for callers that move the thing to the hand.
const Qc = new T.Quaternion(),
  Qu = new T.Quaternion(),
  Qf = new T.Quaternion(),
  Qh = new T.Quaternion(),
  Ql = new T.Quaternion(),
  inv = new T.Quaternion(),
  m = vec()
export function grasp(me, target, weight = 1, dt = 0) {
  const { root, upper, fore, hand } = me
  upper.updateWorldMatrix(true, false)
  root.worldToLocal(upper.getWorldPosition(S))
  root.getWorldQuaternion(inv).invert()
  upper.parent.getWorldQuaternion(Qc).premultiply(inv)
  target.middle ??= 0
  target.half ??= 0.13 * me.size
  target.front ??= 0.12
  target.sip ??= 0
  target.way = target.pinch ? pinch(me, target.pinch) : target.slot ? slot(me) : null
  if (target.way) target.flat = true
  // Any two directions square to the axis.
  b1.set(1, 0, 0)
  if (Math.abs(target.up.x) > 0.9) b1.set(0, 0, 1)
  b1.addScaledVector(target.up, -b1.dot(target.up)).normalize()
  b2.crossVectors(target.up, b1)
  let best = Infinity,
    theta = 0,
    phi = 0,
    lean = 0
  const most = target.flat ? 0 : target.lean ?? 0.3
  // How far the elbow may swing from where it hangs: all the way for a
  // thing carried about, little for one held in the same place for hours.
  const [low, high] = target.swing ?? [-1.5, 1.5]
  target.facing ??= 0.25
  const scan = (t0, t1, ts, p0, p1, ps) => {
    for (const l of target.flip ? [1, -1] : most ? [-most, -most / 2, 0, most / 2, most] : [0])
      for (let t = t0; t <= t1 + 1e-6; t += ts)
        for (let p = p0; p <= p1 + 1e-6; p += ps) {
          if (p < low - 1e-6 || p > high + 1e-6) continue
          const c = candidate(me, target, t, p, l)
          if (c < best) {
            best = c
            theta = t
            phi = p
            lean = l
          }
        }
  }
  scan(-Math.PI, Math.PI - 0.01, Math.PI / 12, low, high, Math.min(0.25, (high - low) / 2))
  for (const [ts, ps] of [[Math.PI / 36, 0.08], [Math.PI / 108, 0.027]]) {
    const t = theta,
      p = phi
    scan(t - 2 * ts, t + 2 * ts, ts, p - 2 * ps, p + 2 * ps, ps)
  }
  // Ease toward the answer so a change of best side is a move, not a cut.
  const was = me.state
  if (was && dt > 0 && weight > 0.02) {
    const k = 1 - Math.exp(-10 * dt)
    let turn = theta - was.theta
    turn = Math.atan2(Math.sin(turn), Math.cos(turn))
    theta = was.theta + turn * k
    phi = was.phi + (phi - was.phi) * k
    // On a flat target lean selects a side. Blending in a round grip's
    // angle would shrink the palm normal and break the wrist rotation.
    if (!target.flat) lean = was.lean + (lean - was.lean) * k
  }
  me.state = { theta, phi, lean }
  candidate(me, target, theta, phi, lean, true)
  // Biped bones run along X and hinge about Z.
  basis(u, m.crossVectors(h, u), Qu)
  basis(f, m.crossVectors(h, f), Qf)
  // The forearm takes part of the hand's turn so the wrist skin does not wring.
  let turn = angles.twist - me.restTwist
  turn = Math.atan2(Math.sin(turn), Math.cos(turn))
  Qf.multiply(Ql.setFromAxisAngle(m.set(1, 0, 0), 0.55 * turn))
  basis(fw, ac, Qh).multiply(Ql.copy(me.frame).invert())
  upper.quaternion.slerp(Ql.copy(Qc).invert().multiply(Qu), weight)
  fore.quaternion.slerp(Ql.copy(Qu).invert().multiply(Qf), weight)
  hand.quaternion.slerp(Ql.copy(Qf).invert().multiply(Qh), weight)
  // A laid hand keeps its fingers easy, as if over something very wide.
  for (const { bone, turn: q } of target.way?.turns ??
    wrap(me, target.flat ? target.radius ?? 0.16 : target.radius, target.spread ?? 1, target.flat ? 0 : lean, target.along))
    bone.quaternion.slerp(q, weight * (target.closure ?? 1))
  const [pf, pa, pn] = target.way?.point ?? (target.tips ? me.tips : me.palm)
  return {
    // How far the thing must move for the palm to be on it.
    miss: D.copy(W).addScaledVector(fw, pf).addScaledVector(ac, pa).addScaledVector(e, pn).sub(P).clone(),
    ...angles,
    theta,
    phi,
  }
}
// Forget the eased side and swing, for when the hand lets go.
export const release = (me) => me && (me.state = null)

// Measured on the bones as they are now, for checks and the lab: the wrist's
// angles, and how each fingertip and the palm sit on a round thing.
export function reading(me, target) {
  const { root } = me
  root.updateMatrixWorld(true)
  const at = (o) => root.worldToLocal(o.getWorldPosition(vec()))
  const s = at(me.upper),
    el = at(me.fore),
    w = at(me.hand)
  const uu = el.clone().sub(s).normalize(),
    ff = w.clone().sub(el).normalize(),
    hh = vec().crossVectors(ff, uu).normalize()
  const q = root
    .getWorldQuaternion(new T.Quaternion())
    .invert()
    .multiply(me.hand.getWorldQuaternion(new T.Quaternion()))
  const out = wristAngles(
    ff,
    hh,
    me.fwd.clone().applyQuaternion(q),
    me.across.clone().applyQuaternion(q),
    me.sign,
    { shoulder: s, elbow: el, wrist: w },
  )
  if (!target) return out
  if (target.way) return grasped(me, target, w, q, at, out)
  const from = (p) => {
    const r = p.clone().sub(target.at)
    return r.addScaledVector(target.up, -r.dot(target.up)).length() - target.radius
  }
  const [pf, pa, pn] = me.palm
  const palm = w
    .clone()
    .addScaledVector(me.fwd.clone().applyQuaternion(q), pf)
    .addScaledVector(me.across.clone().applyQuaternion(q), pa)
    .addScaledVector(me.normal.clone().applyQuaternion(q), pn)
  out.palm = from(palm)
  out.along = palm.clone().sub(target.at).dot(target.up)
  out.tips = me.fingers.map(({ steps }) => {
    const last = steps[2].bone
    return from(root.worldToLocal(last.localToWorld(steps[2].reach.clone())))
  })
  return out
}
// The same for a pinch or a slot: how far each finger's pad is off the side it
// should be on, and the held point off the thing.
function grasped(me, target, w, q, at, out) {
  const [pf, pa, pn] = target.way.point
  const point = w
    .clone()
    .addScaledVector(me.fwd.clone().applyQuaternion(q), pf)
    .addScaledVector(me.across.clone().applyQuaternion(q), pa)
    .addScaledVector(me.normal.clone().applyQuaternion(q), pn)
  out.off = Math.max(0, point.distanceTo(target.at) - (target.rim ?? 0))
  const tip = ({ steps }) => at(steps[2].bone) && me.root.worldToLocal(steps[2].bone.localToWorld(steps[2].reach.clone()))
  out.tips = me.fingers.map((f) => {
    const r = tip(f).sub(target.at)
    if (target.pinch && f.thumb) {
      out.thumb = r.dot(target.up) - target.pinch / 2 - me.pad
      if (target.face) {
        out.depth = r.dot(target.face)
        out.joint = at(f.steps[2].bone).sub(target.at).dot(target.face)
      }
    }
    const side = Math.abs(r.dot(target.up))
    return target.pinch ? side - target.pinch / 2 - me.pad : r.addScaledVector(target.up, -r.dot(target.up)).length()
  })
  return out
}
