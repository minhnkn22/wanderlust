import * as T from 'three'

// Relative linear intensities. Attenuate the three visible bands according to
// solar elevation rather than tinting the whole picture near sunset.
export function solarLight(elevation, cloud) {
  const altitude =
    (Math.asin(T.MathUtils.clamp(elevation, 0, 1)) * 180) / Math.PI
  const path =
    1 / (Math.max(elevation, 0) + 0.50572 * (altitude + 6.07995) ** -1.6364)
  const optical = Math.min(19, path - 1)
  const direct =
    T.MathUtils.smoothstep(elevation, -0.019, 0.055) * (1 - cloud) ** 2
  return {
    direct,
    intensity: direct * 5.24 * Math.exp(-0.046 * optical),
    green: 0.965 * Math.exp(-0.067 * optical),
    blue: 0.928 * Math.exp(-0.174 * optical),
  }
}

// Move in integer shadow texels in the plane orthogonal to the light.
// Snapping XYZ independently leaves shadows swimming as the car moves.
export function followSun(light) {
  const axis = new T.Vector3(),
    right = new T.Vector3(),
    up = new T.Vector3()
  const shadow = light.shadow
  const target = light.target.position
  const pitch = (shadow.camera.right - shadow.camera.left) / shadow.mapSize.x
  const rise = (shadow.camera.top - shadow.camera.bottom) / shadow.mapSize.y
  return (sun, camera, cloud, forward) => {
    axis.set(sun.x, Math.max(0.105, sun.y), sun.z).normalize()
    right.set(axis.z, 0, -axis.x).normalize()
    up.crossVectors(axis, right)
    target.set(
      camera.x + 32 * (forward?.x || 0),
      0,
      camera.z + 32 * (forward?.z || 0),
    )
    const x = target.dot(right),
      y = target.dot(up)
    target.addScaledVector(right, Math.round(x / pitch) * pitch - x)
    target.addScaledVector(up, Math.round(y / rise) * rise - y)
    light.position.copy(target).addScaledVector(axis, 175)
    shadow.radius = 1.16 + 0.76 * (1 - axis.y) + cloud * 1.3
    shadow.normalBias = 0.017 + 0.013 * (1 - axis.y)
    shadow.bias = -0.000078
  }
}

// One stable PCF pass. The full map is 128 m wide at the old near-field
// density (5 cm/texel). Ease only the outer 20 m of directional shadows.
// Three r187 shares this chunk across Lambert, Standard and physical materials.
export function configureDaylight(shadow, maxTextureSize) {
  const resolution = Math.min(2560, maxTextureSize)
  shadow.mapSize.set(resolution, resolution)
  Object.assign(shadow.camera, {
    left: -64,
    right: 64,
    top: 64,
    bottom: -64,
    near: 1,
    far: 360,
  })
  shadow.camera.updateProjectionMatrix()
  const chunk = T.ShaderChunk.shadowmap_pars_fragment
  if (chunk.includes('coastShadowEdge')) return
  const expression = 'return mix( 1.0, shadow, shadowIntensity );'
  const start = chunk.indexOf('float getShadow( sampler2DShadow')
  const i = chunk.indexOf(expression, start)
  if (start < 0 || i < 0) return
  T.ShaderChunk.shadowmap_pars_fragment =
    chunk.slice(0, i) +
    `
   #if NUM_SUN_LIGHT_SHADOWS > 0
   // Cascaded maps share an atlas. Three blends by view depth at the
   // cascade boundaries. The single-map XY fade would erase half of it.
   return mix(1.0, shadow, shadowIntensity);
   #else
   vec2 coastShadowEdge = abs(shadowCoord.xy - 0.5);
   float coastWeight = 1.0 - smoothstep(0.34375, 0.5, max(coastShadowEdge.x,coastShadowEdge.y));
   return mix(1.0, shadow, shadowIntensity * coastWeight);
   #endif
 ` +
    chunk.slice(i + expression.length)
}
