// The car's screen and the trip guide, laid over the game's canvas. The page loads this file once the game has begun.
// The game tells its state in window.storyState and takes commands from window.__storyCmds. See README.md.
import { makeGuide } from './guide.js'
import { makeScreen } from './screen.js'
import { makeTube } from './tube.js'
import { makeMusic } from './apps/music.js'
import { makeTraveller } from './traveller.js'
import { h, icon, mark } from './ui.js'
import { load, say } from './words.js'

const beside = (path) => new URL(path, import.meta.url)
const read = async (path) => {
  const answer = await fetch(beside(path))
  if (!answer.ok) throw Error(path)
  return answer.json()
}

async function begin() {
  const [style] = await Promise.all([fetch(beside('layer.css')).then((answer) => answer.text()), load(beside('../words.json'))])
  // As text, because not every small server knows what a style sheet is.
  const sheet = new CSSStyleSheet()
  sheet.replaceSync(style)
  document.adoptedStyleSheets = [...document.adoptedStyleSheets, sheet]
  for (const [name, file, weight] of [['WL Inter', 'inter-latin-wght-normal', '100 900'], ['WL Barlow', 'barlow-latin-700-normal', '700']]) {
    const face = new FontFace(name, `url("${beside(`fonts/${file}.woff2`)}")`, { weight })
    document.fonts.add(face)
    face.load().catch(() => {})
  }

  const canvas = document.querySelector('canvas')
  const root = h('div', { id: 'wl', 'data-theme': 'day' })
  document.body.append(root)

  // Several things may want the keys or a quieter game at the same time. The game hears of the first and the last.
  const counted = (command) => {
    const reasons = new Set()
    return (reason, on) => {
      const before = reasons.size > 0
      if (on) reasons.add(reason)
      else reasons.delete(reason)
      if (reasons.size > 0 !== before) layer.send(`${command}:${before ? 0 : 1}`)
    }
  }
  let atlas
  const layer = {
    root,
    now: window.storyState ?? {},
    send: (command) => (window.__storyCmds ??= []).push(command),
    toGame() {
      if (root.contains(document.activeElement)) document.activeElement.blur()
      canvas?.focus({ preventScroll: true })
    },
    route: () => (atlas ??= read('data/route.json').catch(() => null)),
    /** Is there something that a card should not push aside? */
    busy: () => layer.screen.isOpen() || typing(document.activeElement),
    arrange,
  }
  layer.hold = counted('focus')
  layer.duck = counted('music:duck')
  layer.tube = makeTube(layer)
  layer.radio = makeMusic(layer)
  layer.guide = makeGuide(layer)
  layer.screen = makeScreen(layer)
  layer.traveller = makeTraveller(layer)
  const { guide, screen, traveller, tube, radio } = layer

  const tab = (id, sign, words, key, act) => h('button', { class: 'wl-tab', 'data-tab': id, title: `${words} (${key})`, 'aria-label': words, onclick: act }, icon(sign), h('span', { text: words }))
  const tabs = {
    screen: tab('screen', 'car', say('hud.tabs.screen'), 'X', () => screen.open()),
    guide: tab('guide', 'guide', say('hud.tabs.guide'), ';', () => guide.open()),
    video: tab('video', 'play', say('screen.apps.video'), '`', () => tube.small(false)),
  }
  root.append(
    h('nav', { class: 'wl-tabs wl-tabs-left', 'aria-label': say('hud.tabs.screen') }, tabs.screen, tabs.video),
    h('nav', { class: 'wl-tabs wl-tabs-right', 'aria-label': say('guide.tab') }, tabs.guide),
  )

  let hidden = false
  let shy = false
  let choosing = false
  const told = { reading: false, screen: false }
  function arrange() {
    tabs.screen.hidden = screen.isOpen()
    tabs.guide.hidden = guide.isOpen()
    tabs.video.hidden = tube.mode !== 'small'
    tabs.guide.classList.toggle('wl-news', !!guide.fresh())
    tabs.screen.classList.toggle('wl-sounds', radio.now() !== null)
    // The game has panels of its own at these places.
    for (const [name, part] of [['reading', guide], ['screen', screen]]) if (told[name] !== part.isOpen()) layer.send(`${name}:${(told[name] = part.isOpen()) ? 1 : 0}`)
    const both = guide.isOpen() && screen.isOpen()
    if (root.classList.contains('wl-both') !== both) {
      root.classList.toggle('wl-both', both)
      screen.settle()
    }
  }
  tube.changed.add(arrange)
  radio.changed.add(arrange)

  function look() {
    const s = (layer.now = window.storyState ?? {})
    // A film or a title has the picture to itself.
    const film = !!s.cardOpen
    if (film !== hidden) {
      hidden = film
      root.classList.toggle('wl-gone', film)
      if (film) {
        screen.rest()
        guide.wait()
        if (root.contains(document.activeElement)) layer.toGame()
      }
      tube.rest(film)
      radio.rest(film)
    }
    if (!!s.wordsHidden !== shy) {
      shy = !!s.wordsHidden
      root.classList.toggle('wl-shy', shy)
    }
    if (typeof s.hour === 'number') mark(root, 'data-theme', s.hour < 6.5 || s.hour >= 18.5 ? 'night' : 'day')
    if (film) return
    if (traveller.tick(s) !== choosing) {
      choosing = !choosing
      root.classList.toggle('wl-choosing', choosing)
      if (choosing) {
        screen.close()
        guide.wait()
      }
    }
    if (choosing) return
    screen.tick(s)
    if (!s.changing) guide.tick(s, shy)
  }

  function typing(node) {
    return !!node && (node.isContentEditable || node.tagName === 'TEXTAREA' || node.tagName === 'SELECT' || (node.tagName === 'INPUT' && !['range', 'checkbox', 'button'].includes(node.type)))
  }

  const answered = new WeakMap()
  const down = new Set()
  /** True if the key was for the layer. Nothing else should use it then. */
  function key(event) {
    if (answered.has(event)) return answered.get(event)
    const took = decide(event)
    answered.set(event, took)
    return took
  }
  function decide(event) {
    const { code } = event
    if (event.type === 'keyup') {
      // Whoever had the press gets the release, or a wheel would stay turned.
      return down.delete(code)
    }
    if (event.type !== 'keydown' || event.isComposing || event.ctrlKey || event.metaKey || event.altKey) return false
    if (event.repeat && !down.has(code)) return false
    if (typing(event.target)) {
      if (code !== 'Escape' || !root.contains(event.target)) return false
      layer.toGame()
      return take(code)
    }
    if (hidden) return false
    if (choosing) return traveller.key(event) && take(code)
    if (screen.key(event)) return take(code)
    const act = {
      KeyX: () => (screen.isOpen() ? screen.close() : screen.open()),
      Semicolon: () => (guide.isOpen() ? guide.close() : guide.open()),
      Backquote: tube.film && (() => tube.toggleSmall()),
      KeyO: tube.film && (() => tube.toggleFloat()),
      Escape: guide.isOpen() && guide.byHand() ? () => guide.close() : screen.isOpen() && (() => (screen.large() ? screen.resize(false) : screen.close())),
      // From the game into the layer. Inside, Tab goes on as it does in any page.
      Tab: !root.contains(document.activeElement) && !event.shiftKey && (screen.isOpen() ? () => screen.enter() : guide.isOpen() && (() => guide.enter())),
    }[code]
    if (!act) return false
    if (!event.repeat) act()
    return take(code)
  }
  function take(code) {
    down.add(code)
    return true
  }
  const onKey = (event) => {
    if (!key(event)) return
    event.preventDefault()
    event.stopImmediatePropagation()
  }
  addEventListener('keydown', onKey, true)
  addEventListener('keyup', onKey, true)
  addEventListener('blur', () => down.clear())

  // What is typed or pressed in the layer is not for the game.
  for (const kind of ['keydown', 'keyup', 'keypress', 'wheel', 'contextmenu', 'pointerdown', 'mousedown', 'mouseup', 'touchstart', 'touchmove', 'touchend', 'click']) {
    root.addEventListener(kind, (event) => event.stopPropagation(), { passive: true })
  }
  root.addEventListener('focusin', (event) => layer.hold('field', typing(event.target)))
  root.addEventListener('focusout', () => layer.hold('field', false))
  // After a press with the pointer the keys drive again.
  root.addEventListener('click', (event) => {
    if (!choosing && event.detail && !typing(document.activeElement) && !document.activeElement?.closest('.wl-table')) layer.toGame()
  })

  window.wanderlustScreen = {
    open: (app) => screen.open(app),
    close: () => screen.close(),
    toggle: () => (screen.isOpen() ? screen.close() : screen.open()),
    isOpen: () => screen.isOpen(),
    guide: (id) => guide.open(id),
    key,
  }

  arrange()
  look()
  setInterval(look, 250)
  // The places are wanted soon, but not before the game has had its first quiet moment.
  const quietly = window.requestIdleCallback ?? ((fn) => setTimeout(fn, 400))
  quietly(async () => guide.fill(await read('data/places.json').catch(() => [])), { timeout: 4000 })
}

if (!window.wanderlustScreen) begin().catch((error) => console.warn('The screen is not there:', error))
