// Renderer-free treatment for an existing surveyed road. The highway owns
// width, grade and lane access. Grit and work zones are inferred finishes.
const clamp = (x) => Math.min(1, Math.max(0, x))
function noise(seed) {
  let x = Math.imul(seed ^ 0x67019d, 0x45d9f3b)
  x = Math.imul(x ^ (x >>> 16), 0x45d9f3b)
  return ((x ^ (x >>> 16)) >>> 0) / 4294967296
}

export function finishAt(pack, s, area, freeway, span, stream) {
  const recipe = freeway ? pack.freeway : pack.districts[area]
  if (pack.version !== 1 || !recipe) throw Error('Unknown road finish ' + area)
  // Vary wear by resurfacing run. Feather the first twelve metres into
  // the previous lift. Paving age is independent of render-tile boundaries.
  const k = Math.floor(s / 402)
  const age =
    noise(k - 1) + (noise(k) - noise(k - 1)) * clamp((s - k * 402) / 12)
  const weather = clamp(recipe.wear + 0.78 * (age - 0.5))
  return [
    freeway ? 1 : 0,
    weather,
    recipe.grit * (1 - 0.66 * stream),
    span ? 1 : 0,
  ]
}

// Compact maintenance descriptor shared by every triangle in a 72 m lot.
// A positive length describes an asphalt patch, a negative one a city
// utility cover. Leave six metres of clear pavement at each lot boundary.
export function repairAt(pack, s, area, freeway, width, clear) {
  const k = Math.floor(s / 72) * 11
  const recipe = freeway ? pack.freeway : pack.districts[area]
  if (!clear || noise(k) > recipe.utility) return [0, 0, 0, 0]
  const radius = 0.33 + noise(k + 1) * 0.69
  const x =
    (0.5 + noise(k + 2) * (width - radius - 1.21)) *
    (noise(k + 3) > 0.5 ? 1 : -1)
  const y = 11 + 50 * noise(k + 4)
  if (area === 'urban' && !freeway && noise(k + 5) < 0.56)
    return [x, y, 0.323, -1]
  return [x, y, radius, 1.23 + 3.24 * noise(k + 6)]
}

export function wornStrip(s, area, freeway, bridge) {
  const white = freeway || bridge || area === 'urban'
  const fresh = noise(Math.floor(s / 234)) > 0.52
  return {
    center: fresh ? 0xf5bc34 : 0xe2ad42,
    outer: white ? 0xf2f0df : fresh ? 0xefeada : 0xdcd8ca,
    reflector: freeway || bridge ? 12 : 24,
  }
}

// Direction is the signed angle change along increasing trip station.
// Its sign selects the outside shoulder. On the back face the arrow is
// mirrored, presenting the opposite direction for southbound drivers.
export function bendBoard(s, along, clear) {
  if (!clear || s % 18 !== 0) return 0
  const a = along(s - 34).angle,
    b = along(s + 34).angle
  const yaw = Math.atan2(Math.sin(b - a), Math.cos(b - a))
  if (Math.abs(yaw) < 0.25 || (Math.abs(yaw) < 0.47 && s % 36 !== 0)) return 0
  return Math.sign(yaw)
}
