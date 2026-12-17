export const spacing = 4800,
  first = 1044
export const nearestStop = (s) =>
  first + Math.round((s - first) / spacing) * spacing
export const nextStop = (s, direction) => {
  const stop = nearestStop(s)
  return (stop - s) * direction >= -12 ? stop : stop + direction * spacing
}
export const stopOffset = 10.6
