// Timelines are in simulation seconds. Renderers sample these curves without
// owning inventory, advancing time or firing one-shot sound events.
export const ease = (t, a, b) => {
  const x = Math.min(1, Math.max(0, (t - a) / (b - a)))
  return x * x * (3 - 2 * x)
}
export const pulse = (t, a, b, c, d) => ease(t, a, b) * (1 - ease(t, c, d))
export const consumable = (k) => ['coffee', 'water', 'food', 'meal'].includes(k)
export function plan(k, pack) {
  const first =
    k === 'water'
      ? !pack.ml
      : k === 'coffee'
        ? !pack.sips || pack.sips === 3
        : k === 'meal'
          ? !pack.bites
          : true
  const events = {
    water: [
      [0.202, first ? 'seal' : 'twist'],
      [0.474, 'swallow'],
      [0.58, 'swallow'],
      [0.828, 'twist'],
    ],
    coffee: [...(first ? [[0.22, 'tab']] : []), [0.485, 'swallow']],
    meal: [...(first ? [[0.135, 'rustle']] : []), [0.47, 'crunch']],
    food: [
      [0.11, 'rustle'],
      [0.32, 'crunch'],
      [0.56, 'crunch'],
      [0.8, 'crunch'],
    ],
  }
  return {
    first,
    events: events[k],
    initial:
      k === 'water'
        ? pack.ml || 500
        : k === 'coffee'
          ? pack.sips || 3
          : k === 'meal'
            ? pack.bites || 3
            : 1,
  }
}
export function gesture(action) {
  const k = action?.kind
  const t = action?.pct || 0
  const held = pulse(t, 0, 0.145, 0.88, 1)
  const twist = k === 'water' ? pulse(t, 0.15, 0.266, 0.777, 0.865) : 0
  const loose = k === 'water' ? pulse(t, 0.232, 0.332, 0.706, 0.806) : 0
  const left =
    k === 'water'
      ? pulse(t, 0.062, 0.156, 0.856, 0.943)
      : k === 'coffee' && action.first
        ? pulse(t, 0.094, 0.187, 0.26, 0.337)
        : k === 'food'
          ? held
          : 0
  const bite =
    k === 'food' ? Math.min(2, Math.max(0, Math.floor((t - 0.18) / 0.24))) : 0
  const contact =
    k === 'water'
      ? pulse(t, 0.323, 0.467, 0.602, 0.707)
      : k === 'coffee'
        ? pulse(t, action.first ? 0.275 : 0.17, 0.446, 0.624, 0.888)
        : k === 'meal'
          ? pulse(t, 0.195, 0.442, 0.543, 0.825)
          : k === 'food'
            ? pulse(t - 0.24 * bite, 0.18, 0.294, 0.326, 0.405)
            : 0
  const tipped =
    k === 'water'
      ? pulse(t, 0.436, 0.52, 0.61, 0.683)
      : k === 'coffee'
        ? pulse(t, 0.42, 0.5, 0.592, 0.667)
        : 0
  const progress = ease(t, 0.45, 0.62)
  const stage =
    k === 'water'
      ? t < 0.145
        ? 'Taking out water'
        : t < 0.32
          ? action.first
            ? 'Breaking the seal'
            : 'Opening bottle'
          : t < 0.71
            ? 'Drinking water'
            : t < 0.91
              ? 'Replacing cap'
              : 'Lowering bottle'
      : k === 'coffee' && action.first && t < 0.285
        ? 'Opening lid'
        : k === 'food' && t < 0.18
          ? 'Opening chips'
          : k === 'meal' && action.first && t < 0.19
            ? 'Unwrapping lunch'
            : action?.name
  return { held, twist, loose, left, contact, tipped, progress, stage, bite }
}
// Keep the open container separate from sealed spares. Counts include
// the current container. Effects and stock commit together, once.
export function consume(k, pack, trip) {
  let amount = 0,
    comfort = 0
  if (k === 'water') {
    pack.ml = (pack.ml || 500) - 125
    amount = 11
    comfort = 1.75
    pack.held = pack.ml ? 'water' : null
    if (!pack.ml) pack.water--
  } else if (k === 'coffee') {
    pack.sips = (pack.sips || 3) - 1
    amount = 6
    comfort = 13 / 3
    pack.held = pack.sips ? 'coffee' : null
    if (!pack.sips) pack.coffee--
  } else if (k === 'meal') {
    pack.bites = (pack.bites || 3) - 1
    trip.food = Math.min(100, trip.food + 24)
    if (!pack.bites) pack.meal--
  } else if (k === 'food') {
    trip.food = Math.min(100, trip.food + 32)
    amount = -3
    pack.food--
  }
  trip.water = Math.max(0, Math.min(100, trip.water + amount))
  trip.comfort = Math.max(0, trip.comfort - comfort)
}
export function portions(k, p) {
  if (k === 'coffee' && p.sips)
    return p.sips + (p.sips === 1 ? ' sip' : ' sips')
  if (k === 'water' && p.ml) return p.ml + ' ml'
  if (k === 'meal' && p.bites)
    return p.bites + (p.bites === 1 ? ' bite' : ' bites')
  return ''
}
export function startSmoke(t) {
  t.smoking = true
  t.cig = { age: 0, burn: 0, end: 0 }
}
export function endSmoke(t) {
  t.smoking = false
  t.cig = null
}
export function smokePose(c) {
  if (!c) return { lift: 0, draw: 0, flame: 0, light: 0, ember: 0, exhale: 0 }
  const age = c.age,
    cycle = (age + 6.98) % 8.5
  const light = pulse(age, 0.24, 0.73, 1.53, 2.12)
  const flame = pulse(age, 0.81, 0.91, 1.36, 1.52)
  const ember = ease(age, 0.92, 1.28) * (1 - ease(c.end, 0, 0.55))
  const inhale = pulse(cycle, 0, 0.7, 1.91, 2.69) * ease(age, 3, 5)
  const lift =
    Math.max(pulse(age, 0, 0.73, 1.82, 2.68), inhale) *
    (1 - ease(c.end, 0, 0.6))
  const exhale = Math.max(
    pulse(age, 1.93, 2.33, 2.82, 3.58),
    pulse(cycle, 2.02, 2.52, 2.86, 3.82) * ease(age, 4, 6),
  )
  return { light, flame, ember, lift, draw: ember * lift, exhale }
}
export function advanceSmoke(t, dt, wind, play) {
  const c = t.cig
  if (!t.smoking || !c) return
  const prev = c.age
  c.age += dt
  for (const [at, sound] of [
    [0.48, 'tab'],
    [0.81, 'spark'],
    [1.54, 'tab'],
  ])
    if (prev < at && c.age >= at) play(sound)
  const pose = smokePose(c)
  c.burn = Math.min(
    1,
    c.burn + (dt * pose.ember * (1 + 1.65 * pose.draw + 0.46 * wind)) / 159,
  )
  if (c.burn >= 1) {
    c.end += dt
    if (c.end >= 1.12) {
      endSmoke(t)
      return true
    }
  }
}
