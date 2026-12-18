// Trial of Microsoft Rocketbox avatars (MIT) beside the current figures.
// ?lab=rocketbox&clip=idle|walk&t=1.5&yaw=0&shot=full|head|torso|hand&only=1
import * as T from 'three'
import { walker } from './walker'
import { dress } from './identity'
import { wear, undress, outfits } from './garb'
import facts from './data/rocketbox.json' with { type: 'json' }
import { avatar, clip, applyClip, standIn, castKeys, presents } from './cast.js'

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
  if (q.get('set') === 'player') {
    dress({ character: q.get('as') ?? facts.player })
    for (const walking of [false, true]) {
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
  const frame = { full: [0.95, 2.25], head: [1.62, 0.55], torso: [1.2, 1.0], hand: [1.0, 0.75] }[
    shot
  ]
  const width = (row.length - 1) * gap
  let frames = 0
  const clock = new T.Clock()
  renderer.setAnimationLoop(() => {
    const live = q.has('play') ? clock.getElapsedTime() : 0
    for (const [model, source] of mixers)
      applyClip(model, source, ((time + live) / source.duration) % 1)
    for (const rig of street)
      rig.pose(
        time + live,
        rig.walking ? (time + live) * 5 : 0,
        rig.walking ? 1 : 0,
        rig.walking ? +(q.get('run') ?? 0) : 0,
        null,
        null,
        false,
        0,
        rig.walking ? 0 : +(q.get('sit') ?? 0),
      )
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
      0,
      frame[0],
      Math.max(frame[1] / 2 / k, (width + 0.9) / 2 / k / aspect),
    )
    camera.lookAt(0, frame[0], 0)
    camera.updateProjectionMatrix()
    renderer.render(scene, camera)
    const dressed =
      q.get('cast') === 'off' ||
      q.get('as') === 'classic' ||
      street.every((r) => r.root.getObjectByName('Bip01'))
    if (++frames > 20 && dressed) document.documentElement.dataset.ready = '1'
  })
}
