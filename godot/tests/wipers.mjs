// Derive timing and posed cylinder centres/axes from the browser without WebGL.
import { writeFileSync } from 'node:fs'
import * as T from 'three'
import { advanceBlades, wiperModes } from '../../src/cabinSystems.js'
import { washers, wiperPivots } from '../../src/rain.js'

const scene = new T.Scene()
const shell = new T.Group()
const draw = washers(scene, shell, shell, new T.MeshBasicMaterial())
const state = scene.userData.windshield
const frames = []
const poses = {}
let parked
for (const [count, mode, rain, speed] of [
  [30, 0, 0, 0],
  [30, 0, 0.07, 44],
  [90, 0, 0.071, 0],
  [110, 0, 1, -13],
  [90, 0, 1, 45],
  [90, 0, 0, 0],
  [40, 1, 1, 10],
  [330, 2, 1, 0],
  [210, 3, 0.8, 9],
  [150, 4, 0, 0],
  [130, 5, 1, 6],
  [90, 1, 1, 6],
]) {
  for (let i = 0; i < count; ++i) {
    const angle = advanceBlades(state, 1 / 60, mode, rain, speed)
    const { phase, hz, wait, parkAge, lastRate = 1 } = state
    if (mode === 2 && [0, 22, 45, 66, 91].includes(i)) {
      draw()
      const batch = shell.children[0]
      poses[frames.length] = Array.from({ length: batch.count }, (_, j) => {
        const matrix = new T.Matrix4()
        batch.getMatrixAt(j, matrix)
        return [0, 0.5].map((y) =>
          new T.Vector3(0, y, 0).applyMatrix4(matrix).toArray(),
        )
      })
      if (phase === 0) parked = poses[frames.length]
    }
    frames.push([mode, rain, speed, angle, phase, hz, wait, parkAge, lastRate])
  }
}
writeFileSync(
  process.argv[2],
  JSON.stringify({ frames, poses, parked, wiperModes, wiperPivots }),
)
