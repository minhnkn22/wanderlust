// Angles are measured from local -Z. Positive heading means left.
const diff = (a) => Math.atan2(Math.sin(a), Math.cos(a))
const bearing = (a, b) => Math.atan2(a.x - b.x, a.z - b.z)
export function maneuvers(line, heading) {
  const points = []
  let d = 0
  for (let i = 0; i < line.length - 1; i += 2) {
    const x = line[i],
      z = line[i + 1],
      last = points.at(-1)
    if (last) {
      const l = Math.hypot(x - last.x, z - last.z)
      if (l < 0.1) continue
      d += l
    }
    points.push({ x, z, d })
  }
  if (d < 5) return []
  let cursor = 1
  const at = (s) => {
    while (cursor < points.length - 1 && points[cursor].d < s) cursor++
    const a = points[cursor - 1],
      b = points[cursor],
      t = Math.min(1, (s - a.d) / (b.d - a.d))
    return { x: a.x + (b.x - a.x) * t, z: a.z + (b.z - a.z) * t }
  }
  // Resample at fixed intervals so sparse map nodes and dense rounded
  // steering paths produce the same cue. Group the peaks of each bend.
  const samples = []
  for (let s = 0; s < Math.min(d, 2500); s += 3) samples.push(at(s))
  const turns = []
  const initial = diff(
    bearing(points[0], samples[Math.min(4, samples.length - 1)]) - heading,
  )
  if (Math.abs(initial) > 2.46) return [{ kind: 'uturn', d: 0 }]
  let last = -12
  for (let i = 1; i < samples.length - 2; i++) {
    const p = samples[i],
      a = samples[Math.max(0, i - 4)],
      b = samples[Math.min(samples.length - 1, i + 4)]
    const theta = diff(bearing(p, b) - bearing(a, p)),
      amount = Math.abs(theta)
    if (amount < 0.61) continue
    const cue = {
      kind: amount > 2.5 ? 'uturn' : theta > 0 ? 'left' : 'right',
      d: i * 3,
      amount,
      after: samples[Math.min(i + 7, samples.length - 1)],
    }
    if (i - last > 5) {
      if (turns.length === 2) break
      turns.push(cue)
    } else if (amount > turns.at(-1).amount) turns[turns.length - 1] = cue
    last = i
  }
  return turns
}
export function movingScale(road, walking, speed) {
  const v = Math.abs(speed)
  return walking ? 3.4 : road ? 1.18 / (1 + v / 19) : 1.75 / (1 + v / 13)
}
export function fitView(line, w, h, margin) {
  let l = Infinity,
    r = -Infinity,
    t = Infinity,
    b = -Infinity
  for (let i = 0; i < line.length; i += 2) {
    l = Math.min(l, line[i])
    r = Math.max(r, line[i])
    t = Math.min(t, line[i + 1])
    b = Math.max(b, line[i + 1])
  }
  return {
    x: (l + r) / 2,
    z: (t + b) / 2,
    k: Math.min(
      (w - 2 * margin) / Math.max(r - l, 65),
      (h - 2 * margin) / Math.max(b - t, 65),
    ),
  }
}
