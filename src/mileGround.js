import { roadDistricts } from './builder/roadFronts.js'
import highland from './data/highland.json'
import { routeContext } from './roadContext'
import book from './data/roadbook.json'
import stream from './assets/coastal.bin?inline&url'
import classes from './assets/cover.bin?inline&url'
import data from './data/coastal.json'
import { unpack } from './meshkit'
import { roadGrid, districts } from './roadSurvey'
import region from './builder/passage.json'
export const surveyGrid = roadGrid(
  data,
  new Int16Array(unpack(stream).buffer),
  unpack(classes),
)
export const localEnd = region.localEnd
export const districtAt = roadDistricts(book.markers)
export const routeSurvey = routeContext(book, data.length, highland.bridges)
export const sectionAt = districts(region.chapters, data.length)

// A coarse outer apron closes gaps between the detailed 160 m cells and
// the horizon. One ring per player cell, one draw. Never used for contact.
import * as T from 'three'
const haze = new T.MeshLambertMaterial({
  vertexColors: true,
  side: T.DoubleSide,
})
export function farCoast(i, j) {
  const g = new T.BufferGeometry(),
    xyz = [],
    col = [],
    index = []
  const tint = new T.Color()
  const n = 80,
    step = 32
  for (let v = 0; v <= n; v++)
    for (let u = 0; u <= n; u++) {
      const x = (i - 7) * 160 + u * step,
        z = (j - 7) * 160 + v * step
      const cover = surveyGrid.cover(x, z),
        h = surveyGrid.ground(x, z)
      const edge = Math.max(
        Math.abs(x - i * 160 - 80),
        Math.abs(z - j * 160 - 80),
      )
      const y = cover === 8 || h == null || h < 4 ? -10 : h
      xyz.push(x, y - (edge < 560 ? 25 : 2), z)
      tint.set(cover === 1 ? 0x475c4d : cover === 4 ? 0x838047 : 0x8e8464)
      col.push(tint.r, tint.g, tint.b)
      if (u && v && edge >= 480) {
        const a = v * (n + 1) + u
        // Past the finite ocean the sky shader supplies the sea. Submerged
        // triangles must not obscure that ray with a distant strip of fog.
        const b = a - n - 1,
          c = a - 1,
          d = b - 1
        if (
          Math.max(
            xyz[a * 3 + 1],
            xyz[b * 3 + 1],
            xyz[c * 3 + 1],
            xyz[d * 3 + 1],
          ) > 0
        )
          index.push(a, b, c, c, b, d)
      }
    }
  g.setAttribute('position', new T.Float32BufferAttribute(xyz, 3))
  g.setAttribute('color', new T.Float32BufferAttribute(col, 3))
  g.setIndex(index)
  g.computeVertexNormals()
  return new T.Mesh(g, haze)
}
