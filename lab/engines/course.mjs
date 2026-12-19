// Single authoritative replay. The renderer consumes absolute, time-indexed
// samples, so missed callbacks never alter a car path or the number of actors.
import { createMotion } from './web/motion.js'
export const hz = 60,
  seconds = 12,
  warmup = 2
export function course(layout, lights) {
  const m = createMotion(layout)
  const { grade, axis, curb, extent } = layout
  if (
    !layout.id ||
    ![
      axis,
      curb,
      grade,
      extent,
      ...layout.parking,
      ...layout.trees,
      ...layout.bays,
    ].every(Number.isFinite) ||
    curb < 2.6 ||
    axis - curb < 3 ||
    lights.length !== 3
  )
    throw Error('Unsuitable test street')
  const lane = -axis + 1.72
  const frame = (view, light, change) => {
    m.start(view)
    const frames = []
    for (let i = 0; i < hz * seconds; i++) {
      const p = m.frame(light)
      change(p, i / hz)
      if (p.length !== 20 || !p.every(Number.isFinite))
        throw Error('Invalid pose')
      frames.push(p.map((v) => Math.round(v * 100000) / 100000))
    }
    return frames
  }
  const stages = [
    {
      id: 'hotel',
      label: 'Golden hour',
      frames: frame(0, 0, (p, t) => {
        const z = 14 - t * 2.4
        p.splice(0, 7, -axis - 6, 3.9 + z * grade, z, 0, 4.1, z * 0.36, 59)
        p.splice(7, 3, lane, (24 - 4 * t) * grade - 0.018, 24 - 4 * t)
      }),
    },
    {
      id: 'lobby',
      label: 'Walk to reception',
      frames: frame(1, 1, (p, t) => {
        m.tick(1 / hz, t < 7 ? new Set(['KeyW']) : new Set())
        if (t >= 7) m.look((0.19 * Math.cos((t - 7) * 1.1)) / hz, 0)
      }),
    },
    {
      id: 'drive',
      label: 'Downhill drive',
      frames: frame(2, 1, (p, t) => {
        const z = extent * 0.7 * (1 - (2 * t) / seconds)
        const y = z * grade
        p.splice(
          0,
          7,
          lane + 1.5 * Math.sin(t * 0.5),
          y + 3.4,
          z + 7.3,
          lane,
          y + 1,
          z - 2,
          59,
        )
        p.splice(7, 3, lane, y - 0.018, z)
      }),
    },
    {
      id: 'crowd',
      label: 'Blue hour crowd',
      frames: frame(4, 2, (p, t) => {
        const z = -13 + t * 1.7
        p.splice(
          0,
          7,
          -axis - 1.9,
          2.74 + z * grade,
          z,
          -1.5,
          1.66 + z * grade,
          z + 5.3,
          64,
        )
        p.splice(7, 3, lane, (29 - t * 4.5) * grade - 0.018, 29 - t * 4.5)
      }),
    },
  ]
  if (stages[1].frames.at(-1)[14] < 1) throw Error('Replay cannot reach lobby')
  // Extras are a skinning load, not street AI. Keep them on the sidewalk,
  // in separate lanes clear of the trees. Alternate facing and phase.
  const extras = Array.from({ length: 48 }, (_, i) => {
    const lane = i % 2,
      sign = lane ? -1 : 1
    const x = lane ? -1.24 : -curb + 1.34
    // Populate the centre first so even eight actors pass the camera.
    const pair = Math.floor(i / 2)
    const row = (Math.floor(pair / 2) + 0.5) * (pair % 2 ? 1 : -1)
    return [
      x,
      row * 1.83 + lane * 0.52 + Math.sin(7 * i) * 0.29,
      sign * 1.15,
      (i * 0.37) % 1,
    ]
  })
  return {
    version: 2,
    site: layout.id,
    hz,
    seconds,
    warmup,
    lights,
    stages,
    extras,
    grade,
    layout,
  }
}
