// Reductions only change the index buffer. Preserve bind-space seams, UVs,
// normals and joint weights, including through a mid-stride detail change.
import * as T from 'three'
import { MeshoptSimplifier as reducer } from 'three/addons/libs/meshopt_simplifier.module.js'
const levels = new WeakMap()
let ready = false
export const initialized = reducer.supported
  ? reducer.ready.then(
      () => (ready = true),
      () => false,
    )
  : Promise.resolve(false)

export function reduced(g, level) {
  if (!ready || !level || !g.index || g.index.count < 1500) return g
  if (!levels.has(g)) levels.set(g, [g])
  const cache = levels.get(g)
  if (cache[level]) return cache[level]
  const result = new T.BufferGeometry()
  for (const [name, attr] of Object.entries(g.attributes))
    result.setAttribute(name, attr)
  const far = level === 2
  const [ids] = reducer.simplify(
    g.index.array,
    g.attributes.position.array,
    3,
    Math.floor((g.index.count * (far ? 0.074 : 0.254)) / 3) * 3,
    far ? 0.017 : 0.004,
  )
  if (!ids.length) return g
  result.setIndex(new T.BufferAttribute(ids, 1))
  result.userData.shared = true
  return (cache[level] = result)
}

export function crowdDetail(actor) {
  const parts = []
  actor.skin.traverse((o) => {
    if (o.isSkinnedMesh) {
      // Animated bounds in mesh space cover a full walking cycle.
      o.boundingSphere = new T.Sphere(new T.Vector3(0, 0.88, 0), 1.23)
      o.frustumCulled = true
    }
    if (o.isSkinnedMesh || o.name === 'Portrait') parts.push([o, o.geometry])
  })
  const face = actor.bones.Head.getObjectByName('Driver')
  let last = -1
  return (distance, economy) => {
    const level = crowdLevel(distance, economy, last)
    if (level === last) return
    for (const [obj, source] of parts) obj.geometry = reduced(source, level)
    face?.userData.detail(level)
    if (ready) last = level
  }
}
export function crowdLevel(distance, economy, last) {
  const d = distance * (economy ? 1.5 : 1)
  return d > (last === 2 ? 15 : 18) ? 2 : d > (last > 0 ? 5 : 6.5) ? 1 : 0
}
