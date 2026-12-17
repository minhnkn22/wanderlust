export const tips = [0, 10, 15, 20]
const safeText = (s) => typeof s === 'string' && !!s.trim() && !/[<>"]/u.test(s)
export function configure(row, picks = {}) {
  if (!row?.options) return row
  let price = row.price
  const labels = [],
    selected = {}
  for (const [group, choices] of Object.entries(row.options)) {
    const choice =
      choices.find(([name]) => name === picks?.[group]) ?? choices[0]
    const [name, cents] = choice
    selected[group] = name
    price += cents
    if (name !== 'No extra') labels.push(name)
  }
  return { ...row, selected, name: [row.name, ...labels].join(' · '), price }
}
export function validMenu(menu) {
  return (
    Array.isArray(menu) &&
    menu.length > 0 &&
    menu.every((v) => v && typeof v.id === 'string') &&
    new Set(menu.map((v) => v.id)).size === menu.length &&
    menu.every(
      (v) =>
        /^[a-z-]+$/.test(v.id) &&
        ['coffee', 'water', 'meal'].includes(v.item) &&
        Number.isSafeInteger(v.price) &&
        v.price > 0 &&
        typeof v.name === 'string' &&
        v.name &&
        safeText(v.name) &&
        [v.detail, v.section].every((s) => s === undefined || safeText(s)) &&
        (!v.options ||
          Object.entries(v.options).every(
            ([label, choices]) =>
              safeText(label) &&
              Array.isArray(choices) &&
              choices.length &&
              choices[0]?.[1] === 0 &&
              choices.every(
                (c) =>
                  Array.isArray(c) &&
                  safeText(c[0]) &&
                  Number.isSafeInteger(c[1]) &&
                  c[1] >= 0,
              ),
          )) &&
        Number.isFinite(v.seconds) &&
        v.seconds >= 1 &&
        v.seconds <= 6 &&
        /^#[\da-f]{6}$/i.test(v.color),
    )
  )
}
export function bill(rows, percent) {
  if (!tips.includes(percent) || rows.length > 4) throw Error('Invalid ticket')
  const subtotal = rows.reduce((a, b) => a + b.price, 0)
  const tip = Math.round((subtotal * percent) / 100)
  return { subtotal, tip, total: subtotal + tip }
}
export function ticket(rows, percent, pack) {
  const amounts = bill(rows, percent)
  if (!rows.length || pack.cash < amounts.total) return null
  let used = false
  return {
    ...amounts,
    commit() {
      if (used || pack.cash < amounts.total) return false
      used = true
      pack.cash -= amounts.total
      pack.tips = (pack.tips || 0) + amounts.tip
      pack.servings ??= {}
      for (const row of rows) {
        const k = row.item
        const queue = (pack.servings[k] ??= [])
        while (queue.length < pack[k]) queue.push(null)
        queue.push(row)
        pack[k]++
        if (k === 'coffee') pack.sips ||= 3
        if (k !== 'meal') pack.held = k
      }
      return true
    },
  }
}
