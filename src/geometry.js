import * as T from 'three'
export const tau = 2 * Math.PI
export const bend = (z) => 13 * (Math.cos(z / 83) - 1) + 6 * Math.sin(z / 149)
export const rand = (seed) => () => {
  seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0
  return seed / 4294967296
}
const color = new T.Color()
const lambert = new T.MeshLambertMaterial({
  vertexColors: true,
  side: T.DoubleSide,
})
export class Batch {
  p = []
  c = []
  tri(a, b, c, col) {
    this.p.push(...a, ...b, ...c)
    color.set(col)
    for (let i = 0; i < 3; i++) this.c.push(color.r, color.g, color.b)
  }
  quad(a, b, c, d, col) {
    this.tri(a, b, c, col)
    this.tri(a, c, d, col)
  }
  box(x, y, z, w, h, d, col, angle = 0) {
    const cs = Math.cos(angle),
      sn = Math.sin(angle)
    const pt = (a, b, c) => [
      x + (a * w * cs + c * d * sn) / 2,
      y + (b * h) / 2,
      z + (c * d * cs - a * w * sn) / 2,
    ]
    let a = pt(-1, -1, -1),
      b = pt(1, -1, -1),
      c = pt(1, -1, 1),
      d0 = pt(-1, -1, 1)
    let e = pt(-1, 1, -1),
      f = pt(1, 1, -1),
      g = pt(1, 1, 1),
      k = pt(-1, 1, 1)
    this.quad(d0, c, g, k, col)
    this.quad(b, a, e, f, col)
    this.quad(a, d0, k, e, col)
    this.quad(c, b, f, g, col)
    this.quad(k, g, f, e, col)
    this.quad(a, b, c, d0, col)
  }
  pole(a, b, r, s, col, n = 7) {
    let u = new T.Vector3(...b).sub(new T.Vector3(...a)).normalize()
    let v = new T.Vector3(
      Math.abs(u.x) < 0.8 ? 1 : 0,
      0,
      Math.abs(u.x) < 0.8 ? 0 : 1,
    )
      .cross(u)
      .normalize()
    let w = u.clone().cross(v)
    const pt = (p, r, i) => {
      const f = v
        .clone()
        .multiplyScalar(r * Math.cos((i * tau) / n))
        .addScaledVector(w, r * Math.sin((i * tau) / n))
      return [p[0] + f.x, p[1] + f.y, p[2] + f.z]
    }
    for (let i = 0; i < n; i++)
      this.quad(pt(a, r, i), pt(a, r, i + 1), pt(b, s, i + 1), pt(b, s, i), col)
  }
  mesh(group, mat = lambert, cast = true) {
    if (!this.p.length) return
    const geo = new T.BufferGeometry()
    geo.setAttribute('position', new T.Float32BufferAttribute(this.p, 3))
    geo.setAttribute('color', new T.Float32BufferAttribute(this.c, 3))
    geo.computeVertexNormals()
    const mesh = new T.Mesh(geo, mat)
    mesh.castShadow = cast
    mesh.receiveShadow = true
    group.add(mesh)
    this.p = []
    this.c = []
    return mesh
  }
}
export function paint(w, h, draw) {
  const canvas = document.createElement('canvas')
  canvas.width = w
  canvas.height = h
  draw(canvas.getContext('2d'), w, h)
  const tex = new T.CanvasTexture(canvas)
  tex.colorSpace = T.SRGBColorSpace
  tex.anisotropy = 8
  return tex
}
export function plane(parent, material, x, y, z, w, h, rotation = 0) {
  const mesh = new T.Mesh(new T.PlaneGeometry(w, h), material)
  mesh.position.set(x, y, z)
  mesh.rotation.y = rotation
  parent.add(mesh)
  return mesh
}
