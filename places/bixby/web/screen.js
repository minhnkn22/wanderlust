// The car's screen: a frame with a dock of apps. An app is made when it is first opened and told when it is seen.
import { clamp, h, icon, keep, mark, press, put } from './ui.js'
import { say } from './words.js'
import { car } from './apps/car.js'
import { games } from './apps/games.js'
import { music } from './apps/music.js'
import { trip } from './apps/trip.js'
import { video } from './apps/video.js'
import { web } from './apps/web.js'

const apps = { trip, music, video, games, car, web }

const memory = keep('screen', (v) => ({ app: Object.hasOwn(apps, v?.app) ? v.app : 'trip' }))

export const percent = (battery) => Math.round(clamp(battery > 1 ? battery : battery * 100, 0, 100))

export function makeScreen(layer) {
  const made = {}
  let here = null
  let open = false
  let large = false
  let leaving

  const name = h('h2', { class: 'wl-title' })
  const clock = h('span', { class: 'wl-clock' })
  const area = h('span', { class: 'wl-area' })
  const speed = h('span', { class: 'wl-speed' })
  const charge = h('span', { class: 'wl-charge' }, icon('battery'), h('b'))
  const grow = press('larger', say('screen.larger'), () => resize(!large), { quiet: true, class: 'wl-grow' })
  const away = press('small', say('screen.video.small'), () => close(), { quiet: true, class: 'wl-away' })
  const panes = h('div', { class: 'wl-panes' })
  const dock = h('nav', { class: 'wl-dock', 'aria-label': say('screen.apps') })
  const buttons = {}
  for (const id of Object.keys(apps)) {
    buttons[id] = h('button', { class: 'wl-app', 'data-app': id, onclick: () => show(id) }, h('i', {}, icon(id)), h('span', { text: say('screen.apps.' + id) }))
    dock.append(buttons[id])
  }
  const shell = h(
    'section',
    { class: 'wl-screen', 'aria-label': say('hud.tabs.screen'), hidden: true },
    dock,
    h('div', { class: 'wl-body' }, h('header', { class: 'wl-head' }, name, h('div', { class: 'wl-facts' }, area, speed, charge, clock), grow, away), panes),
  )
  layer.root.append(shell)

  function resize(on) {
    large = on
    shell.classList.toggle('wl-large', on)
    grow.querySelector('.wl-icon').replaceWith(icon(on ? 'smaller' : 'larger'))
    grow.title = say(on ? 'screen.smaller' : 'screen.larger')
    grow.setAttribute('aria-label', grow.title)
    layer.hold('large', on && open)
    settle()
  }

  // Where things lie is only asked for after something has changed it.
  function settle() {
    made[here]?.laid?.()
    layer.tube.lay()
  }

  function show(id) {
    if (!Object.hasOwn(apps, id)) id = memory.get().app
    if (here === id && open) return
    const first = !made[id]
    if (first) {
      const pane = h('div', { class: 'wl-pane wl-pane-' + id, 'data-pane': id })
      panes.append(pane)
      made[id] = { pane, ...apps[id](pane, layer) }
    }
    if (here && here !== id) hide(here)
    here = id
    memory.set({ app: id })
    for (const [key, button] of Object.entries(buttons)) mark(button, 'aria-current', key === id)
    put(name, say('screen.apps.' + id))
    made[id].pane.hidden = false
    made[id].tick?.(layer.now)
    made[id].shown?.()
    settle()
  }
  function hide(id) {
    made[id].gone?.()
    made[id].pane.hidden = true
  }

  function openIt(app) {
    clearTimeout(leaving)
    const was = open
    if (!was) {
      open = true
      shell.hidden = false
      layer.send('did:opened_screen')
      shell.classList.remove('wl-leaves')
      document.exitPointerLock?.()
      layer.hold('large', large)
      tick(layer.now)
      here = here && (!app || app === here) ? here : app || memory.get().app
      const wish = here
      here = null
      show(wish)
    } else if (app) show(app)
    layer.arrange()
  }

  function close() {
    if (!open) return
    open = false
    made[here]?.gone?.()
    layer.hold('large', false)
    shell.classList.add('wl-leaves')
    leaving = setTimeout(() => {
      shell.hidden = true
      for (const app of Object.values(made)) app.pane.hidden = true
    }, 200)
    layer.arrange()
    layer.toGame()
  }

  function tick(s) {
    if (!open) return
    put(clock, s.clock ?? '')
    put(area, s.area ?? '')
    put(speed, s.seated ? Math.round((s.speed ?? 0) * 2.23694) + ' mph' : '')
    charge.hidden = typeof s.battery !== 'number'
    if (!charge.hidden) put(charge.lastChild, percent(s.battery) + '%')
    made[here]?.tick?.(s)
  }

  shell.addEventListener('animationend', (event) => event.target === shell && settle())
  addEventListener('resize', () => open && settle())

  return {
    open: openIt,
    close,
    tick,
    isOpen: () => open,
    app: () => (open ? here : null),
    large: () => large,
    resize,
    shell,
    /** Keys for the app that is seen, such as a game that is being played. */
    key: (event) => (open && made[here]?.key?.(event)) || false,
    enter: () => buttons[here].focus(),
    // The film or a menu is over the game: an app stops its clock meanwhile.
    rest: () => open && made[here]?.rest?.(),
    settle,
  }
}
