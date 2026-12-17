import * as T from 'three'

// One reusable point cloud. Grains and droplets inherit momentum and
// fall back under gravity, with faster drag in the sand plume.
export function landingSpray(scene) {
  const count = 58,
    xyz = new T.Float32BufferAttribute(new Float32Array(count * 3), 3)
  const geo = new T.BufferGeometry()
  geo.setAttribute('position', xyz)
  const material = new T.PointsMaterial({
    transparent: true,
    depthWrite: false,
    size: 0.021,
  })
  const points = new T.Points(geo, material)
  points.frustumCulled = false
  points.visible = false
  scene.add(points)
  const paths = []
  let birth, water
  function scatter(time, p, y, wet, yaw, pace, impact) {
    water = wet
    birth = time
    material.color.set(wet ? 0xc6e5ed : 0xc99d67)
    material.size = wet ? 0.028 : 0.017
    points.visible = true
    paths.length = 0
    points.position.set(p.x, y + 0.02, p.z)
    for (let i = 0; i < count; i++) {
      const phi = Math.random() * Math.PI * 2
      const v = (0.35 + Math.random()) * impact
      const side = (i % 2 ? 1 : -1) * 0.104
      paths.push([
        side * Math.cos(yaw),
        -side * Math.sin(yaw),
        v * Math.cos(phi) - Math.sin(yaw) * pace * 0.23,
        v * Math.sin(phi) - Math.cos(yaw) * pace * 0.23,
        (wet ? 2.3 : 1.48) * (0.33 + 0.67 * Math.random()) * impact,
      ])
    }
  }
  function update(time) {
    if (!points.visible) return
    const t = time - birth
    if (t > 0.78) {
      points.visible = false
      return
    }
    const drag = water ? 1.6 : 3.9
    const k = (1 - Math.exp(-drag * t)) / drag
    paths.forEach(([x, z, u, v, h], i) =>
      xyz.setXYZ(i, x + u * k, h * t - 4.905 * t * t, z + v * k),
    )
    xyz.needsUpdate = true
    material.opacity = 0.78 * Math.exp(-3.2 * t)
  }
  return { scatter, update }
}
