// Trial of Microsoft Rocketbox avatars (MIT) beside the current figures.
// ?lab=rocketbox&clip=idle|walk&t=1.5&yaw=0&shot=full|head|torso&only=1
import * as T from 'three'
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js'
import { walker } from './walker'
import { wear, undress, outfits } from './garb'
import facts from './data/rocketbox.json' with { type: 'json' }

const files = import.meta.glob('./assets/rocketbox/*', {
  query: '?url',
  import: 'default',
})
const url = (name) => files['./assets/rocketbox/' + name]()
const loader = new GLTFLoader()
const textures = new T.TextureLoader()
async function map(key, part, color) {
  const t = await textures.loadAsync(await url(`${key}_${part}.webp`))
  t.flipY = false
  t.colorSpace = color ? T.SRGBColorSpace : T.NoColorSpace
  t.anisotropy = 8
  return t
}
// One avatar: its mesh, the three source materials rebuilt for the browser.
export async function avatar(key) {
  const gltf = await loader.loadAsync(await url(key + '.glb'))
  const [body, bodyN, head, headN, cut] = await Promise.all([
    map(key, 'body_color', true),
    map(key, 'body_normal'),
    map(key, 'head_color', true),
    map(key, 'head_normal'),
    map(key, 'opacity_color', true),
  ])
  gltf.scene.traverse((o) => {
    if (!o.isMesh) return
    o.castShadow = o.receiveShadow = true
    o.frustumCulled = false
    const name = o.material.name
    o.material = name.endsWith('opacity')
      ? new T.MeshStandardMaterial({
          map: cut,
          alphaTest: 0.35,
          side: T.DoubleSide,
          roughness: 0.6,
        })
      : new T.MeshStandardMaterial({
          map: name.endsWith('head') ? head : body,
          normalMap: name.endsWith('head') ? headN : bodyN,
          roughness: 0.72,
        })
    o.material.name = name
  })
  return gltf.scene
}
// Clips drive rotations and the pelvis only, so each avatar keeps its own
// proportions and stays in place for the game to move.
export async function clip(key) {
  const gltf = await loader.loadAsync(await url('clip_' + key + '.glb'))
  const source = gltf.animations[0]
  source.tracks = source.tracks.filter(
    (t) => t.name.endsWith('.quaternion') || t.name === 'Bip01_Pelvis.position',
  )
  return source
}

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
  const row = []
  const rigs = q.has('only')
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
  // &cast=sit|walk|idle: current figures wearing an avatar over their own pose.
  const worn = []
  if (q.has('cast')) {
    const { standIn, castKeys } = await import('./cast.js')
    for (const [i, id] of castKeys.entries()) {
      const rig = walker([0xe7e2d6, 0x35506b, 0xa9483a][i])
      row.push(rig.root)
      rig.root.updateMatrixWorld(true)
      worn.push([rig, await standIn(rig, id)])
    }
  }
  const mixers = []
  for (const id of Object.keys(facts.avatars)) {
    const model = await avatar(id)
    const mixer = new T.AnimationMixer(model)
    mixer.clipAction(await clip(id[0] + '_' + motion)).play()
    mixer.setTime(time)
    mixers.push(mixer)
    row.push(model)
  }
  const gap = shot === 'head' ? 0.5 : 0.85
  row.forEach((o, i) => {
    o.position.x = (i - (row.length - 1) / 2) * gap
    o.rotation.y = yaw
    scene.add(o)
  })
  const frame = { full: [0.95, 2.25], head: [1.62, 0.55], torso: [1.2, 1.0] }[
    shot
  ]
  const width = (row.length - 1) * gap
  let frames = 0
  const clock = new T.Clock()
  renderer.setAnimationLoop(() => {
    const live = q.has('play') ? clock.getElapsedTime() : 0
    for (const m of mixers) m.setTime(time + live)
    const act = q.get('cast')
    for (const [rig, sync] of worn) {
      rig.pose(
        time + live,
        act === 'walk' ? (time + live) * 5 : 1.55,
        act === 'walk' ? 1 : 0,
        0,
        null,
        null,
        false,
        0,
        act === 'sit' ? 1 : 0,
      )
      sync()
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
    if (++frames > 20) document.documentElement.dataset.ready = '1'
  })
}
