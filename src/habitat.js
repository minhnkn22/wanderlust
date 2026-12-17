// Signed X/Z coordinates in metres, ordered highway chainage in metres.
// Cover values come from geodata/edges.py. No inferred trees in mapped
// agriculture, buildings, bare rock, mapped water or on the sand.
const families = new Set(['oak', 'prairie', 'sage', 'pine', 'cypress', 'marsh'])
export function habitatIndex(pack) {
  if (
    pack.version !== 1 ||
    !Array.isArray(pack.zones) ||
    !pack.zones.length ||
    !Array.isArray(pack.wind) ||
    pack.wind.length !== 2 ||
    !pack.wind.every(Number.isFinite) ||
    Math.hypot(...pack.wind) < 0.1
  )
    throw Error('Invalid habitat pack')
  const ids = new Set()
  const magnitude = Math.hypot(...pack.wind)
  const wind = pack.wind.map((a) => a / magnitude)
  const zones = pack.zones
    .map(([id, start, end, family, density, dry]) => {
      if (
        typeof id !== 'string' ||
        !id ||
        ids.has(id) ||
        ![start, end, density, dry].every(Number.isFinite) ||
        !families.has(family) ||
        !(start >= 0 && end > start) ||
        !(density > 0 && density <= 1.4 && dry >= 0 && dry <= 1)
      )
        throw Error('Invalid habitat ' + id)
      ids.add(id)
      return { id, start, end, family, density, dry, wind }
    })
    .sort((a, b) => a.start - b.start)
  for (let i = 1; i < zones.length; i++)
    if (zones[i].start < zones[i - 1].end)
      throw Error('Overlapping habitat zones')
  return (s) => {
    let l = 0,
      h = zones.length
    while (l < h) {
      const m = (l + h) >> 1
      if (zones[m].end <= s) l = m + 1
      else h = m
    }
    if (l < zones.length && s >= zones[l].start) return zones[l]
  }
}

// Each candidate has its own stream. Adding a plant in one terrain cell
// cannot shift a neighbor when the streaming order or mesh detail changes.
function jitter(x, z) {
  let a =
    Math.imul(Math.round(x * 4), 0x4f1bbcdd) ^
    Math.imul(Math.round(z * 4), 0x611e5b49)
  a = Math.imul(a ^ (a >>> 16), 0x7feb352d)
  a = Math.imul(a ^ (a >>> 15), 0x846ca68b)
  return ((a ^ (a >>> 16)) >>> 0) / 4294967296
}
export function habitatPlant(zone, x, z, d, code, tint, spacing = 10) {
  if (!zone || d < 13 || d > 414 || (code > 3 && code !== 10 && code !== 11))
    return
  const { family, density, dry } = zone
  const moisture = (tint & 7) / 7
  const dryness = 0.54 * dry + 0.46 * (1 - moisture)
  const woods = code === 1
  const pasture = code === 3 || code === 11
  const reeds = code === 10
  const edge = d <= 26
  const maritime = family === 'pine' || family === 'cypress'
  const grove =
    0.5 +
    0.21 * Math.cos(x * 0.047 + z * 0.029) +
    0.19 * Math.sin(z * 0.081 - x * 0.013) +
    0.1 * Math.sin(z * 0.105 + x * 0.146)
  const patch = 0.34 + 1.28 * grove
  const green = 0.19 + 0.81 * moisture
  // Preserve open, golden slopes. Aerial green intensity concentrates
  // woodland in draws without inventing trees throughout every pasture.
  let treeChance = woods
    ? 0.365
    : family === 'oak'
      ? 0.109
      : maritime
        ? 0.224
        : family === 'sage'
          ? 0.039
          : 0.014
  if (pasture) treeChance *= 0.16
  if (code === 2) treeChance *= 0.25
  if (edge || reeds) treeChance = 0
  const trees =
    treeChance * density * patch * (woods ? 0.86 + 0.19 * green : green)
  const brush = woods
    ? 0.061
    : reeds
      ? 0.36
      : pasture
        ? 0.023
        : family === 'sage'
          ? 0.231
          : family === 'prairie'
            ? 0.068
            : 0.099
  const herbs =
    d > 127 ? 0 : edge ? 0.77 : woods ? 0.053 : pasture ? 0.37 : 0.22
  const roll = jitter(x, z) * (10 / spacing) ** 2
  if (roll >= trees + brush * patch + herbs) return
  const seed = jitter(z + 41.5, x - 21)
  let form, height
  if (roll < trees) {
    const alt = jitter(x - 47, z + 17)
    if (
      family === 'cypress' ||
      family === 'marsh' ||
      (family === 'prairie' && dry < 0.6)
    )
      form = alt < 0.76 ? 'cypress' : 'pine'
    else if (family === 'pine') form = alt < 0.81 ? 'pine' : 'cypress'
    else form = 'oak'
    height =
      (form === 'pine'
        ? 9 + 9.7 * seed
        : form === 'cypress'
          ? 7.9 + 7.6 * seed
          : 6.15 + 5.7 * seed) * (woods ? 1 : 0.76 + 0.22 * green)
  } else if (roll < trees + brush * patch) {
    form = reeds ? 'rush' : 'sage'
    height = (edge ? 0.38 : 0.76) + seed * (reeds ? 1.34 : edge ? 0.69 : 1.58)
  } else {
    form = reeds ? 'rush' : 'grass'
    height = 0.42 + seed * 0.65
  }
  const yaw = jitter(x + 37, z + 21) * Math.PI
  return {
    form,
    height,
    dryness,
    seed,
    wind: zone.wind,
    yaw,
    detail: d < 158,
    tint,
  }
}
