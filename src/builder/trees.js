// Renderer-independent register of placeable tree species. Metres, +Y up.
import pack from './trees.json' with { type: 'json' }
import baked from '../data/trees.json' with { type: 'json' }

// Stand-ins are batched in square blocks of this size in metres, so blocks
// far outside the view are culled. Card models are chosen tree by tree.
export const TREE_BLOCK = 1536
export const NEAR_TREES = 48

export function treeSpecies(id) {
  const s = pack.species[id]
  return s && baked[s.model] ? { id, ...s, baked: baked[s.model] } : undefined
}

// The caller's nominal plate height becomes a planted height. Everything
// derived from the tree (scale, collision radius, crown reach) comes from
// the one baked record.
export function treeSize(id, h) {
  const s = treeSpecies(id)
  if (!s) return undefined
  const height = Math.min(
    s.height[1],
    Math.max(s.height[0], h * s.heightFactor),
  )
  const scale = height / s.baked.height
  const { min, max } = s.baked.bounds
  return {
    height,
    scale,
    stem: s.baked.stemRadius * scale,
    reach: Math.max(-min[0], max[0], -min[2], max[2]) * scale,
    clear: (s.baked.crown.centre[1] - s.baked.crown.radii[1]) * scale,
  }
}

export function treeBlock(x, z) {
  return Math.floor(x / TREE_BLOCK) + '/' + Math.floor(z / TREE_BLOCK)
}

// Which trees of a block draw as card models: those within `near` metres of
// the eye, nearest first, at most `limit`. A tree already shown stays until
// it is 10% beyond the range, so the swap does not flicker at the boundary.
// `trees` are {x, z}; `shown` is the previous result.
export function nearTrees(trees, ex, ez, near, shown = [], limit = NEAR_TREES) {
  const held = new Set(shown),
    picked = []
  for (let i = 0; i < trees.length; i++) {
    const d = Math.hypot(trees[i].x - ex, trees[i].z - ez)
    if (d < near * (held.has(i) ? 1.1 : 1)) picked.push([d, i])
  }
  return picked
    .sort((a, b) => a[0] - b[0] || a[1] - b[1])
    .slice(0, limit)
    .map((p) => p[1])
}

export function validateTrees(species = pack.species, models = baked) {
  const errors = []
  for (const [id, s] of Object.entries(species)) {
    const say = (m) => errors.push(id + ': ' + m)
    if (!/^[a-z][a-z0-9-]*$/.test(id)) say('id must be a lower-case slug')
    const b = models[s.model]
    if (!b) {
      say('unknown model ' + s.model)
      continue
    }
    if (!(s.heightFactor > 0)) say('heightFactor must be positive')
    if (!(s.height?.[0] > 0 && s.height[1] >= s.height[0]))
      say('height must be an ascending pair in metres')
    if (!(s.near > 0)) say('near must be a distance in metres')
    if (!(s.tone > 0)) say('tone must be positive')
    if (!Number.isInteger(s.plate) || s.plate < 0 || s.plate > 3)
      say('plate must be a chaparral tree plate, 0 to 3')
    if (!s.evidence) say('evidence is required')
    if (!(b.height > 0 && b.stemRadius > 0)) say('model has no measured size')
    if (!/^CC0/.test(b.license)) say('model licence is not CC0')
  }
  return errors
}

// Which tree a street-tree rule plants at a point. The share is decided by
// position, not by the caller's random stream, so adding a species to a
// region's data leaves every other placement where it was.
export function streetTreeKind(rule, x, z, fallback) {
  if (!rule?.species) return fallback
  const n = Math.sin(x * 12.9898 + z * 78.233) * 43758.5453
  return n - Math.floor(n) < (rule.speciesShare ?? 1) ? rule.species : fallback
}
