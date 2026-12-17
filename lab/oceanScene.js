import coastalFrame from '../src/builder/bigSur.json'
// Isolate the shipped ocean material and the sky it reflects. No extra lights,
// post effects or simulated terrain to hide a broken shader.
import * as T from 'three'
import { sky } from '../src/sky'
import { along } from '../src/coast'
import { surf } from '../src/tide'
import { trailAt } from '../src/reserves'
const renderer = new T.WebGLRenderer({ preserveDrawingBuffer: true })
renderer.setSize(620, 310)
document.body.append(renderer.domElement)
const scene = new T.Scene()
const cam = new T.PerspectiveCamera(60, 2, 0.06, 1200)
const cycle = sky(scene, renderer, true)
const water = scene.userData.water
const images = ['skyDay', 'skyMoon', 'skyGold', 'skyDusk', 'ripples', 'bottom']
window.previewReady = () =>
  images.every((key) => water.uniforms[key].value.image)
window.frameOcean = (s, hour, t, quality, wet) => {
  const coast = along(s)
  const r = trailAt(s)
  const a = coast.angle
  const u = Math.cos(a),
    v = -Math.sin(a)
  let dist = 0
  if (s === 15502)
    while (dist < 160 && surf(coast.x - u * dist, coast.z - v * dist) < -1.1)
      dist += 0.25
  if (r) cam.position.set(r.points.at(-1).x, 1.9, r.points.at(-1).z)
  else
    cam.position.set(
      coast.x - u * dist,
      s === 15502 ? -0.74 : 4.1,
      coast.z - v * dist,
    )
  const view = r ? r.sea : [-u, -v]
  cam.lookAt(
    cam.position.x + view[0],
    cam.position.y - (s === 15502 ? 0.21 : 0.31),
    cam.position.z + view[1],
  )
  const vehicle = {
    ...coast,
    coastline: coast,
    forward: cam.getWorldDirection(new T.Vector3()),
    latitude: coastalFrame.tie[1] - coast.z / 110980,
    walking: true,
    trip: { graphics: quality, weather: wet },
    time: t,
  }
  cycle(cam.position, t, hour, vehicle)
  renderer.render(scene, cam)
  const uni = water.uniforms
  // Sample only the lower half of the frame. Cloud movement must not be
  // mistaken for a working surf shader. Check the night chroma separately.
  const gl = renderer.getContext()
  const samples = new Uint8Array(620 * 150 * 4)
  gl.readPixels(0, 0, 620, 150, gl.RGBA, gl.UNSIGNED_BYTE, samples)
  const rgb = [0, 0, 0]
  for (let i = 0; i < samples.length; i += 4) {
    for (let k = 0; k < 3; k++) rgb[k] += samples[i + k]
  }
  return {
    cam: cam.position.toArray(),
    view,
    rgb: rgb.map((v) => v / (620 * 150)),
    gl: gl.getError(),
    target: !!renderer.getRenderTarget(),
    image: renderer.domElement.toDataURL(),
    climate: Array.from(uni.seaState.value),
    detail: uni.coveFrame.value.w,
    fine: uni.fineWater.value,
    calls: renderer.info.render.calls,
    triangles: renderer.info.render.triangles,
  }
}
