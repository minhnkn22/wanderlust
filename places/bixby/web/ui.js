// Small helpers that every part of the layer shares.

export const icons = {
  trip: 'M6 20a2 2 0 1 0 0-4 2 2 0 0 0 0 4z M18 8a2 2 0 1 0 0-4 2 2 0 0 0 0 4z M8 18h7q4 0 4-3.5T15 11H9q-4 0-4-3.5T9 4h4',
  music: 'M9 18V5l11-2v13 M6 21a3 3 0 1 0 0-6 3 3 0 0 0 0 6z M17 19a3 3 0 1 0 0-6 3 3 0 0 0 0 6z',
  video: 'M3 5h18v14H3z M10 9l5 3-5 3z',
  games: 'M7 7h10q4 0 4.5 6T19 18q-1.5 0-3-3H8q-1.5 3-3 3-3 0-2.5-5T7 7z M8 9.5v3.5 M6.2 11.2h3.6 M15.5 10h.1 M17.5 12.5h.1',
  car: 'M4 16v-4l2-5q.5-1.5 2-1.5h8q1.5 0 2 1.5l2 5v4z M4 12h16 M6 16v2.5 M18 16v2.5 M7.5 14h.1 M16.5 14h.1',
  web: 'M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18z M3 12h18 M12 3q-8 9 0 18 M12 3q8 9 0 18',
  guide: 'M12 6q-4-3-10-2v15q6-1 10 2 4-3 10-2V4q-6-1-10 2z M12 6v15',
  battery: 'M2 6h18v12H2z M22 10v4 M12 8l-3 4h4l-3 4',
  sound: 'M3 9h4l5-5v16l-5-5H3z M15.5 8.5q3 3.5 0 7 M18.5 5.5q6 6.5 0 13',
  pause: 'M8 5v14 M16 5v14',
  play: 'M7 4l12 8-12 8z',
  next: 'M9 5l7 7-7 7',
  back: 'M15 5l-7 7 7 7',
  skip: 'M5 5l10 7-10 7z M19 5v14',
  more: 'M12 5v14 M5 12h14',
  less: 'M5 12h14',
  close: 'M6 6l12 12 M18 6L6 18',
  small: 'M14 5l6 7-6 7 M4 12h16',
  larger: 'M14 4h6v6 M20 4l-7 7 M10 20H4v-6 M4 20l7-7',
  smaller: 'M20 10h-6V4 M14 10l7-7 M4 14h6v6 M10 14l-7 7',
  float: 'M3 4h18v16H3z M12 12h6v5h-6z',
  dock: 'M3 4h18v16H3z M7 8l8 7 M15 10v5h-5',
  out: 'M14 4h6v6 M20 4l-9 9 M18 14v6H4V6h6',
  lights: 'M10 5h-2q-5 1-5 7t5 7h2z M14 7l7-1 M14 12h7 M14 17l7 1',
  window: 'M3 20V11l6-7h12v16z M3 12h18 M14 15.5h3',
  wheel: 'M2.5 12a9.5 9.5 0 1 0 19 0 9.5 9.5 0 1 0-19 0 M3 11q9-4 18 0 M4 12q6 1 7 9 M20 12q-6 1-7 9 M11 12h2',
  pin: 'M12 21q-7-7-7-11.5a7 7 0 0 1 14 0Q19 14 12 21z M12 12a2.5 2.5 0 1 0 0-5 2.5 2.5 0 0 0 0 5z',
  check: 'M5 12.5l4.5 4.5L19 7',
  list: 'M9 6h11 M9 12h11 M9 18h11 M4.5 6h.1 M4.5 12h.1 M4.5 18h.1',
  voice: 'M4 10v4 M8 7v10 M12 4v16 M16 8v8 M20 10.5v3',
  search: 'M10.5 17a6.5 6.5 0 1 0 0-13 6.5 6.5 0 0 0 0 13z M15.5 15.5L21 21',
  person: 'M12 11.5a4 4 0 1 0 0-8 4 4 0 0 0 0 8z M4.5 20.5q0-6 7.5-6t7.5 6',
  dice: 'M4 4h16v16H4z M8.5 8.5h.1 M15.5 8.5h.1 M12 12h.1 M8.5 15.5h.1 M15.5 15.5h.1',
  undo: 'M4 5v5h5 M4.5 10a8 8 0 1 1-.3 4.5',
  map: 'M3 5l6-3 6 3 6-3v17l-6 3-6-3-6 3z M9 2v17 M15 5v17',
}

const SVG = 'http://www.w3.org/2000/svg'

export function icon(name) {
  const svg = document.createElementNS(SVG, 'svg')
  svg.setAttribute('viewBox', '0 0 24 24')
  svg.setAttribute('aria-hidden', 'true')
  svg.setAttribute('class', 'wl-icon')
  svg.dataset.icon = name
  const path = document.createElementNS(SVG, 'path')
  path.setAttribute('d', icons[name])
  svg.append(path)
  return svg
}

export function swap(button, name) {
  const old = button.querySelector('.wl-icon')
  if (old?.dataset.icon !== name) old.replaceWith(icon(name))
}

/** h('button', { class: 'wl-x', text: 'Hi', onclick }, child, …) */
export function h(tag, props = {}, ...kids) {
  const node = document.createElement(tag)
  for (const [key, value] of Object.entries(props)) {
    if (value === undefined || value === null || value === false) continue
    if (key === 'text') node.textContent = value
    else if (key === 'class') node.className = value
    else if (key.startsWith('on')) node.addEventListener(key.slice(2), value)
    else if (key === 'style') node.style.cssText = value
    else node.setAttribute(key, value === true ? '' : value)
  }
  if (tag === 'button' && !props.type) node.type = 'button'
  node.append(...kids.filter((kid) => kid || kid === 0))
  return node
}

/** A button with an icon, and with words beside it unless they are only for the ear. */
export function press(name, words, onclick, props = {}) {
  const { class: extra = '', quiet = false, ...rest } = props
  return h(
    'button',
    { class: `wl-press ${quiet ? 'wl-only' : ''} ${extra}`, 'aria-label': words, title: quiet ? words : null, onclick, ...rest },
    name && icon(name),
    !quiet && h('span', { text: words }),
  )
}

/** A link that leaves the game in a tab of its own and tells the other side nothing. */
export const away = (url, words, props = {}) => h('a', { href: url, target: '_blank', rel: 'noopener noreferrer', text: words, ...props })

/** Writes only what has changed, so that a quiet screen costs no layout. */
export function put(node, text) {
  text = String(text)
  if (node.textContent !== text) node.textContent = text
}

export function mark(node, name, value) {
  value = String(value)
  if (node.getAttribute(name) !== value) node.setAttribute(name, value)
}

export const clamp = (value, least, most) => Math.min(Math.max(value, least), most)

export const calm = () => matchMedia('(prefers-reduced-motion: reduce)').matches

/** localStorage may be full, forbidden or filled with something else. `check` turns what was read into what may be used. */
export function keep(key, check) {
  const name = 'wanderlust.' + key + '.v1'
  let value
  try {
    value = check(JSON.parse(localStorage.getItem(name)))
  } catch {
    value = check(null)
  }
  return {
    get: () => value,
    set(next) {
      value = check(next)
      try {
        localStorage.setItem(name, JSON.stringify(value))
      } catch {
        // It lasts as long as the page then.
      }
    },
  }
}

export const number = (value, least, most, otherwise) => (typeof value === 'number' && value >= least && value <= most ? value : otherwise)
