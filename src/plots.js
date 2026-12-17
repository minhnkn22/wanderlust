// Closed rectangles may overlap more than one cell. Query using the moving
// object's radius so a collision can't disappear at a tile boundary.
export function spatialIndex(items, size = 48) {
  const cells = new Map()
  const cell = (x) => Math.floor(x / size)
  for (const obj of items) {
    for (let i = cell(obj.l); i <= cell(obj.u); i++)
      for (let j = cell(obj.top); j <= cell(obj.bottom); j++) {
        const key = i + '/' + j
        if (!cells.has(key)) cells.set(key, [])
        cells.get(key).push(obj)
      }
  }
  return (x, z, r, test) => {
    for (let i = cell(x - r); i <= cell(x + r); i++)
      for (let j = cell(z - r); j <= cell(z + r); j++) {
        const bucket = cells.get(i + '/' + j)
        if (bucket?.some(test)) return true
      }
    return false
  }
}
export function bounds(poly) {
  const x = poly.filter((_, i) => !(i % 2)),
    z = poly.filter((_, i) => i % 2)
  return {
    l: Math.min(...x),
    u: Math.max(...x),
    top: Math.min(...z),
    bottom: Math.max(...z),
  }
}
