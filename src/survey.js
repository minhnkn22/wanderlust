import { MathUtils } from 'three'
import { unpack } from './meshkit'
import grid from './assets/pch.bin?inline&url'
import survey from './data/pch.json'
const { lerp, smoothstep } = MathUtils
const raw = unpack(grid)
const dem = new Int16Array(raw.buffer, raw.byteOffset, raw.byteLength / 2)
export const crowns = survey.crowns
export function coverage(x, z) {
  return smoothstep(
    Math.min(x + 19000, -12520 - x, z + 3980, -2100 - z),
    0,
    135,
  )
}
// Two-metre USGS elevations relative to a smoothed longitudinal road datum.
export function absoluteRise(x, z) {
  const u = (x + 19000) * 0.5,
    v = (z + 3980) * 0.5
  const i = Math.floor(u) + 3241 * Math.floor(v)
  const row = (k) => lerp(dem[k], dem[k + 1], u % 1)
  return 0.1 * lerp(row(i), row(i + 3241), v % 1)
}
export function rise(x, z, s) {
  const j = MathUtils.clamp((s - 13500) * 0.25, 0, survey.base.length - 2)
  return (
    absoluteRise(x, z) -
    lerp(survey.base[j | 0], survey.base[(j | 0) + 1], j % 1)
  )
}
