import * as T from 'three'
import { rand, Batch } from './geometry'
import { grove } from './chaparral'
import { sign } from './world'
import { streets, gardenSpine, frontage } from './builder/golden'

const warm = new T.MeshBasicMaterial({ vertexColors: true, side: T.DoubleSide })
const brass = 0xdba54b,
  jade = 0x1e704e,
  wood = 0x85271c
export function goldenStreets(group, plan, data, solids) {
  for (const site of streets.filter((q) => q.id === plan.id)) {
    const block = new T.Group(),
      [X, Z] = frontage(site, plan.venues)
    const height = plan.grade?.height
    const ground = height?.(X,Z) ?? 0
    block.position.set(X, ground, Z)
    block.rotation.y = site.angle || 0
    group.add(block)
    const random = rand(site.key.charCodeAt(0) * 137),
      m = new Batch(),
      light = new Batch(),
      plants = grove(block, random)
    function bloom(x, z, h, rad) {
      const lift=(height?.(X+x,Z+z) ?? 0)-ground
      plants.at(x, lift+0.06, z, h, 0.82, 4)
      for (let i = 0; i < 10; i++) {
        const a = random() * 6.283,
          r = rad * Math.sqrt(random()),
          y = lift+h * (0.98 - (0.38 * r) / rad) + random() * 0.16
        const center = [x + Math.cos(a) * r, y, z + Math.sin(a) * r],
          c = site.blooms[Math.floor(random() * site.blooms.length)]
        for (let k = 0; k < 5; k++) {
          const f = a + k * 1.257,
            b = f + 1.6
          m.tri(
            center,
            [
              center[0] + Math.cos(f) * 0.11,
              y + 0.09,
              center[2] + Math.sin(f) * 0.11,
            ],
            [
              center[0] + Math.cos(b) * 0.095,
              y + 0.036,
              center[2] + Math.sin(b) * 0.095,
            ],
            c,
          )
        }
      }
    }
    function swag(x, z, width, height, sag, n, kind) {
      const p = (t) => [
        x,
        height - 4 * sag * t * (1 - t),
        z + (t - 0.5) * width,
      ]
      for (let i = 1; i <= n; i++) {
        const [a, b, c] = p(i / n)
        m.pole(p((i - 1) / n), [a, b, c], 0.018, 0.018, 0x272329, 4)
        if (i === n) continue
        const col = site.colors[(i - 1) % site.colors.length]
        if (kind === 'flag') {
          m.quad(
            [a, b, c - 0.35],
            [a, b, c + 0.35],
            [a + 0.07, b - 1.06, c + 0.29],
            [a + 0.07, b - 1.06, c - 0.34],
            col,
          )
        } else if (kind === 'lamp') {
          m.pole([a, b, c], [a, b - 0.22, c], 0.025, 0.025, brass)
          for (let j = 0; j < 6; j++) {
            const rad = (k) => 0.15 + 0.195 * Math.sin((k * Math.PI) / 6)
            m.pole(
              [a, b - 0.22 - j * 0.123, c],
              [a, b - 0.22 - (j + 1) * 0.123, c],
              rad(j),
              rad(j + 1),
              j === 0 || j === 5 ? brass : col,
              7,
            )
          }
          light.box(a, b - 1.07, c, 0.063, 0.29, 0.063, 0xffb342)
        } else {
          m.box(a, b - 0.05, c, 0.043, 0.105, 0.043, 0x352f29)
          light.pole([a, b - 0.1, c], [a, b - 0.185, c], 0.045, 0.022, col, 6)
        }
      }
    }
    if (site.kind === 'garden') {
      for (const [x, z] of site.beds) {
        for (let i = 0; i < 6; i++)
          bloom(
            x + Math.sign(x) * i * 0.71,
            z + Math.sin(i) * 0.21,
            0.85 + random() * 0.32,
            0.48,
          )
      }
    } else if (site.kind === 'terrace') {
      for (let i = 0; i < 3; i++) swag(1.1 + i * 1.46, 0, 13, 3.56, 0.41, 19)
    } else if (site.kind === 'inn') {
      // The entrance canopy and its lettering belong to the building.
      if (!plan.venues.some(v=>v.uid===site.venue && v.architecture==='twin-bay'))
        sign(block,site.letter,-1.38,6.55,-5.4,.93,4.18,'#67251e','#ffdfa0')
    } else if (site.kind === 'bends') {
      const spine = gardenSpine(site, data.labels)
      for (let j = 1; j < spine.length; j++) {
        const [x, z] = spine[j],
          [a, b] = spine[j - 1]
        if (Math.abs(x) < 4 || z < 12 || z > 136) continue
        const s = -Math.sign(x)
        for (let k = 0; k < 5; k++) {
          const u = a + ((x - a) * k) / 5 + s * 7.6,
            v = b + ((z - b) * k) / 5
          if (
            Math.abs(u) > 4.3 ||
            spine.some(([l, r]) => Math.hypot(l - u, r - v) < 5.6)
          )
            continue
          bloom(u, v, 1.11 + random() * 0.48, 0.73)
          bloom(u + s * 1.2, v, 0.75 + random() * 0.35, 0.54)
        }
      }
    } else if (site.kind === 'flags') {
      for (let i = 0; i < 5; i++) {
        const x = -i * 17
        for (const z of [-13, 13]) {
          m.pole([x, 0, z], [x, 9.7, z], 0.135, 0.088, 0x373331)
          m.pole([x, 9.66, z], [x, 9.94, z], 0.179, 0.04, brass)
          const a = block.rotation.y
          solids.push([
            X + x * Math.cos(a) + z * Math.sin(a),
            Z + z * Math.cos(a) - x * Math.sin(a),
            0.13,
            0.13,
          ])
        }
        swag(x, 0, 26, 9.4, 1.34, 25, 'flag')
      }
    } else if (site.kind === 'gate') {
      for (const z of [-8.7, -5.36, 5.36, 8.7]) {
        const h = Math.abs(z) > 7 ? 4.65 : 6.58
        solids.push([X, Z + z, 0.41, 0.41])
        m.box(0, 0.54, z, 1, 1.08, 1, 0x918981)
        m.pole([0, 1, z], [0, h, z], 0.4, 0.32, 0xaaa49a, 12)
        for (const side of [-1, 1]) {
          for (let j = 0; j < 4; j++) {
            const x = side * (0.36 + 0.15 * j)
            m.box(
              x,
              h - 0.65 + 0.18 * j,
              z,
              0.45,
              0.16,
              1 + 0.24 * j,
              j % 2 === 0 ? wood : jade,
            )
            m.box(x, h - 0.72 + 0.18 * j, z, 0.47, 0.044, 1 + 0.24 * j, brass)
          }
          m.box(
            side * 0.41,
            (h + 0.69) * 0.5,
            z,
            0.036,
            h - 2.14,
            0.33,
            0x176053,
          )
          for (let j = 0; j < 8; j++)
            m.box(
              side * 0.44,
              1.65 + (j * (h - 2.6)) / 8,
              z,
              0.03,
              0.118,
              0.16,
              brass,
            )
        }
        for (const y of [1, 1.24, h - 0.51, h - 0.23])
          m.box(0, y, z, 0.92, 0.16, 0.92, 0x6e746e)
      }
      for (const z of [-7.05, 0, 7.05]) {
        const h = z ? 4.73 : 6.77,
          w = z ? 2.43 : 6.7
        m.box(0, h, z, 1.17, 0.95, 2 * w - 0.65, wood)
        for (const y of [-0.42, 0.39])
          m.box(0, h + y, z, 1.37, 0.103, 2 * w, brass)
        for (let j = -6; j <= 6; j++)
          m.box(
            0,
            h + 0.52,
            z + (j * w) / 7,
            1.85,
            0.21,
            0.154,
            j % 2 === 0 ? jade : brass,
          )
        for (const s of [-1, 1]) {
          const pt = (u, v) => [
            s * v * 1.82,
            h + 0.67 + (1 - v) * 1.18 + 0.76 * u ** 6 * v,
            z + u * (w - 0.84 * (1 - v)),
          ]
          for (let j = -24; j < 24; j++) {
            const a = j / 24,
              b = (j + 1) / 24
            m.quad(pt(a, 0), pt(a, 1), pt(b, 1), pt(b, 0), jade)
            m.pole(pt(a, 0), pt(a, 1), 0.06, 0.078, 0x418e6b)
            m.pole(pt(a, 1), pt(b, 1), 0.07, 0.074, 0x489474)
          }
          if (s > 0) m.pole(pt(-1, 0), pt(1, 0), 0.11, 0.11, brass)
          const tip = pt(s, 0)
          m.pole(tip, [0, tip[1] + 0.48, tip[2] + 0.22 * s], 0.2, 0.03, brass)
          if (!z) {
            const curl = (t) => [
              0,
              h + 2.02 + 0.38 * Math.sin(3.142 * t) + 0.13 * Math.sin(11 * t),
              s * (0.16 + 2.46 * t),
            ]
            for (let l = 0; l < 12; l++)
              m.pole(
                curl(l / 12),
                curl((l + 1) / 12),
                0.107,
                0.091,
                l % 3 ? brass : wood,
                5,
              )
          }
        }
      }
      sign(
        block,
        site.letter,
        0.721,
        6.77,
        0,
        3,
        0.87,
        '#133f39',
        '#ffce65',
        Math.PI / 2,
      )
      for (let i = 0; i < 8; i++)
        swag(-14 - i * 22, -2.7 + 0.05 * i, 21, 8.1, 1.22, 10, 'lamp')
    }
    m.mesh(block)
    light.mesh(block, warm, false)
    plants.build()
  }
}
