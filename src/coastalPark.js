import * as T from 'three'
import { Batch } from './geometry.js'

// Draw the survey mask once in metre space. All markings inherit the
// tessellated coastal ground, including its irregular gradients at the lip.
export function parkSurface(material, site) {
  const park = site.park
  const xs = park.outline.map((p) => p[0]),
    zs = park.outline.map((p) => p[1])
  const x = Math.min(...xs) - 8,
    z = Math.min(...zs) - 8
  const scale = Math.max(Math.max(...xs) - x, Math.max(...zs) - z) + 8
  const canvas = document.createElement('canvas')
  canvas.width = canvas.height = 1024
  const ctx = canvas.getContext('2d')
  ctx.fillStyle = 'black'
  ctx.fillRect(0, 0, 1024, 1024)
  ctx.scale(1024 / scale, 1024 / scale)
  ctx.translate(-x, -z)
  const trace = (line) => {
    ctx.beginPath()
    for (const [a, b] of line) ctx.lineTo(a, b)
  }
  ctx.lineJoin = ctx.lineCap = 'round'
  trace(park.outline)
  ctx.closePath()
  ctx.fillStyle = '#ef0000'
  ctx.fill()
  ctx.clip()
  for (let i = 22; i >= 1; i--) {
    ctx.strokeStyle = 'rgb(' + Math.round(234 * (i / 22) ** 1.32) + ',0,0)'
    ctx.lineWidth = i * 1.18
    ctx.stroke()
  }
  for (const [a, b] of park.picnics) {
    ctx.fillStyle = '#480f00'
    ctx.fillRect(a - 1.72, b - 1.55, 3.44, 3.1)
  }
  const path = (line, w, c) => {
    trace(line)
    ctx.strokeStyle = c
    ctx.lineWidth = w
    ctx.stroke()
  }
  for (const line of [...park.paths, ...park.steps]) path(line, 2.6, '#713400')
  for (const line of park.paths) path(line, 2.27, '#00f600')
  for (const line of park.steps) path(line, 1.6, '#00af00')
  for (const stop of site.stops)
    if (stop.parkPath != null) {
      const q = site.at(stop.d, site.seaSide * 7)
      path([[q.x, q.z], stop.via[0]], 2.3, '#00f600')
    }
  ctx.strokeStyle = '#000'
  ctx.lineWidth = 2.8
  trace(park.outline)
  ctx.closePath()
  ctx.stroke()
  const map = new T.CanvasTexture(canvas)
  map.flipY = false
  map.anisotropy = 4
  const prepare = material.onBeforeCompile
  material.customProgramCacheKey = () => 'coastalParkV1'
  material.onBeforeCompile = (shader) => {
    prepare(shader)
    shader.uniforms.lawn = { value: map }
    shader.uniforms.parkFrame = { value: new T.Vector3(x, z, scale) }
    shader.fragmentShader =
      'uniform sampler2D lawn; uniform vec3 parkFrame;\n' +
      shader.fragmentShader.replace(
        '#include <color_fragment>',
        `
    vec2 gardenUV=(vMapUv/.133-parkFrame.xy)/parkFrame.z;
    vec2 garden=texture2D(lawn,gardenUV).rg;
    float pattern=.97+.03*sin(vMapUv.x*9.+vMapUv.y*4.);
    vec3 grassColor=(straw.g+.06)*vec3(.49,.90,.235)*(.92+.6*broad.g)*pattern;
    diffuseColor.rgb=mix(diffuseColor.rgb,grassColor,clamp(garden.r*(.92+broad.g),0.,1.));
    diffuseColor.rgb=mix(diffuseColor.rgb,vec3(.44,.387,.302)*(.56+1.7*loam.r),garden.g);
    #include <color_fragment>
    `,
      )
  }
}

export function parkFurniture(root, site) {
  const mesh = new Batch()
  for (const [x, z] of site.park.picnics) {
    const y = site.terrainHeight(x, z)
    for (const s of [-1, 1]) {
      for (const ix of [-0.74, 0.74]) {
        mesh.pole(
          [x + ix, y - 0.31, z + 0.82 * s],
          [x + ix, y + 0.71, z + 0.24 * s],
          0.062,
          0.062,
          0x495650,
          6,
        )
        mesh.box(x + ix, y + 0.384, z, 0.087, 0.102, 1.85, 0x344445)
      }
      for (const u of [0.725, 0.898])
        mesh.box(x, y + 0.462, z + s * u, 2.15, 0.075, 0.156, 0x93512e)
    }
    for (let j = -2; j <= 2; j++)
      mesh.box(
        x,
        y + 0.767,
        z + j * 0.163,
        2.14,
        0.078,
        0.151,
        j % 2 ? 0xb66f41 : 0x9e5732,
      )
    for (const dx of [-0.74, 0.74])
      for (const dz of [-0.313, 0, 0.313])
        mesh.box(x + dx, y + 0.809, z + dz, 0.028, 0.011, 0.028, 0x404039)
  }
  mesh.mesh(root)
}
