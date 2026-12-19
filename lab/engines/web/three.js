import { clone } from 'three/addons/utils/SkeletonUtils.js'
import * as T from 'three'
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js'
export async function mount(canvas) {
  const renderer = new T.WebGLRenderer({
    canvas,
    antialias: true,
    powerPreference: 'high-performance',
  })
  renderer.shadowMap.enabled = true
  renderer.shadowMap.type = T.PCFShadowMap
  const scene = new T.Scene(),
    camera = new T.PerspectiveCamera(60, 1, 0.05, 400)
  const sun = new T.DirectionalLight(),
    fill = new T.AmbientLight()
  sun.castShadow = true
  sun.shadow.mapSize.set(2048, 2048)
  Object.assign(sun.shadow.camera, {
    left: -25,
    right: 25,
    top: 25,
    bottom: -25,
    near: 0.1,
    far: 140,
  })
  sun.shadow.normalBias = 0.021
  sun.shadow.bias = -0.00013
  const sky = new T.Mesh(
    new T.SphereGeometry(280, 32, 16),
    new T.ShaderMaterial({
      side: T.BackSide,
      depthWrite: false,
      uniforms: {
        topColor: { value: new T.Color() },
        horizon: { value: new T.Color() },
      },
      vertexShader:
        'varying vec3 dir; void main(){dir=position;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
      fragmentShader: `varying vec3 dir;uniform vec3 topColor,horizon;
 void main(){gl_FragColor=vec4(mix(horizon,topColor,pow(max(0.,normalize(dir).y),.51)),1.);
 #include <colorspace_fragment>
 }`,
    }),
  )
  const lamp = new T.PointLight(0xffdaaa, 15.08, 6.5)
  lamp.position.set(6, 3.2, 0)
  scene.add(sun, sun.target, fill, sky, lamp)
  const loader = new GLTFLoader()
  const [street, vehicle, actor, guest, local] = await Promise.all(
    [
      window.streetBytes,
      window.vehicleBytes,
      window.walkerBytes,
      window.guestBytes,
      window.localBytes,
    ].map((data) => loader.parseAsync(data.buffer, '')),
  )
  const car = vehicle.scene,
    walker = actor.scene
  const templates = [actor, guest, local, guest, actor, local, guest, local]
  guest.scene.visible = local.scene.visible = false
  scene.add(street.scene, car, walker, guest.scene, local.scene)
  scene.traverse((c) => {
    if (c.isMesh && c !== sky) {
      c.castShadow = !c.material.transparent
      c.receiveShadow = true
    }
  })
  const mixer = new T.AnimationMixer(walker),
    walk = mixer.clipAction(actor.animations[0])
  const crowd = []
  function extras(p) {
    const count = (p.length - 20) / 5
    while (crowd.length < count) {
      const template = templates[crowd.length % templates.length]
      const root = clone(template.scene)
      const mixer = new T.AnimationMixer(root)
      mixer.clipAction(template.animations[0]).play()
      scene.add(root)
      crowd.push({ root, mixer })
    }
    for (const [i, { root, mixer }] of crowd.entries()) {
      root.visible = i < count
      if (!root.visible) continue
      const k = 20 + i * 5
      root.position.fromArray(p, k)
      root.rotation.y = p[k + 3]
      mixer.setTime(p[k + 4])
    }
  }
  return {
    render(p) {
      const w = canvas.clientWidth,
        h = canvas.clientHeight
      if (w !== canvas.width || h !== canvas.height)
        renderer.setSize(w, h, false)
      camera.aspect = w / h
      camera.fov = p[6]
      camera.updateProjectionMatrix()
      camera.position.fromArray(p)
      camera.lookAt(p[3], p[4], p[5])
      car.position.fromArray(p, 7)
      car.rotation.set(p[10], p[11], p[12], 'YXZ')
      walker.position.fromArray(p, 14)
      walker.rotation.y = p[17]
      walker.visible = !!p[18]
      if (p[19] >= 0) {
        walk.play()
        mixer.setTime(p[19])
      } else walk.stop()
      const l = window.lights[p[13]]
      sun.color.set(l.sun)
      sun.intensity = l.intensity * Math.PI
      fill.color.set(l.ambient)
      fill.intensity = l.fill * Math.PI
      sun.target.position.set(-7, 1, p[9] * 0.7 + p[16] * 0.3)
      sun.position
        .set(l.x, l.y, l.z)
        .normalize()
        .multiplyScalar(69)
        .add(sun.target.position)
      sky.position.copy(camera.position)
      sky.material.uniforms.topColor.value.set(l.top)
      sky.material.uniforms.horizon.value.set(l.horizon)
      extras(p)
      renderer.render(scene, camera)
      window.tick('three', canvas.width, canvas.height)
    },
    dispose() {
      renderer.dispose()
      renderer.forceContextLoss()
    },
  }
}
