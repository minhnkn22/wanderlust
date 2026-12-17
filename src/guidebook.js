// Resolve content once against the travel graph. Highway distances are
// along the drive in metres. Street coordinates belong to one district.
export function compileStories(stories, photos, places) {
  const ids = new Set()
  return stories.map((row) => {
    const fail = () => {
      throw Error('Invalid travel guide entry ' + row.id)
    }
    if (
      !row.id ||
      ids.has(row.id) ||
      !row.title ||
      !row.story ||
      !row.where ||
      !/^https:\/\//.test(row.source) ||
      !row.photos?.length ||
      row.photos.some((id) => !photos[id]?.author || !photos[id]?.license) ||
      ['area', 'station', 'venue', 'target', 'region'].filter(
        (k) => row[k] != null,
      ).length !== 1
    )
      fail()
    ids.add(row.id)
    let anchor
    if (row.area) {
      if (!places.some((p) => p.id === row.area)) fail()
      anchor = { id: row.area }
    } else if (row.station != null) anchor = { id: 'route', s: row.station }
    else
      anchor = places.find((p) =>
        row.venue
          ? p.venue === row.venue
          : p.name === (row.region || row.target),
      )
    if (!anchor) fail()
    const route = anchor.id === 'route',
      radius = row.radius ?? (route ? 114 : 82)
    if (
      !Number.isFinite(radius) ||
      radius <= 0 ||
      (!row.area &&
        !(route ? [anchor.s] : [anchor.x, anchor.z]).every(Number.isFinite))
    )
      fail()
    return {
      ...row,
      anchor,
      radius,
      rank: row.area ? 0 : row.region ? 1 : row.station != null ? 2 : 3,
    }
  })
}
export function guideTracker(book, seen = new Set()) {
  const byArea = new Map()
  for (const row of book) {
    if (!byArea.has(row.anchor.id)) byArea.set(row.anchor.id, [])
    byArea.get(row.anchor.id).push(row)
  }
  let nearby = null
  return {
    seen,
    get nearby() {
      return nearby
    },
    update(area, p) {
      let best = null,
        score = -Infinity
      for (const row of byArea.get(area) || []) {
        const a = row.anchor
        const d = row.area
          ? 0
          : area === 'route'
            ? Math.abs(p.s - a.s)
            : Math.hypot(p.x - a.x, p.z - a.z)
        const ratio = d / row.radius
        if (ratio > (row === nearby ? 1.17 : 1)) continue
        const priority = row.rank * 3 - ratio + (row === nearby ? 0.1 : 0)
        if (priority > score) {
          best = row
          score = priority
        }
      }
      if (best === nearby) return null
      nearby = best
      if (!best) return null
      const first = !seen.has(best.id)
      seen.add(best.id)
      return { row: best, first }
    },
  }
}
