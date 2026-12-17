import { bespokeRoom } from './roomsLocal'
import { twinBay, innEntrance } from './bayFront'
import { marquee } from './patio'
import { surfaces } from './surfaces'
import { buildings } from './environment'
import { waterfront } from './storefront'
import * as T from 'three'
import { Batch, rand } from './geometry'
import { sign } from './world'
import { panes } from './glazing'

// Render in the shared kit frame. Runtime collision receives the very
// same translations as the meshes, including non-uniform setbacks.
export function buildVenues(parent, solids, plan) {
  const oak = 0xad7148,
    dark = 0x393335,
    white = 0xfff3d9
  const interiors = []
  const facing = surfaces()
  for (const v of plan.venues) {
    if (['guest-room', 'surf-kitchen'].includes(v.architecture)) {
      interiors.push([v, bespokeRoom(parent, solids, v)])
      continue
    }
    const { z, banner, accent, paint, kind, offset, levels, room } = v
    const group = new T.Group(),
      m = new Batch(),
      glass = new Batch(),
      r = rand(v.seed)
    group.position.x = offset
    group.position.y = plan.grade?.height(v.x,v.z) ?? 0
    parent.add(group)
    for (const { x, z, w, d } of v.planters) {
      solids.push([x, z, w, d])
      if (!plan.street || v.parking) {
        facing.coral.box(x, group.position.y+0.33, z, w * 2, 0.66, d * 2)
        m.box(x - offset, 0.7, z, w * 1.8, 0.13, d * 1.8, 0x375039)
      }
    }
    interiors.push([v, waterfront(group, m, v)])
    function box(x, y, d, w, h, l, c, solid = false) {
      m.box(x, y, z + d, w, h, l, c)
      if (solid) solids.push([x + offset, z + d, w * 0.5, l * 0.5])
    }
    for (let k = 0; k < 32; k++)
      box(
        20,
        0.077,
        -7.75 + k * 0.5,
        12,
        0.08,
        0.49,
        k % 2 ? 0xd7ab80 : 0xd3a475,
      )
    box(26, 1.97, 0, 0.3, 4, 16, accent, true)
    box(20, 4, 0, 12.4, 0.25, 16, white)
    const inn=v.architecture === "twin-bay"
    if (inn) innEntrance(group,m,glass,v)
    else {
    box(14, 3.51, 0, 0.4, 1.12, 16, accent)
    box(13.3, 3.03, 0, 1.85, 0.15, 15.9, white)
    box(11.99, 3.56, 0, 0.29, 1.033, 6.88, dark)
    marquee(group, m, v)
    if (v.precinct) {
      // A timber rooftop blade, readable above the individual tenant name.
      for (const d of [-3, 3]) box(14, 4.53, d, 0.12, 0.96, 0.13, dark)
      box(13.98, 4.96, 0, 0.19, 0.96, 7.58, dark)
      sign(
        group,
        v.precinct.toUpperCase(),
        13.87,
        4.96,
        z,
        7.49,
        0.9,
        '#2e514c',
        '#f7e1ae',
      )
      for (const d of [-2.7, 0, 2.7]) {
        box(13.77, 5.51, d, 0.55, 0.038, 0.052, dark)
        box(13.54, 5.455, d, 0.15, 0.066, 0.33, oak)
        box(13.54, 5.41, d, 0.14, 0.023, 0.31, 0xffdfa3)
      }
    }
    for (const side of [-1, 1]) {
      const edge = z + side * 7.57
      facing.stone.box(v.x - 0.15, group.position.y+1.55, edge, 0.55, 3.11, 0.73)
      facing.cedar.box(v.x - 0.03, group.position.y+0.38, z + side * 4.41, 0.372, 0.76, 6.62)
      for (let j = 0; j < 4; j++)
        facing.cedar.box(
          v.x - 0.46,
          group.position.y+1.57,
          edge + 0.168 * (j - 1.5),
          0.092,
          2.87,
          0.094,
        )
    }
    }
    for (let s of [-1, 1]) {
      box(20, 2, 7.88 * s, 12, 4, 0.22, white, true)
      box(14, 0.34, 4.5 * s, 0.25, 0.7, 9 - plan.shell.opening, accent, true)
      if(!inn) for (let j = 1; j < 8; j += 2) box(14, 1.76, j * s, 0.14, 3, 0.11, dark)
      if(!inn) box(14, 2.56, s * 4.5, 0.13, 0.095, 6.9, dark)
      for (let j = 0; j < 5; j++)
        box(17 + j * 1.8, 3.86, 4 * s, 0.89, 0.12, 0.35, 0xffda93)

      // Window seats, display shelves and a bright hotel lounge.
      if (kind === 'surf') {
        box(20, 1, 7 * s, 9, 2, 0.62, oak, true)
        for (let k = 0; k < 3; k++) {
          box(20, 0.58 + k * 0.6, 6.55 * s, 9.4, 0.1, 0.69, white)
          for (let j = 0; j < 9; j++)
            box(
              16 + j,
              0.84 + k * 0.6,
              6.53 * s,
              0.57,
              0.34,
              0.24,
              [accent, dark, 0x156669, 0xffcc72][(j + k) % 4],
            )
        }
        for (let k = 0; k < 3; k++)
          solids.push([room.boards[k] + offset, z + 4.2 * s, 0.2, 0.41])
      } else if (kind === 'cafe') {
        for (let x of v.tables) {
          box(x, 0.82, 4.8 * s, 1.34, 0.11, 1.27, oak, true)
          box(x, 0.43, 4.8 * s, 0.2, 0.78, 0.2, dark)
          for (let t of [-1, 1]) {
            box(x, 0.38, 4.8 * s + t, 0.66, 0.54, 0.61, accent, true)
            box(x, 0.84, 4.8 * s + 1.28 * t, 0.66, 0.55, 0.1, accent)
          }
        }
      } else {
        box(room.sofaX, 0.325, 5 * s, 5, 0.366, 1.3, 0xb76544, true)
        box(room.sofaX, 1.02, 5.66 * s, 5, 0.8, 0.32, 0xc27957)
        box(18, 0.49, 3.19 * s, 2.5, 0.21, 1.1, oak, true)
        box(18, 0.28, 3.19 * s, 0.91, 0.42, 0.52, dark)
      }
    }
    box(22.4, 0.56, 0, 1, 1, 6, oak, true)
    box(22.4, 1.08, 0, 1.19, 0.12, 6.19, white)
    box(22.24, 1.4, 1.6, 0.19, 0.53, 0.78, dark)
    box(22.12, 1.4, 1.6, 0.02, 0.43, 0.66, 0x6a9eb7)
    sign(group, banner, 25.8, 2.72, z, 5.9, 0.93, paint)
    // Back bar, inventory and reading lights.
    for (const side of [-1, 1]) {
      for (let shelf = 0; shelf < 3; shelf++) {
        const y = 1 + shelf * 0.59
        box(25.45, y, side * 4.69, 0.71, 0.09, 3.12, oak)
        for (let k = 0; k < 9; k++) {
          const tone = [0xeae3ce, 0xe79842, 0x5f382b, 0x386c62][
            Math.floor(r() * 4)
          ]
          box(
            25.32,
            y + 0.24,
            side * (3.39 + k * 0.328),
            0.28,
            0.39,
            0.239,
            tone,
          )
          box(
            25.17,
            y + 0.27,
            side * (3.39 + k * 0.328),
            0.025,
            0.123,
            0.187,
            white,
          )
        }
      }
      for (let j = 0; j < 3; j++) {
        const d = z + side * (j * 2.1 + 1.41)
        m.pole([20.5, 4, d], [20.5, 3, d], 0.02, 0.02, dark)
        m.pole([20.5, 2.8, d], [20.5, 3, d], 0.31, 0.09, 0xd89237, 12)
        m.box(20.5, 2.78, d, 0.23, 0.086, 0.23, 0xfff2a4)
      }
    }
    box(22.107, 1.4, 1.6, 0.02, 0.32, 0.59, 0x1c3440)
    for (let j = 0; j < 3; j++)
      box(22.091, 1.49 - 0.08 * j, 1.5, 0.01, 0.019, 0.29, 0x7ce9de)

    // Shared upper-storey generator. Geometry, finish and rhythm vary
    // independently from the business occupying the ground floor.
    const bay = plan.style.facade === 'bay',
      shade = plan.style.facade === 'pergola'
    const trim = v.trim
    // Bracketed eave and shadow line below the balcony slab.
    if(!inn) for (const side of [-1, 1]) {
      for (const d of [2.91, 6.79]) {
        const u = z + d * side
        m.pole([13.76, 2.38, u], [12.21, 2.994, u], 0.027, 0.027, 0x42372f, 7)
        m.pole([13.76, 2.39, u], [13.76, 3.013, u], 0.037, 0.037, trim, 7)
        box(13.76, 2.417, d * side, 0.16, 0.121, 0.135, 0xab8254)
      }
    }
    const narrow = inn && v.terrace
    const start = [m.p.length,glass.p.length]
    for (let k = 0; k < levels; k++) {
      const y = 4.11 + k * 3.3
      box(20, y + 1.65, narrow ? 1.44 : 0, 12, 3.3, narrow ? 7.58 : 15.98, v.wall)
      if(!inn) box(14, y + 0.085, 0, 1.28, 0.17, 16, white)
      if (v.architecture === 'twin-bay') {
        twinBay(m, glass, v, y, k === levels - 1)
        continue
      }
      const count = bay ? 5 : 4
      for (let j = 0; j < count; j++) {
        const d = (j - (count - 1) / 2) * (15 / count)
        const w = bay ? 2.08 : 2.56
        const depth = bay ? 0.66 : 0.095,
          x = 14 - depth
        box(14 - depth * 0.5, y + 1.63, d, depth, 2.36, w + 0.16, trim)
        glass.box(x - 0.02, y + 1.66, z + d, 0.069, 2.04, w, white)
        for (const side of [-1, 1]) {
          box(x - 0.07, y + 1.65, d + side * w * 0.5, 0.122, 2.24, 0.098, white)
          box(
            x - 0.044,
            y + 1.65 + side * 1.078,
            d,
            0.27,
            0.116,
            w + 0.34,
            white,
          )
        }
        for (const k of [-1, 1])
          box(x - 0.061, y + 1.65, d + (k * w) / 6, 0.087, 2.18, 0.052, white)
        box(x - 0.061, y + 2.16, d, 0.087, 0.054, w, white)
        if (bay) {
          box(x - 0.1, y + 2.97, d, 0.63, 0.125, w + 0.46, trim)
          for (let k = -4; k <= 4; k++)
            box(x - 0.1, y + 0.33, d + k * 0.229, 0.23, 0.184, 0.09, trim)
        }
      }
      if (!bay) {
        box(13.14, y + 0.12, 0, 1.94, 0.22, 15.94, white)
        box(12.142, y + 0.039, 0, 0.101, 0.061, 15.953, trim)
        box(12.24, y + 0.064, 0, 0.158, 0.067, 15.947, 0x504239)
        for (const side of [-1, 1]) {
          const d = 7.711 * side
          m.pole(
            [13.87, y + 0.22, z + d],
            [13.87, y + 3.37, z + d],
            0.051,
            0.051,
            trim,
            10,
          )
          for (const h of [0.47, 2.59])
            box(13.868, y + h, d, 0.127, 0.057, 0.143, 0x774736)
        }
        for (let j = -24; j <= 24; j++)
          box(12.34, y + 0.71, j * 0.32, 0.048, 1.13, 0.046, trim)
        box(12.34, y + 1.26, 0, 0.125, 0.094, 15.7, shade ? oak : dark)
        for (let j = -2; j <= 2; j++) {
          const d = j * 3.22 + 0.31
          box(12.79, y + 0.4, d, 0.44, 0.38, 1.54, 0xac593e)
          for (let n = -5; n <= 5; n++) {
            const zz = z + d + n * 0.127
            m.pole(
              [12.79, y + 0.51, zz],
              [12.67 + r() * 0.22, y + 0.75 + r() * 0.34, zz + r() * 0.2],
              0.095,
              0.052,
              n % 3 ? 0x506632 : 0x779149,
              6,
            )
          }
        }
      }
    }
    for (const { side, covered } of v.ends) {
      const d = 8 * side
      if (!covered) {
        box(20, 1.94, d, 12, 3.91, 0.07, v.wall)
        box(20, 0.36, d + 0.05 * side, 12, 0.68, 0.13, trim)
        for (let j = 0; j < 38; j++)
          box(
            20 + j * 0.137,
            2.11,
            d + 0.082 * side,
            0.091,
            2.74,
            0.095,
            shade ? oak : trim,
          )
        for (let j = 0; j < 2; j++) {
          const x = 15.92 + j * 2.02
          box(x, 2.1, d + 0.08 * side, 1.77, 2.51, 0.14, trim)
          glass.box(x, 2.1, z + d + 0.17 * side, 1.57, 2.29, 0.06, white)
          box(x, 2.11, d + 0.21 * side, 0.065, 2.32, 0.06, white)
          box(x, 2.7, d + 0.21 * side, 1.65, 0.067, 0.06, white)
          box(x, 0.88, d + 0.17 * side, 1.84, 0.11, 0.31, white)
        }
        box(20, 2, d + 0.1 * side, 0.074, 4, 0.09, dark)
      }
      if (narrow) continue
      for (let k = Math.max(0, covered - 1); k < levels; k++) {
        const y = 4.11 + k * 3.3
        box(20, y + 0.12, d, 12, 0.22, 0.29, white)
        for (let j = 0; j < 3; j++) {
          const x = 16.29 + 3.61 * j
          box(x, y + 1.69, d, 2.39, 2.22, 0.2, trim)
          glass.box(x, y + 1.69, z + d + 0.115 * side, 2.18, 2, 0.06, white)
          for (const dx of [-0.53, 0.53])
            box(x + dx, y + 1.69, d + 0.16 * side, 0.067, 2.1, 0.064, white)
          box(x, y + 2.15, d + 0.16 * side, 2.22, 0.064, 0.06, white)
          box(x, y + 0.59, d + 0.13 * side, 2.44, 0.12, 0.33, white)
          box(
            x,
            y + 2.87,
            d + 0.15 * side,
            2.62,
            0.12,
            0.55,
            shade ? oak : trim,
          )
        }
      }
    }
    const roof = 4.14 + levels * 3.3
    box(20, roof, narrow ? 1.44 : 0, 12.6, 0.24, narrow ? 7.6 : 16, white)
    if (narrow) {
      // Tall upper floors, including aligned escape stairs and the gable.
      for (const [i,batch] of [m,glass].entries())
        for (let j = start[i]+1; j<batch.p.length; j+=3)
          if (batch.p[j]>4.11) batch.p[j]=4.11+(batch.p[j]-4.11)*1.115
    } else box(13.74, roof + 0.16, 0, 0.72, 0.18, 16, trim)
    if (shade) {
      for (let j = -19; j <= 19; j++)
        box(13.05, roof + 0.28, j * 0.401, 3.46, 0.16, 0.117, oak)
      box(11.78, roof + 0.13, 0, 0.15, 0.22, 16, oak)
    }
    if (kind === 'hotel' && !v.architecture)
      sign(group, 'HOTEL', 12.98, 7.1, z + 7.6, 1.6, 5.6, paint, '#ffe0ad', 0)
    m.mesh(group, buildings)
    glass.mesh(group, panes, false)
  }
  facing.build(parent)
  return (p, economy) => {
    for (const [venue, detail] of interiors) {
      const d = Math.hypot(venue.counter.x - p.x, venue.counter.z - p.z)
      detail.visible = d < (economy ? 20 : 34) + (detail.visible ? 3 : 0)
    }
  }
}
