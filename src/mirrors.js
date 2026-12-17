import * as T from 'three'
import { plane } from './geometry.js'
import { driverOptics, mirrorLook } from './cabinSystems.js'

// Each glass has its own camera at its physical mount. A flipped rear lens
// approximates reflection. We hide the player shell during this pass so that
// the low-detail body cannot clip the lens. Render only on-screen lenses.
export function rearViews(scene, shell, bind, optics = driverOptics) {
  const frustum = new T.Frustum(),
    clip = new T.Matrix4(),
    rotation = new T.Euler()
  let dip = 0
  const views = Object.entries(optics.mirrors).map(([id, lens]) => {
    const [width, height] = lens.span
    const side = id !== 'center'
    const view = new T.PerspectiveCamera(lens.fov, width / height, 0.08, 1150)
    const resolution = side ? 256 : 384
    const target = new T.WebGLRenderTarget(
      resolution,
      Math.round((resolution * height) / width),
    )
    const material = new T.MeshBasicMaterial({
      map: target.texture,
      side: T.DoubleSide,
    })
    const mesh = plane(shell, material, ...lens.center, width, height, lens.toe)
    mesh.scale.x = -1
    bind(mesh, 'mirror:' + id, 'Adjust ' + id + ' mirror')
    material.customProgramCacheKey = () =>
      side ? 'door-glass-v2' : 'rear-glass-v2'
    material.onBeforeCompile = (shader) => {
      shader.fragmentShader = shader.fragmentShader.replace(
        '#include <map_fragment>',
        `
        vec2 axis = vMapUv - .5;
        float curve = dot(axis,axis);
        vec2 glassUV = vMapUv-axis*${side ? '.175' : '.025'}*curve;
        diffuseColor *= texture2D(map,glassUV);
        float bright = dot(diffuseColor.rgb,vec3(.2126,.7152,.0722));
        diffuseColor.rgb *= (1.-.24*curve)/(1.+.07*bright);
        vec2 edge=abs(axis)*vec2(1.68,1.)-vec2(.731,.391);
        float radius=length(max(edge,vec2(0.)));
        if(radius>.11) discard;
        float border=smoothstep(.06,.088,radius);
        diffuseColor.rgb=mix(diffuseColor.rgb*vec3(.93,.98,1.),vec3(.014,.019,.024),border);
        `,
      )
    }
    return { id, lens, view, target, mesh, side, last: -Infinity, dirty: true }
  })
  return {
    aim(settings, eyeHeight, dipping, dt) {
      dip = T.MathUtils.damp(dip, dipping ? 1 : 0, 8, dt)
      for (const v of views) {
        const { yaw, pitch } = mirrorLook(v.lens, settings?.[v.id], eyeHeight)
        v.dirty ||= yaw !== v.yaw || pitch !== v.pitch
        v.yaw = yaw
        v.pitch = pitch
      }
    },
    render(renderer, root, time, eye, low) {
      eye.updateMatrixWorld()
      root.updateMatrixWorld(true)
      frustum.setFromProjectionMatrix(
        clip.multiplyMatrices(eye.projectionMatrix, eye.matrixWorldInverse),
      )
      // Stagger refreshes. Newly visible or adjusted lenses render immediately.
      let oldest = null
      for (const v of views) {
        if (!frustum.intersectsObject(v.mesh)) {
          v.dirty = true
          continue
        }
        if (v.dirty || time < v.last || time - v.last > 0.5) draw(v)
        else if (
          time - v.last >= (low ? 0.19 : 0.083) &&
          (!oldest || oldest.last > v.last)
        )
          oldest = v
      }
      if (oldest) draw(oldest)
      function draw(v) {
        const { view, lens, target } = v
        view.position
          .fromArray(lens.center)
          .applyQuaternion(root.quaternion)
          .add(root.position)
        rotation.set(
          v.pitch - (v.side ? 0.215 * dip : 0),
          Math.PI + v.yaw,
          0,
          'YXZ',
        )
        view.quaternion.setFromEuler(rotation).premultiply(root.quaternion)
        renderer.setRenderTarget(target)
        renderer.render(scene, view)
        if (scene.userData.sunShadow?.map) renderer.shadowMap.autoUpdate = false
        v.last = time
        v.dirty = false
      }
    },
  }
}
