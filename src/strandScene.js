// Connect the terrain material's existing shell, grain and thin-film
// layers to the same local waterline that drives the swimmers and foam.
import * as T from 'three'
import { Batch, rand, tau } from './geometry.js'
import { beaches } from './strandWalk.js'
import { furnishStand } from './strand.js'
import { grove } from './chaparral.js'
import { sign } from './world.js'
import { localAt } from './boarding.js'

export function wetShore(landscape) {
  const material = landscape.clone()
  material.customProgramCacheKey = () =>
    landscape.customProgramCacheKey() + '-strand'
  material.onBeforeCompile = (s, r) => {
    landscape.onBeforeCompile(s, r)
    s.fragmentShader = s.fragmentShader.replace(
      '#include <normal_fragment_maps>',
      `
    if(coastal.y>49. && coastal.z>0.) {
      float q=-coastal.x;
      float runup=waveHeight(terrainP.xz,q,shoreClock-.83,shoreWind);
      wetShore=coastal.z*smoothstep(-8.,-.25,q+variation.r*1.4);
      waterFilm=wetShore*smoothstep(-3.5,.55,q+runup*3.7+ridges*.45);
      vec3 grains=mix(strand,dry,.1)*mix(vec3(1.025,.98,.96),vec3(.47,.478,.505),wetShore);
      diffuseColor.rgb=mix(diffuseColor.rgb,grains,coastal.z);
    }
    #include <normal_fragment_maps>`,
    )
  }
  return material
}

function frame(parent, { x, z, angle }) {
  const group = new T.Group()
  group.position.set(x, 0, z)
  group.rotation.y = angle
  parent.add(group)
  return group
}
const timber = [0xc3a582, 0xaa8c72, 0xc7ab8b, 0xb69c81, 0xcaad87, 0xb99e82]
const pick = (array, r) => array[Math.floor(r() * array.length)]
function promenade(group, g) {
  const { x, z, width, depth, rise } = g
  const r = rand(136789 + x),
    m = new Batch()
  const rail = width / 2 - 0.09
  const point = (u, d, lift = 0) => [x + u, rise(d) + lift, z + d]
  const count = Math.round(depth / 0.197)
  const half = width / 2
  // Open slats above a recessed shadow deck. Half the timber boards
  // terminate in a lap joint so the spans read at walking distance.
  m.quad(
    point(-half, 0, -0.028),
    point(-half, depth, -0.028),
    point(half, depth, -0.028),
    point(half, 0, -0.028),
    0x5d4937,
  )
  for (let j = 0; j < count; j++) {
    const a = (j * depth) / count,
      c = ((j + 1) * depth) / count - 0.008
    const split = 0.72 * (Math.floor(r() * 3) - 1)
    for (const [l, h] of [
      [-half, split],
      [split + 0.008, half],
    ]) {
      m.quad(
        point(l, a),
        point(l, c),
        point(h, c),
        point(h, a),
        pick(timber, r),
      )
    }
  }
  const spans = Math.ceil(depth / 2.64)
  for (const s of [-1, 1]) {
    const u = rail * s
    m.quad(
      point(u, 0),
      point(u, depth),
      point(u, depth, -0.37),
      point(u, 0, -0.37),
      0x85694e,
    )
    for (const h of [0.17, 0.46, 0.75, 1.055]) {
      const radius = h > 1 ? 0.059 : 0.025
      m.pole(
        point(u, 0, h),
        point(u, depth, h),
        radius,
        radius,
        h > 1 ? 0xe0d0b5 : 0x697377,
        6,
      )
    }
    for (let j = 0; j <= spans; j++) {
      const d = (depth * j) / spans
      const top = rise(d) + 1.14
      const bottom = Math.min(-0.45, rise(d) - 1)
      m.box(
        x + u,
        (top + bottom) / 2,
        z + d,
        0.158,
        top - bottom,
        0.158,
        0x8d755c,
      )
      m.box(x + u, top, z + d, 0.176, 0.045, 0.176, 0x697377)
      m.box(x + u, top - 0.31, z + d, 0.165, 0.118, 0.165, 0xf8eacd)
      if (j < spans && d < depth - 12)
        m.pole(
          point(u, d, -0.28),
          point(u, d + depth / spans, -Math.min(2.1, rise(d) * 0.58)),
          0.068,
          0.068,
          0x77614e,
          5,
        )
    }
  }
  for (const [d, angle, title] of [
    [0, Math.PI, 'BEACH ACCESS'],
    [depth, 0, 'TO PLAZA'],
  ]) {
    const side = d === 0 ? 1 : -1
    const a = x + rail * side
    const h = rise(d) + 1.57
    m.box(a, h - 0.23, z + d, 0.069, 0.77, 0.069, 0x55616b)
    m.box(a, h, z + d, 1.27, 0.377, 0.085, 0xf1eada)
    sign(
      group,
      title,
      a,
      h,
      z + d - 0.047 * side,
      1.234,
      0.34,
      '#136376',
      '#fcf9eb',
      angle,
    )
  }
  m.mesh(group)
}

const canopies = [0xef622b, 0x27acb0, 0xffbf32, 0xe54834, 0x2190a6, 0x3f6994]
const chalk = 0xf5ead2
function parasol(m, b, p) {
  const r = rand(p.seed),
    col = pick(canopies, r)
  const { x, z } = p
  const y = b.base(x, z)
  const angle = r() * tau
  const c = Math.cos(angle),
    s = Math.sin(angle)
  const at = (a, h, v) => [x + a * c - v * s, y + h, z + a * s + v * c]
  m.pole(at(0, -0.22, 0), at(0, 2.53, 0), 0.031, 0.021, 0xb69872)
  const pt = (j, t, h = 0) => {
    const edge = (j % 2) * 0.024
    const a = (tau * j) / 24
    return at(
      1.39 * t * Math.cos(a),
      2.51 - t * t * 0.5 + h - edge * t,
      1.39 * t * Math.sin(a),
    )
  }
  for (let j = 0; j < 24; j++) {
    const paint = j % 4 < 2 ? col : chalk
    m.tri(pt(j, 0), pt(j + 1, 0.53), pt(j, 0.53), paint)
    m.quad(pt(j, 0.53), pt(j + 1, 0.53), pt(j + 1, 1), pt(j, 1), paint)
    m.quad(
      pt(j, 1),
      pt(j + 1, 1),
      pt(j + 1, 1, -0.098),
      pt(j, 1, -0.098),
      paint,
    )
    if (j % 2 === 0)
      m.pole(at(0, 1.78, 0), pt(j, 0.64, -0.024), 0.011, 0.009, 0x8e8572, 4)
  }
  for (const side of [-1, 1]) {
    const towel = (u, v) => {
      const pt = at(u + 0.68 * side, 0, v)
      pt[1] = b.base(pt[0], pt[2]) + 0.042
      return pt
    }
    const stripes = [-1, -0.93, -0.89, -0.82, -0.8, 0.8, 0.82, 0.89, 0.93, 1]
    for (let i = 1; i < stripes.length; i++) {
      const a = stripes[i - 1],
        c = stripes[i]
      m.quad(
        towel(-0.42, a),
        towel(-0.42, c),
        towel(0.42, c),
        towel(0.42, a),
        (i % 2 === 0) === side > 0 ? chalk : col,
      )
    }
  }
  // Small enamel cooler with its handle folded flat.
  const [a, h, v] = at(-1.27, 0.15, -0.64)
  m.box(a, h, v, 0.42, 0.306, 0.34, col, -angle)
  m.box(a, h + 0.167, v, 0.432, 0.052, 0.344, chalk, -angle)
  m.box(a, h + 0.204, v, 0.21, 0.029, 0.052, 0x434958, -angle)
}

function build(parent, b) {
  const group = new T.Group(),
    winds = []
  group.name = b.site.name + ' · foreshore'
  parent.add(group)
  const access = frame(group, b.site.street)
  for (const g of b.gates) promenade(access, g)
  const beach = frame(group, b.frame),
    r = rand(Math.floor(b.site.s))
  const clusters = new Map()
  for (const p of b.props) {
    const key = Math.floor(p.x / 120)
    if (!clusters.has(key)) clusters.set(key, new Batch())
    if (p.tower) {
      const stand = new T.Group()
      beach.add(stand)
      stand.position.set(p.x - 1.36, b.base(p.x - 1.36, p.z), p.z)
      furnishStand(stand, new Batch(), rand(p.seed))
      winds.push(stand)
    } else parasol(clusters.get(key), b, p)
  }
  for (const m of clusters.values()) m.mesh(beach)
  const foliage = grove(beach, r, true)
  for (let x = b.left + 8; x < b.right - 6; x += 3 + r() * 9) {
    const z = b.shore(x) - 56 - r() * 21
    if (
      !b.free(x, z, 2) ||
      Math.abs(localAt(b.site.deck, b.point(x, z))[0]) < 29
    )
      continue
    for (let j = 0; j < 12; j++) {
      const a = x + r() * 4 - 2,
        v = z + r() * 3 - 1.5
      foliage.at(
        a,
        b.base(a, v) - 0.091,
        v,
        0.29 + r() * 0.41,
        0.76 + r() * 0.23,
        j === 3 ? 4 : 5,
      )
    }
  }
  foliage.build()
  return { group, winds }
}

export function strandScene(group) {
  const cache = new Map()
  return (p, time) => {
    for (const b of beaches) {
      const near =
        Math.hypot(p.x - b.center.x, p.z - b.center.z) < b.bounds + 445
      if (near && !cache.has(b)) cache.set(b, build(group, b))
      const scene = cache.get(b)
      if (!scene) continue
      scene.group.visible = near
      if (near) for (const stand of scene.winds) stand.userData.breeze(time)
    }
  }
}
