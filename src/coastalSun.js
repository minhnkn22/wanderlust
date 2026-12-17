import { SunLight } from 'three/addons/lights/SunLight.js'

// The two sun cascades fit the actual view rather than a square offset from
// the player. A lookout on foot and a driver in a hairpin need the same rule.
// 2 * 1792² < 2560² (single-map texel budget). More casters are drawn, so
// retain the original light for economy mode and small texture limits.
export function coastalSun(scene, single, maxTextureSize) {
  const cascade = maxTextureSize >= 3584 ? new SunLight() : null
  if (cascade) {
    cascade.castShadow = true
    cascade.visible = false
    cascade.shadow.mapSize.set(1792, 1792)
    cascade.shadow.camera.far = 166
    cascade.shadow.camera.updateProjectionMatrix()
    scene.add(cascade)
  }
  return (mode) => {
    const wide = !!cascade && mode !== 2
    single.visible = !wide
    if (cascade) cascade.visible = wide
    const active = wide ? cascade : single
    if (wide) {
      // SunLight stores direction from the origin, not a translated target.
      cascade.position
        .subVectors(single.position, single.target.position)
        .normalize()
      cascade.intensity = single.intensity
      cascade.color.copy(single.color)
      const shadow = cascade.shadow
      shadow.radius = single.shadow.radius * 0.84
      shadow.bias = -0.000065
      shadow.normalBias = single.shadow.normalBias * 1.12
    }
    // With no direct irradiance an existing depth atlas can stay dormant.
    // Allocate once even at night so mirror and reflection samplers stay valid.
    const shadow = active.shadow
    shadow.autoUpdate = !shadow.map || active.intensity > 0
    scene.userData.sunShadow = shadow
  }
}
