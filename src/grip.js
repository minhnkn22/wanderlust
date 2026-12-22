import { swatch } from './textiles'
import { gesture, smokePose, ease } from './rituals'
import { fabric as customJacketTone, jeans, pigment, sleeves } from './identity'
import { snackRack, taste, animateDrink } from './refreshments'
import { skinMaterial } from './skin'
import { cigarette, lighter } from './ember'
import * as T from 'three'
import { unpack } from './meshkit'
import rig from './assets/grip.bin?inline&url'
import { paint } from './geometry'
import { cabinBody } from './cabinBody'
import { driverSeat } from './cabinSystems.js'
import { holdOf } from './hold.js'

function poses() {
  const buf = unpack(rig).buffer,
    [n, count] = new Uint32Array(buf, 0, 2)
  const shapes = []
  for (let i = 0; i < 3; i++) {
    const p = new Int16Array(buf, 8 + i * n * 6, n * 3)
    const g = new T.BufferGeometry()
    g.setAttribute(
      'position',
      new T.Float32BufferAttribute(
        Float32Array.from(p, (x) => x / 100000),
        3,
      ),
    )
    g.setIndex(
      new T.BufferAttribute(new Uint16Array(buf, 8 + 18 * n, count), 1),
    )
    g.computeVertexNormals()
    shapes.push(g)
  }
  const hand = shapes.shift()
  for (const key of ['position', 'normal'])
    hand.morphAttributes[key] = shapes.map((g) => g.attributes[key])
  const rest = new Int16Array(buf, 8 + 18 * n + count * 2, 3 * n)
  hand.setAttribute(
    'rest',
    new T.Float32BufferAttribute(
      Float32Array.from(rest, (x) => x * 0.01),
      3,
    ),
  )
  return hand
}
const vec = (...p) => new T.Vector3(...p)
const up = vec(0, 1, 0)
const rot = (x, y, z) => new T.Quaternion().setFromEuler(new T.Euler(x, y, z))
function sleeve(profile) {
  if (profile.length < 8)
    return new T.LatheGeometry(
      profile.map(([h, r]) => new T.Vector2(r, h)),
      32,
    )
  const path = new T.SplineCurve(profile.map(([h, r]) => new T.Vector2(r, h)))
  const g = new T.LatheGeometry(path.getPoints(64), 56)
  const v = g.attributes.position
  for (let i = 0; i < v.count; i++) {
    const x = v.getX(i),
      y = v.getY(i),
      z = v.getZ(i)
    const a = Math.atan2(x, z)
    const fold =
      Math.sin(52 * y + 2.4 * Math.cos(a + 8 * y)) +
      0.48 * Math.sin(96 * y + 1.45 * Math.sin(4 * a)) +
      0.33 * Math.sin(11 * a + 10 * y)
    const w = 1 + (0.016 + 0.034 * Math.exp(-Math.abs(y - 0.455) * 12)) * fold
    v.setXYZ(i, x * w, y, z * w)
  }
  g.computeVertexNormals()
  return g
}
export function driver({
  arms,
  wheel,
  box,
  ball,
  rod,
  item,
  black,
  metal,
  light,
  rubber,
  skin,
  rim,
}) {
  const palm = poses()
  // The chosen ready-made character, when there is one. Everything below
  // still decides where each hand is and what it holds; the figure's own
  // arms are then solved to that, and the built arms stay hidden.
  const figure = cabinBody(arms, wheel, rim)
  const { slide } = driverSeat
  const eye = vec(...driverSeat.eye)
  let bodyRoll = 0,
    seatedOnce = false

  const cloth = new T.MeshStandardMaterial({ roughness: 0.91 })
  // Preserve the dye selected in the studio while carrying the weave
  // and highlights from the same fabric scans used on the walking rig.
  const dress = (m, type, u, v, strength) => {
    const fabric = swatch(type, u, v)
    m.normalMap = fabric.normalMap
    m.normalScale.setScalar(strength)
    m.roughnessMap = fabric.map
    m.roughness = 0.92
    m.onBeforeCompile = (shader) => {
      shader.fragmentShader = shader.fragmentShader.replace(
        '#include <roughnessmap_fragment>',
        `
      float weave=texture2D(roughnessMap,vRoughnessMapUv).g;
      float roughnessFactor=clamp(roughness+weave*.32-.115,.59,.98);
      diffuseColor.rgb*=.82+.54*weave;`,
      )
    }
    m.customProgramCacheKey = () => 'weave-v1'
    m.userData.cabinOnly = true
  }
  dress(cloth, 'jersey', 1.9, 1.6, 0.59)
  cloth.color.set(0x2b3546)
  cloth.userData.cabinOnly = true
  const denim = cloth.clone()
  dress(denim, 'blue', 2.1, 2.7, 0.58)
  denim.color.set(0x30415c)
  cloth.color = customJacketTone
  const arm = new T.MeshStandardMaterial({ roughness: 0.62 })
  arm.color = pigment
  arm.userData.cabinOnly = true
  denim.color = jeans
  const face = paint(160, 160, (c) => {
    c.fillStyle = '#111923'
    c.fillRect(0, 0, 160, 160)
    c.translate(80, 80)
    for (let i = 0; i < 60; i++) {
      c.rotate(Math.PI / 30)
      c.fillStyle = '#ebdbbf'
      c.fillRect(-1, -72, i % 5 ? 1 : 4, i % 5 ? 6 : 14)
    }
    c.fillStyle = '#cebf94'
    c.textAlign = 'center'
    c.font = 'bold 10px Arial'
    c.fillText('COAST', 0, -28)
  })
  const dial = new T.MeshBasicMaterial({ map: face })
  const pointers = []
  const pair = [-1, 1].map((s) => {
    const hand = new T.Group()
    arms.add(hand)
    const axis = vec(0, 0, 1)
    const dermis = skinMaterial(skin, axis)
    dermis.color = pigment
    dermis.side = T.FrontSide
    const mesh = item(palm, dermis, 0, 0, 0, hand)
    mesh.scale.x = -s
    const fore = new T.Group()
    arms.add(fore)
    const upper = new T.Group()
    arms.add(upper)
    const shape = (parent, mat, profile) =>
      item(sleeve(profile), mat, 0, 0, 0, parent)
    const covers = []
    const bareSkin = []
    bareSkin.push(shape(upper, cloth, [
      [-0.12, 0.01],
      [0, 0.059],
      [0.09, 0.069],
      [0.4, 0.068],
      [0.6, 0.065],
      [0.72, 0.07],
      [0.83, 0.078],
      [1, 0.073],
      [1.1, 0.036],
    ]))
    bareSkin.push(shape(fore, cloth, [
      [-0.13, 0.001],
      [-0.1, 0.046],
      [0.08, 0.061],
      [0.25, 0.062],
      [0.35, 0.054],
      [0.37, 0.056],
      [0.48, 0.05],
      [0.53, 0.052],
      [0.57, 0.048],
      [0.6, 0.045],
    ]))
    covers.push(shape(fore, black, [
      [0.57, 0.049],
      [0.58, 0.05],
      [0.65, 0.046],
      [0.665, 0.046],
      [0.67, 0.039],
    ]))
    // Ribbing and the turned-back seam at the cuff.
    for (let i = 0; i < 5; i++)
      covers.push(shape(fore, i === 3 ? rubber : cloth, [
        [0.578 + i * 0.016, 0.048 - i * 0.0008],
        [0.584 + i * 0.016, 0.05 - i * 0.0008],
        [0.59 + i * 0.016, 0.048 - i * 0.0008],
      ]))
    const wrist = new T.Group()
    arms.add(wrist)
    // Bare arms are their own smooth shapes, not thinned sleeves.
    const bareArm = [
      shape(upper, arm, [
        [-0.1, 0.008],
        [-0.03, 0.034],
        [0.1, 0.038],
        [0.45, 0.042],
        [0.8, 0.046],
        [1, 0.047],
        [1.1, 0.03],
      ]),
      shape(fore, arm, [
        [-0.1, 0.006],
        [-0.04, 0.033],
        [0.06, 0.04],
        [0.2, 0.042],
        [0.4, 0.036],
        [0.58, 0.03],
        [0.72, 0.027],
      ]),
    ]
    sleeves.wearers.add((bare) => {
      for (const o of covers) o.visible = !bare
      for (const o of bareSkin) o.visible = !bare
      for (const o of bareArm) o.visible = bare
    })
    if (s < 0) {
      shape(wrist, black, [
        [-0.017, 0.035],
        [-0.015, 0.036],
        [0.015, 0.036],
        [0.017, 0.034],
      ])
      const watch = new T.Group()
      wrist.add(watch)
      watch.position.set(0, 0, 0.033)
      const ring = (m, r, h, z) => {
        item(
          new T.CylinderGeometry(r, r, h, 40),
          m,
          0,
          0,
          z,
          watch,
        ).rotation.x = Math.PI / 2
      }
      ring(metal, 0.023, 0.01, 0)
      ring(black, 0.021, 0.002, 0.0055)
      ring(dial, 0.019, 0.001, 0.007)
      for (const [len, width, color] of [
        [0.009, 0.0015, 0xe8ded3],
        [0.015, 0.001, 0xfff5dc],
        [0.017, 0.00048, 0xee7032],
      ]) {
        const pivot = new T.Group()
        watch.add(pivot)
        pivot.position.z = 0.008 + 0.00033 * pointers.length
        box(
          new T.MeshBasicMaterial({ color }),
          0,
          len * 0.44,
          0,
          width,
          len,
          0.0003,
          0,
          pivot,
        )
        pointers.push(pivot)
      }
      ring(metal, 0.0012, 0.001, 0.009)
      box(metal, 0.023, 0, 0, 0.005, 0.007, 0.007, 0.002, watch)
    }
    // Seated thighs, knees, lower legs, shoes.
    const knee = [-0.394 + s * 0.148, 0.661, -0.335]
    const leg = new T.Group()
    arms.add(leg)
    const hip = vec(-0.394 + s * 0.099, 0.566, 0.247 - slide)
    const axisLeg = vec(...knee).sub(hip)
    const thighs = shape(leg, denim, [
      [-0.095, 0.091],
      [0.11, 0.106],
      [0.37, 0.102],
      [0.62, 0.091],
      [0.78, 0.088],
      [0.806, 0.092],
      [0.83, 0.088],
      [0.9, 0.084],
      [0.945, 0.086],
      [1, 0.08],
      [1.07, 0.064],
      [1.122, 0.034],
      [1.132, 0.005],
    ])
    thighs.position.copy(hip)
    thighs.scale.y = axisLeg.length()
    thighs.quaternion.setFromUnitVectors(up, axisLeg.normalize())
    const seam = new T.CatmullRomCurve3([
      vec(s * 0.096, 0.05, 0.04),
      vec(s * 0.093, 0.4, 0.034),
      vec(s * 0.08, 0.8, 0.039),
      vec(s * 0.071, 1, 0.027),
    ])
    item(new T.TubeGeometry(seam, 28, 0.0018, 6), black, 0, 0, 0, thighs)
    rod(denim, knee, [-0.395 + s * 0.144, 0.285, -0.511], 0.082, 0.05, leg)
    box(
      black,
      -0.395 + s * 0.144,
      0.271,
      -0.566,
      0.115,
      0.104,
      0.257,
      0.047,
      leg,
    ).rotation.x = 0.23
    return { s, hand, mesh, fore, upper, wrist, leg, axis, swing: 0 }
  })
  for (const wear of sleeves.wearers) wear(sleeves.bare)
  // The shoulder line follows the player's head out of the window.
  const torso = new T.Group()
  arms.add(torso)
  const jacket = item(
    sleeve([
      [0, 0.15],
      [0.12, 0.179],
      [0.3, 0.205],
      [0.43, 0.213],
      [0.512, 0.196],
      [0.55, 0.146],
      [0.57, 0.112],
      [0.591, 0.07],
    ]),
    cloth,
    0,
    0,
    0,
    torso,
  )
  jacket.scale.z = 0.654
  // Soft folds around the shoulder instead of a flat cylinder facing the eye.
  const hood = item(
    sleeve([
      [0.46, 0.114],
      [0.497, 0.155],
      [0.535, 0.171],
      [0.555, 0.162],
      [0.567, 0.164],
      [0.59, 0.136],
      [0.605, 0.122],
      [0.616, 0.102],
      [0.62, 0.097],
      [0.617, 0.086],
      [0.595, 0.068],
      [0.59, 0],
    ]),
    cloth,
    0,
    0,
    0.008,
    torso,
  )
  hood.scale.z = 0.85
  hood.rotation.y = 0.24
  const fold = hood.geometry.attributes.position
  for (let i = 0; i < fold.count; i++) {
    const x = fold.getX(i),
      y = fold.getY(i),
      z = fold.getZ(i)
    fold.setY(
      i,
      y + (y - 0.46) * (0.035 * Math.sin(110 * (x + z * 0.51)) - 0.44 * z),
    )
  }
  hood.geometry.computeVertexNormals()
  for (const i of [-1, 1])
    ball(cloth, 0.168 * i, 0.469, 0, 0.096, 0.088, 0.106, torso)
  box(black, 0, 0.298, -0.125, 0.017, 0.483, 0.008, 0.003, torso)
  for (const z of [-0.135, -0.14])
    box(black, 0.01, 0.301, z, 0.041, 0.63, 0.005, 0.002, torso).rotation.z =
      0.506
  const lean = vec(0, 0, 0)
  const drinks = snackRack(arms)
  const flint = lighter(arms)
  const cigarettePose = cigarette(pair[0].hand, item)
  let lift = 0,
    reach = 0,
    smoke = 0
  const frame = (t, inside, time, dt, look, action, exterior, detail) => {
    const worn = figure.ready && (inside || !!t.roof)
    figure.show(worn)
    torso.visible = inside && !worn
    hood.visible = exterior || !!t.lean
    lean.set(t.lean ? -0.344 : 0, t.lean ? -0.058 : 0, t.lean ? -0.1 : 0)
    lean.x += (t.sway || 0) * 0.68
    lean.z += (t.surge || 0) * 0.62
    lean.y += 0.003 * Math.sin(time * 1.73) + (t.bodyLift || 0) * 0.29
    torso.position.set(-0.394, 0.563, 0.311 - slide)
    torso.rotation.set(t.lean ? -0.177 : 0.059, 0, t.lean ? 0.674 : 0)
    torso.rotation.x += (t.surge || 0) * 1.14
    torso.rotation.z -= (t.sway || 0) * 1.18
    torso.scale.y = t.lean ? 1.232 : 1 + 0.004 * Math.sin(time * 1.73)
    const kind = action?.kind
    const prop = drinks[kind]
    const sip = taste(action)
    const progress = action?.pct ?? 0
    const hold = prop
      ? T.MathUtils.smoothstep(progress, 0, 0.14) *
        (1 - T.MathUtils.smoothstep(progress, 0.84, 1))
      : 0
    for (const o of Object.values(drinks))
      o.visible = o === prop && inside && hold > 0.025

    if (
      t.hasCup &&
      inside &&
      !exterior &&
      (kind !== 'coffee' || hold <= 0.025)
    ) {
      drinks.coffee.visible = true
      drinks.coffee.position.set(0, 0.793, -0.204)
      drinks.coffee.rotation.x = 0
    }
    const g = gesture(action)
    const cig = t.smoking && !prop ? t.cig : null
    const ignition = smokePose(cig)
    const angle =
      (kind === 'coffee' ? 0.8 : kind === 'water' ? 1.1 : 0.1) * sip +
      0.38 * g.tipped
    if (t.ml && inside && !exterior && kind !== 'water') {
      drinks.water.visible = true
      drinks.water.position.set(0, 0.803, -0.043)
      drinks.water.rotation.x = 0
    }
    let tip = null,
      strike = null
    pointers.forEach((pointer, i) => {
      pointer.rotation.z = -Math.PI * 2 * ((t.hour * [1 / 12, 1, 60][i]) % 1)
    })
    const relax = (x) => 1 - Math.exp(-x * dt)
    reach +=
      ((t.arm ? T.MathUtils.smoothstep(t.aperture, 0.3, 0.94) : 0) - reach) *
      relax(10)
    smoke += ((cig ? 1 : 0) - smoke) * relax(9)
    const facing = T.MathUtils.smoothstep(Math.cos(look), 0.65, 0.95)
    const draw = smoke * facing * ignition.lift * (1 - 0.67 * ignition.light)
    lift += ((t.lean || t.roof ? 0 : draw) - lift) * relax(14)
    if (worn) {
      // Eyes at the camera: seated, out of the window or up through the roof.
      const to = t.roof
        ? vec(-0.1, 2.126 + 0.258 * (t.hatch || 0), 0.236)
        : t.lean && !exterior
          ? vec(-1.145, 1.425, 0.132)
          : vec(
              driverSeat.eye[0] + (t.sway || 0),
              driverSeat.eye[1] + (t.eyeHeight || 0) + (t.bodyLift || 0),
              driverSeat.eye[2] + (t.surge || 0),
            )
      const ease = seatedOnce ? 1 - Math.exp(-12 * dt) : 1
      seatedOnce = true
      eye.lerp(to, ease)
      bodyRoll += ((t.lean && !t.roof ? 0.6 : 0) - bodyRoll) * ease
      const pedal = t.pedal || 0
      figure.seat(
        eye,
        bodyRoll,
        time,
        !exterior,
        t.roof
          ? [vec(-0.2, 0.62, 0.25), vec(0, 0.62, 0.25)]
          : [
              vec(-0.539, 0.32, -0.47),
              vec(
                -0.251 - 0.017 * Math.max(0, -pedal),
                0.32 - 0.009 * pedal,
                -0.47 - 0.015 * Math.abs(pedal),
              ),
            ],
        !!t.roof,
        exterior ? 0.24 * wheel.rotation.z + 0.053 * Math.sin(0.84 * time) + (t.shoulderCheck || 0) : 0,
        t.roof
          ? 0
          : 0.16 * T.MathUtils.clamp(wheel.rotation.z, -0.75, 0.75) +
              // Out of the window, the far shoulder turns in after the wheel.
              1.7 * bodyRoll,
        t.roof ? 0 : 0.75 * bodyRoll,
      )
    }
    // Seat the avatar before aiming food at this frame’s lips, including on first load.
    if (prop && inside) {
      const height = kind === 'water' ? 0.12 : kind === 'coffee' ? 0.092 : 0.015
      // A real hand turns food up toward the face, its edge to the mouth.
      const food = worn && prop.userData.hold.tilt
      if (food) prop.rotation.set(-food[0] - food[1] * sip, Math.PI, 0)
      else prop.rotation.set(angle, 0, 0)
      const mouth = food && figure.mouth(vec())
      const portion = kind === 'meal' ? 0.61 + 0.13 * (action.initial - g.progress) : 1
      const end = mouth
        ? mouth.sub(vec(0, prop.userData.hold.high ?? 0, -prop.userData.hold.bite).multiplyScalar(portion).applyQuaternion(prop.quaternion))
        : vec(-0.369, 1.24 + t.eyeHeight, 0.169 - slide).sub(
            vec(0, height, kind === 'coffee' ? 0.026 : 0.007).applyQuaternion(prop.quaternion),
          )
      prop.position
        .set(
          -0.252 * hold,
          0.798 + 0.284 * hold,
          (kind === 'water' ? -0.043 : -0.204) * (1 - hold) - (0.144 + slide) * hold,
        )
        .lerp(end, sip)
      prop.position.z -= 0.061 * Math.sin(Math.PI * sip)
      prop.scale.setScalar(
        kind === 'food'
          ? ease(sip, 0.01, 0.34) *
              (1 - ease(progress - 0.24 * g.bite, 0.314, 0.345))
          : portion,
      )
    }
    const lid = animateDrink(
      drinks,
      action,
      { ml: t.ml, sips: t.coffeeLeft },
      vec(-0.55, 1.115, -0.136 - slide),
    )
    for (const arm of pair) {
      const { s, hand, mesh, fore, upper, wrist, leg, axis } = arm
      const left = s < 0,
        out = left ? reach : 0
      const visible = inside || t.roof || (left && t.arm)
      // In chase view the front seat and door hide the fingers and
      // controls. Skip these dense parts until the camera swings around.
      leg.visible = inside && !exterior && !worn
      if (!left && leg.visible) {
        const pedal = t.pedal || 0
        leg.rotation.y = 0.082 * Math.max(0, -pedal)
        leg.position.x = -0.017 * Math.max(0, -pedal)
        leg.position.y = -0.009 * pedal
        leg.position.z = -0.015 * Math.abs(pedal) + leg.rotation.y * -0.295
      }
      const close = visible && (!exterior || detail)
      // The cigarette hangs on the left hand's frame, so that stays.
      hand.visible = close || worn
      mesh.visible = !worn
      fore.visible = wrist.visible = close && !worn
      upper.visible = close && !t.roof && !worn
      if (!close && !worn) continue
      // Slide the grip past the thumb pads at full lock instead of crossing wrists.
      const roll =
        T.MathUtils.clamp(wheel.rotation.z, -0.75, 0.75) +
        s * (0.273 + 0.021 * Math.sin(time * 0.81 + s))
      const tilt = rot(wheel.rotation.x, 0, roll)
      hand.position
        .set(s * 0.215, 0.001, 0.096)
        .applyQuaternion(tilt)
        .add(wheel.position)
      hand.quaternion.copy(tilt)
      const float = out * (1 - out)
      if (out > 0) {
        hand.position.lerp(
          worn
            ? vec(-0.905, 1.068, -0.255)
            : vec(-1.047, 1.09 + 0.009 * Math.sin(time * 3), -0.25),
          out,
        )
        hand.position.y += float * 0.61
        hand.position.z += float * 0.64
        hand.quaternion.slerp(rot(-0.44, 0.12, -1.49), out)
      }
      if (t.roof) {
        hand.position.set(-0.09 + s * 0.28, 2.052, -0.097)
        hand.quaternion.copy(rot(-0.14, 0, s * 1.51))
      }
      if (left && smoke > 0.001) {
        const high = lift + (1 - lift) * (1 - out) * smoke
        hand.position.lerp(
          vec(-0.636, 1.14 + Math.sin(time * 1.8) * 0.006, -0.116 - slide),
          high,
        )
        // Solve the end pose from the mouth end of the filter, accounting
        // for seat adjustment and the head turning away from the wheel.
        const sip = rot(0.11, -1.69, -0.17)
        const filter = vec(0.0404, 0.0074, -0.146).applyQuaternion(sip)
        const mouth = vec(-0.394, 1.245 + t.eyeHeight, 0.194 - slide)
        hand.position.lerp(mouth.sub(filter), lift)
        hand.quaternion.slerp(rot(0.31, -0.38, -0.46), high)
        hand.quaternion.slerp(sip, lift)
        if (ignition.light) {
          const lightPose = rot(-0.07, -2.415, 0.126)
          const filterEnd = vec(0.0404, 0.0074, -0.146).applyQuaternion(
            lightPose,
          )
          hand.position.lerp(
            vec(-0.422, 1.143 + t.eyeHeight, -0.034 - slide).sub(filterEnd),
            ignition.light,
          )
          hand.quaternion.slerp(lightPose, ignition.light)
        }
      }
      mesh.morphTargetInfluences[0] =
        (t.roof ? 0.67 : out) * (left ? 1 - smoke : 1)
      mesh.morphTargetInfluences[1] = left ? smoke : 0
      if (left) {
        tip = cigarettePose(cig)
          .applyQuaternion(hand.quaternion)
          .add(hand.position)
        strike = flint(cig, tip)
        if (g.left && kind !== 'food' && prop) {
          const weight = g.left
          hand.position.lerp(lid.clone().add(vec(-0.071, 0.012, 0.123)), weight)
          hand.quaternion.slerp(
            rot(0.04, -0.35, -0.34 + g.twist * 0.92),
            weight,
          )
          mesh.morphTargetInfluences[1] = weight * 0.19
        }
      } else if (strike) {
        hand.position.lerp(
          strike.clone().add(vec(0.067, -0.025, 0.079)),
          ignition.light,
        )
        hand.quaternion.slerp(rot(0.17, 0.18, 0.32), ignition.light)
      }
      if (!left && prop && inside) {
        const pinch = kind === 'food'
        hand.position.lerp(
          prop.position
            .clone()
            .add(
              vec(
                pinch ? 0.09 : 0.064,
                -0.032,
                pinch ? 0.09 : 0.083,
              ).applyQuaternion(prop.quaternion),
            ),
          hold,
        )
        hand.quaternion.slerp(rot(angle - 0.08, 0.14, -0.25), hold)
        mesh.morphTargetInfluences[1] = pinch ? hold : 0
      }
      const shoulder = vec(
        -0.394 + s * 0.181,
        1.063 + Math.sin(time * 1.6) * 0.003,
        0.269 - slide,
      ).add(lean)
      const ray = hand.position.clone().sub(shoulder)
      const d = Math.max(0.001, ray.length())
      ray.normalize()
      const pole = vec(s * 0.31, -1, 0.09)
      pole.addScaledVector(ray, -ray.dot(pole)).normalize()
      const along = (d * d + 0.348 ** 2 - 0.308 ** 2) / (2 * d)
      const spread = Math.sqrt(Math.max(0.001, 0.348 ** 2 - along * along))
      // The forearm leaves a relaxed hand along `home` (measured on the
      // wheel). Swing the elbow around the shoulder-hand line to where the
      // wrist bends least, held near its hanging position.
      const home = vec(-s * 0.1, -0.75, 0.66).normalize().applyQuaternion(hand.quaternion)
      const side = vec().crossVectors(ray, pole)
      let best = 0,
        least = Infinity
      for (let a = -1.2; a <= 1.201; a += 0.2) {
        const at = vec()
          .addScaledVector(ray, along - d)
          .addScaledVector(pole, spread * Math.cos(a))
          .addScaledVector(side, spread * Math.sin(a))
        const cost = home.angleTo(at) + 0.4 * Math.abs(a)
        if (cost < least) {
          least = cost
          best = a
        }
      }
      arm.swing += (best - arm.swing) * 0.15
      const elbow = shoulder
        .clone()
        .addScaledVector(ray, along)
        .addScaledVector(pole, spread * Math.cos(arm.swing))
        .addScaledVector(side, spread * Math.sin(arm.swing))
      if (out) {
        elbow.lerp(vec(-0.885, 1.084, 0.014), out)
        // An empty hand out of the window follows its forearm: keep the
        // wrist within 0.6 rad of straight.
        const line = elbow.clone().sub(hand.position).normalize()
        const bend = home.angleTo(line)
        if (bend > 0.6)
          hand.quaternion.premultiply(
            new T.Quaternion().slerp(
              new T.Quaternion().setFromUnitVectors(home, line),
              (out * (bend - 0.6)) / bend,
            ),
          )
      }
      if (t.roof) elbow.set(-0.09 + s * 0.24, 1.852, 0.138)
      if (worn) {
        const side = left ? 'L' : 'R',
          down = vec(0, -1, 0)
        // Leaning out of the window, the right hand lets go and takes the
        // wheel over its near side.
        const gone = t.roof ? 0 : bodyRoll / 0.6
        figure.wheel(side, left ? Math.PI + roll : roll, 1, dt)
        if (!left && gone > 0.01) figure.wheel(side, 2.8 + 0.4 * roll, gone, dt, true)
        // The forearm lies along the top of the door, the hand over its edge.
        if (out > 0)
          figure.rest(side, 'sill', hand.position, down, out, dt, vec(-0.845, 1.1, 0.055), vec(-0.3, 0, -1))
        // Leaning out, the body's weight is on a hand on the same edge.
        if (left && gone > 0.01)
          figure.rest(side, 'ledge', vec(-0.905, 1.068, -0.2), down, gone, dt, null, vec(-0.8, 0, -1))
        if (t.roof) figure.rest(side, 'roof', hand.position, down, 1, dt)
        if (left && smoke > 0.001) {
          // The cigarette passes between the first two fingers, filter on
          // the palm's side, so the palm faces along it wherever it is held.
          const at = vec(0.019, 0.0095, -0.146).applyQuaternion(hand.quaternion).add(hand.position)
          const face = vec(1, 0, 0).applyQuaternion(hand.quaternion)
          figure.take(side, 'smoke', { at, up: face, slot: true }, smoke, dt, figure.mouth(vec()))
        }
        if (left && g.left && kind !== 'food' && prop)
          // The cap turns on the bottle's neck; once off, it is just held.
          figure.take(side, 'lid', { at: lid, up: vec(0, 1, 0).applyQuaternion(prop.quaternion).lerp(vec(0, 1, 0), sip).normalize(), radius: 0.016 }, g.left, dt)
        if (!left && strike) figure.take(side, 'lighter', { at: strike, up: vec(0, 1, 0), radius: 0.011 }, ignition.light, dt)
        if (!left && prop && inside)
          figure.take(side, 'prop', holdOf(prop, kind === 'meal' ? { scale: prop.scale.x } : null), hold, dt, figure.mouth(vec()))
        continue
      }
      for (const [obj, a, b] of [
        [fore, elbow, hand.position],
        [upper, elbow, shoulder],
      ]) {
        const axis = b.clone().sub(a)
        obj.position.copy(a)
        obj.scale.y = axis.length()
        obj.quaternion.setFromUnitVectors(up, axis.normalize())
      }
      axis
        .copy(elbow)
        .sub(hand.position)
        .normalize()
        .applyQuaternion(hand.quaternion.clone().invert())
      axis.x *= -s
      wrist.position.copy(elbow).lerp(hand.position, 0.795)
      wrist.quaternion.copy(fore.quaternion)
      const normal = vec(-0.34, 0.78, 0.72).applyQuaternion(
        fore.quaternion.clone().invert(),
      )
      wrist.rotateY(Math.atan2(normal.x, normal.z))
    }
    return cig ? tip : null
  }
  frame.figure = figure
  return frame
}
