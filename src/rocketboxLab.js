// Trial of Microsoft Rocketbox avatars (MIT) beside the current figures.
// ?lab=rocketbox&clip=idle|walk&t=1.5&yaw=0&shot=full|head|torso|hand&only=1
import * as T from 'three'
import { walker } from './walker'
import { dress } from './identity'
import { wear, undress, outfits } from './garb'
import facts from './data/rocketbox.json' with { type: 'json' }
import { avatar, clip, applyClip, standIn, castKeys, presents } from './cast.js'
import { limb, reading } from './hold.js'
import { shoreGear } from './shoreGear'
import { weightShift } from './performanceClips'

export async function rocketboxLab() {
  const q = new URLSearchParams(location.search)
  const shot = q.get('shot') ?? 'full',
    motion = q.get('clip') ?? 'idle',
    time = +(q.get('t') ?? 1.5)
  document.body.innerHTML =
    '<canvas id="rocketbox" style="position:fixed;inset:0;width:100%;height:100%"></canvas>'
  const canvas = document.getElementById('rocketbox')
  const renderer = new T.WebGLRenderer({ canvas, antialias: true })
  renderer.setPixelRatio(Math.min(devicePixelRatio, 2))
  renderer.shadowMap.enabled = true
  renderer.toneMapping = T.ACESFilmicToneMapping
  const scene = new T.Scene()
  scene.background = new T.Color(0x9fb3c2)
  const camera = new T.PerspectiveCamera(24, 1, 0.05, 60)
  scene.add(new T.HemisphereLight(0xeaf4ff, 0xcbb9a4, 1.7))
  const key = new T.DirectionalLight(0xfff0dd, 2.8)
  key.position.set(-3, 5, 4)
  key.castShadow = true
  Object.assign(key.shadow.camera, {
    left: -5,
    right: 5,
    top: 3,
    bottom: -1,
    near: 0.1,
    far: 15,
  })
  key.shadow.mapSize.set(2048, 2048)
  key.shadow.normalBias = 0.005
  scene.add(key)
  const floor = new T.Mesh(
    new T.PlaneGeometry(40, 40),
    new T.MeshStandardMaterial({ color: 0x8d949a }),
  )
  floor.rotation.x = -Math.PI / 2
  floor.receiveShadow = true
  scene.add(floor)

  const yaw = (+(q.get('yaw') ?? 0) * Math.PI) / 180
  // The lab builds its own comparisons, so its figures stay generated.
  const row = []
  globalThis.plainFigures = !/street|player|staff/.test(q.get('set'))
  // &set=street: passers-by made exactly as the street makes them, three
  // standing and three walking. Add &cast=off for the generated figures.
  const street = []
  if (q.get('set') === 'street')
    for (const [i, tone] of [0x98c9c6, 0xffd4a2, 0xedb6bb, 0xafc4fa, 0xf6efce, 0xc4d488].entries()) {
      const rig = walker(tone)
      rig.walking = i > 2
      row.push(rig.root)
      street.push(rig)
    }
  // &set=staff: apron staff made as two cafes make them.
  if (q.get('set') === 'staff')
    for (const [i, [tone, color, face, name]] of [
      [0xffebdb, 0x224540, 2, 'Barista'],
      [0xffebdb, 0x20534c, 2, 'Table service'],
      [0xffeccf, 0x7a2f2a, 1, 'Counter'],
      [0xffeccf, 0x2c3f6b, 3, ''],
    ].entries()) {
      const rig = walker(tone, color, false, face, name)
      rig.walking = i > 2
      row.push(rig.root)
      street.push(rig)
    }
  // &set=player: the player's figure as the game makes it, standing and
  // walking, wearing &as=<character> (default: the data's player choice).
  // &carry=coffee|water|food|meal puts it in the hand; &act=0..1 is how far
  // through having it they are; &smoke= is a lit cigarette's age in seconds; &sit=1 seats the standing one; &one=1
  // shows only the first figure; &phase= sets the walker's stride;
  // &gear=bike|board|rod|swim is what the shore puts in its hands.
  if (q.get('set') === 'player') {
    dress({ character: q.get('as') ?? facts.player })
    for (const walking of q.has('one') ? [q.has('walk')] : [false, true]) {
      const rig = walker()
      rig.walking = walking
      row.push(rig.root)
      street.push(rig)
    }
  }
  globalThis.plainFigures = true
  const rigs = q.has('only') || street.length
    ? []
    : [0, 3].map((n, i) => {
        const rig = walker([0xe7e2d6, 0x35506b][i])
        const [top, bottom, shoes] = outfits[n]
        undress(rig.skin)
        wear(rig.skin, {
          top,
          bottom,
          shoes,
          skin: [0xe4aa8c, 0xaf7352][i],
          shirt: [0xe7e2d6, 0x35506b][i],
          dye: 0x304154,
        })
        row.push(rig.root)
        return rig
      })
  // &bridge=sit|walk|idle|cup|cupsit: current figures wearing an avatar over their own pose.
  const worn = []
  if (q.has('bridge')) {
    for (const [i, id] of castKeys.entries()) {
      const rig = walker([0xe7e2d6, 0x35506b, 0xa9483a][i])
      row.push(rig.root)
      rig.root.updateMatrixWorld(true)
      worn.push([rig, await standIn(rig, id)])
      rig.cover(true)
    }
  }
  const mixers = []
  // &ids=f05,f08 picks which avatars the clip row shows.
  const shown = q.get('ids')?.split(',') ?? Object.keys(facts.avatars).slice(0, 3)
  for (const id of street.length ? [] : shown) {
    const model = await avatar(id)
    mixers.push([model, await clip(presents(id) + '_' + motion)])
    row.push(model)
  }
  const gap = shot === 'head' ? 0.5 : 0.85
  row.forEach((o, i) => {
    o.position.x = (i - (row.length - 1) / 2) * gap
    o.rotation.y = yaw
    scene.add(o)
  })
  const frame = {
    full: [0.95, 2.25],
    head: [1.62, 0.55],
    torso: [1.2, 1.0],
    hand: [1.0, 0.75],
    arm: [1.22, 0.62],
    thumb: [1.05, 0.4],
    sip: [1.42, 0.62],
  }[shot]
  // &frame=height,span,across frames any part: centre height, metres
  // shown top to bottom, and the centre's sideways offset.
  const [aimY, span, aimX = 0] = q.get('frame')?.split(',').map(Number) ?? frame
  // What the shown hands measure, for lab/hands.test.mjs: wrist angles,
  // palm and fingertips against the drink, the rim against the mouth.
  const up = new T.Vector3()
  globalThis.handsProbe = () =>
    street.map((rig) => {
      const cast = rig.worn()
      const model = cast?.model
      if (!model) return null
      const bones = {}
      model.traverse((o) => (bones[o.name] = o))
      const at = (o) => rig.root.worldToLocal(o.getWorldPosition(new T.Vector3()))
      const [kind, thing] = Object.entries(rig.held).find(([, o]) => o.visible) ?? []
      const shape = thing?.userData.hold
      const out = { key: cast.key, kind }
      const drink = shape?.rim && !shape.pinch
      for (const side of ['L', 'R']) {
        const me = limb(rig.root, bones, side)
        let target = null
        if (!drink) target = cast.arms[side === 'L' ? 'Left' : 'Right'].held
        else if (side === 'R') {
          up.set(0, 1, 0).applyQuaternion(thing.quaternion)
          target = { at: thing.position.clone().addScaledVector(up, shape.at), up: up.clone(), radius: shape.radius }
          const mouth = at(bones.Bip01_MUpperLip).add(at(bones.Bip01_MBottomLip)).multiplyScalar(0.5)
          const rim = thing.position.clone().add(new T.Vector3(0, shape.rim, -shape.lip).applyQuaternion(thing.quaternion))
          out.rim = rim.distanceTo(mouth)
          out.tilt = Math.acos(Math.min(1, up.y))
        }
        const r = reading(me, target)
        out[side] = {
          bend: r.bend,
          flex: r.flex,
          deviation: r.deviation,
          twist: r.twist,
          elbowRise: r.elbow.y - r.shoulder.y,
          palm: r.palm,
          along: r.along,
          off: r.off,
          thumb: r.thumb,
          depth: r.depth,
          joint: r.joint,
          held: !!target,
          slot: !!target?.slot,
          tips: r.tips,
        }
      }
      return out
    })
  const width = (row.length - 1) * gap
  let frames = 0
  const clock = new T.Clock()
  renderer.setAnimationLoop(() => {
    const live = q.has('play') ? clock.getElapsedTime() : 0
    for (const [model, source] of mixers)
      applyClip(model, source, ((time + live) / source.duration) % 1)
    const drink = q.get('carry'),
      pct = q.has('act') ? +q.get('act') : null
    for (const rig of street)
      rig.pose(
        time + live,
        rig.walking ? +(q.get('phase') ?? (time + live) * 5) : 0,
        rig.walking ? 1 : 0,
        rig.walking ? +(q.get('run') ?? 0) : 0,
        drink && pct !== null
          ? { kind: drink, prop: drink, pct, first: false, initial: drink === 'water' ? 375 : drink === 'meal' ? 3 : 2, name: 'Drinking' }
          : null,
        q.has('smoke') ? null : drink,
        q.has('smoke') ? { age: +q.get('smoke'), burn: 0.2, end: 0 } : false,
        0,
        rig.walking ? 0 : +(q.get('sit') ?? 0),
        0,
        0,
        null,
        0,
        0,
        null,
        0,
        { sips: 2, ml: 375 },
        null,
        0.5,
        null,
        !rig.walking && q.get('sit') === '1' ? weightShift(1, false) : null,
      )
    const out = q.get('gear')
    for (const rig of out ? street : []) {
      rig.gear ??= shoreGear(rig)
      const at = time + live
      rig.gear(
        { ride: /bike|board/.test(out) ? out : null, cast: out === 'rod' ? { time: at - 5, delay: 100, window: 1 } : null },
        at, 1, 0, { swim: out === 'swim' }, 0,
      )
    }
    const act = q.get('bridge')
    for (const [rig, sync] of worn) {
      rig.pose(
        time + live,
        act === 'walk' ? (time + live) * 5 : 1.55,
        act === 'walk' ? 1 : 0,
        0,
        null,
        /cup/.test(act) ? 'coffee' : null,
        false,
        0,
        /sit/.test(act) ? 1 : 0,
        0,
        1 / 60,
      )
      sync()
      // &ghost=1 shows the hidden rig through the avatar.
      if (q.has('ghost')) rig.skin.material.visible = true
    }
    for (const rig of rigs)
      rig.pose(time + live, motion === 'walk' ? (time + live) * 5 : 1.55, motion === 'walk' ? 1 : 0)
    const aspect = innerWidth / innerHeight
    renderer.setSize(innerWidth, innerHeight, false)
    camera.aspect = aspect
    const k = Math.tan((camera.fov * Math.PI) / 360)
    camera.position.set(
      aimX,
      aimY,
      q.has('frame') ? span / 2 / k : Math.max(span / 2 / k, (width + 0.9) / 2 / k / aspect),
    )
    camera.lookAt(aimX, aimY, 0)
    camera.updateProjectionMatrix()
    // A close view from the thumb side, looking back along the package.
    const grip = shot === 'thumb' && street[0]?.worn()?.arms.Right.held
    if (grip?.pinch && grip.face) {
      const root = street[0].root
      const back = Math.abs(grip.up.y) > 0.5 ? -0.48 : 0.14
      const eye = grip.at.clone().addScaledVector(grip.up, 0.63).addScaledVector(grip.face, back)
      camera.position.copy(root.localToWorld(eye))
      camera.lookAt(root.localToWorld(grip.at.clone().addScaledVector(grip.face, -0.042)))
    }
    renderer.render(scene, camera)
    const dressed =
      q.get('cast') === 'off' ||
      q.get('as') === 'classic' ||
      street.every((r) => r.root.getObjectByName('Bip01'))
    // Counted from when the avatars are on: a raised cup takes a few frames
    // to find the mouth of the one that has just arrived.
    frames = dressed ? frames + 1 : 0
    if (frames > 20) document.documentElement.dataset.ready = '1'
  })
}
