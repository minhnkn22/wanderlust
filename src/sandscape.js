import * as T from 'three'
import { Batch, rand } from './geometry'
import { seconds, seaWind } from './weather'

// Dune grass grows in loose colonies. Roots use the local collision surface.
// Keep the crest and the main crossing open, with grass along the flanks.
const grass = new T.MeshLambertMaterial({
  side: T.DoubleSide,
  vertexColors: true,
})
grass.onBeforeCompile = (s) => {
  s.uniforms.clockTime = seconds
  s.uniforms.windAmount = seaWind
  s.vertexShader =
    'uniform float clockTime,windAmount;attribute float blade;\n' +
    s.vertexShader.replace(
      '#include <begin_vertex>',
      `
 #include <begin_vertex>
 float gust=sin(clockTime*2.4+position.z*.49+position.x*.33)+.36*sin(5.5*clockTime+position.x*2.14);
 transformed.x+=blade*(.021+.064*windAmount)*gust;
 transformed.z+=blade*.024*gust;`,
    )
}
export function beachPlants(group, x0, z0, tile, banks) {
  const b = new Batch(),
    wind = []
  for (const bank of banks) {
    if (
      Math.abs(bank.x - x0 - 80) > bank.length + 90 ||
      Math.abs(bank.z - z0 - 80) > bank.length + 90
    )
      continue
    const r = rand(Math.abs(Math.floor(bank.x * 328 + bank.z)))
    for (let g = 0; g < 38; g++) {
      const angle = 6.283 * r(),
        span = 0.46 + 0.54 * r()
      const u = bank.length * Math.sin(angle) * span,
        v = bank.width * Math.cos(angle) * span
      if (v < -2.3 && r() < 0.72) continue
      const x = bank.x + bank.s * u + bank.c * v,
        z = bank.z + bank.c * u - bank.s * v
      if (x < x0 || x >= x0 + 160 || z < z0 || z >= z0 + 160) continue
      const size = 0.12 + 0.32 * r()
      for (let j = 0; j < 52; j++) {
        const a = r() * Math.PI * 2,
          reach = 0.54 * r(),
          sn = Math.sin(a),
          cs = Math.cos(a)
        const xx = x + reach * cs,
          zz = z + reach * sn
        const y = tile.height(xx, zz) - 0.024
        const h = size * (0.5 + 0.68 * r()) * (1 - reach * 0.86)
        const w = 0.006 + 0.009 * r(),
          curl = r() * 0.15
        const color = [0xb6a15b, 0x928847, 0xc3b474, 0x666332, 0x888e50][
          Math.floor(5 * r())
        ]
        const point = (f, d) => [
          xx + sn * d + cs * curl * f * f + 0.052 * f,
          y + h * f,
          zz - cs * d + sn * curl * f * f,
        ]
        b.quad(
          point(0, -w),
          point(0, w),
          point(0.58, w * 0.55),
          point(0.58, -w * 0.55),
          color,
        )
        b.tri(
          point(0.58, -w * 0.55),
          point(0.58, w * 0.55),
          point(1, 0),
          j % 3 ? color : 0xcbb978,
        )
        wind.push(0, 0, 0.36, 0, 0.36, 0.36, 0.36, 0.36, 1)
      }
    }
  }
  const obj = b.mesh(group, grass, false)
  if (obj)
    obj.geometry.setAttribute('blade', new T.Float32BufferAttribute(wind, 1))
}
