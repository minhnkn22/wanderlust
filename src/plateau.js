import * as T from 'three'
import { OrbitControls } from 'three/addons/controls/OrbitControls.js'
import { addBuilding } from './district'
import { Batch, rand } from './geometry'
import tile from './builder/chuo.json'

// Separate free-camera importer check. This intentionally has no road layer.
export function surveyLab() {
  document.body.innerHTML = `<div id="plateau" style="position:fixed;z-index:1;left:20px;bottom:20px;color:#fff;background:#15232bea;padding:18px 22px;border-radius:14px;font:14px/1.55 Inter,sans-serif;max-width:88vw">
 <small style="letter-spacing:.14em;color:#ffcc82">WANDERLUST　 /　 REALISM LAB</small>
 <h1 style="font:italic 32px Georgia;margin:8px 0">Chūō, Tokyo</h1>
 ${tile.blocks.length} roof outlines · Drag to orbit · Scroll to zoom<br>
 <a href="https://www.mlit.go.jp/plateau/" style="color:#91deff">MLIT Project PLATEAU 2025</a> · Converted LOD1 · Inferred façades<br>
 <a href="?hotel" style="color:#fff">Return to Santa Monica</a></div>`
  const scene = new T.Scene(),
    camera = new T.PerspectiveCamera(46, 1, 0.8, 2100)
  const renderer = new T.WebGLRenderer({ antialias: true })
  document.body.append(renderer.domElement)
  const controls = new OrbitControls(camera, renderer.domElement)
  camera.position.set(-141, 168, 182)
  controls.maxPolarAngle = 1.51
  controls.minDistance = 12
  controls.maxDistance = 780
  controls.target.set(0, 9, 0)
  controls.update()
  scene.background = new T.Color(0xc4d7da)
  scene.fog = new T.Fog(0xc4d7da, 242, 705)
  const sun = new T.DirectionalLight(0xffe0ae, 2.4)
  sun.position.set(175, 230, 65)
  sun.castShadow = true
  Object.assign(sun.shadow.camera, {
    left: -264,
    right: 264,
    top: 264,
    bottom: -264,
    far: 750,
  })
  sun.shadow.camera.updateProjectionMatrix()
  sun.shadow.mapSize.set(2048, 2048)
  sun.shadow.normalBias = 0.09
  renderer.shadowMap.enabled = true
  renderer.shadowMap.type = T.PCFShadowMap
  scene.add(sun, new T.HemisphereLight(0xe3f0ff, 0xbbadb2, 1.75))
  const shell = new Batch(),
    glass = new Batch(),
    r = rand(13102)
  shell.box(0, -0.15, 0, 2000, 0.3, 2000, 0x7a8086)
  for (const [h, poly] of tile.blocks) addBuilding(shell, poly, h, r, 1, glass)
  shell.mesh(scene)
  if (glass.p.length) glass.mesh(scene)
  const draw = () => renderer.render(scene, camera)
  function size() {
    camera.aspect = innerWidth / innerHeight
    camera.updateProjectionMatrix()
    renderer.setSize(innerWidth, innerHeight)
    draw()
  }
  controls.addEventListener('change', draw)
  addEventListener('resize', size)
  size()
}
