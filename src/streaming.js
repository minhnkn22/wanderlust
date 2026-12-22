// One detached neighbour on the side we are approaching. The active ring
// still owns visibility, collisions and the lifetime of mounted objects.
export function approaching(s, previous, span, radius) {
  const center = Math.floor(s / span)
  const offset = s - center * span
  const lead = Math.min(120, span / 2)
  if (s > previous && span - offset < lead) return center + radius + 1
  if (s < previous && offset < lead) return center - radius - 1
}

// Each yield ends an indivisible recipe step. A jump or a fast crossing
// drains any unfinished work immediately, just like a cold load.
export function advanceBuild(slot, immediate = false) {
  if (!slot.build) return slot.ready
  const end = immediate ? Infinity : performance.now() + 3
  do {
    const step = slot.build.next()
    if (step.done) {
      slot.build = null
      return (slot.ready = step.value)
    }
  } while (immediate || performance.now() < end)
}
