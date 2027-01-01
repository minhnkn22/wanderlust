// The YouTube player. One frame for its whole life: to move an iframe to another parent would begin the film again,
// so it is laid over its place in the screen ("dock"), floats over the drive ("float") or waits behind a tab ("small").
import { clamp, h, icon, keep, mark, number, press, put } from './ui.js'
import { say } from './words.js'

const HOST = 'https://www.youtube-nocookie.com'
export const BAR = 44
const EDGE = 10
// YouTube asks for at least 200 by 200.
const LEAST = 356

/** What a pasted address means: { id } for a film, { list } for a playlist, null for anything else. */
export function address(text) {
  let url
  text = text.trim()
  if (/^[\w-]{11}$/.test(text) && /[\d_A-Z-]/.test(text)) return { id: text }
  try {
    url = new URL(/^https?:/i.test(text) ? text : 'https://' + text)
  } catch {
    return null
  }
  const domain = url.hostname.toLowerCase().replace(/^(www\.|m\.|music\.)/, '')
  if (!['youtu.be', 'youtube.com', 'youtube-nocookie.com'].includes(domain)) return null
  const id = domain === 'youtu.be' ? url.pathname.split('/')[1] : url.searchParams.get('v') || url.pathname.match(/^\/(?:shorts|live|embed)\/([\w-]+)/)?.[1]
  if (id && /^[\w-]{11}$/.test(id)) return { id }
  const list = url.searchParams.get('list')
  return list && /^[\w-]{10,100}$/.test(list) ? { list } : null
}

export const page = (film) => 'https://www.youtube.com/' + (film.id ? 'watch?v=' + film.id : 'playlist?list=' + film.list)

/** The nearest frame to the one wished for that lies in the window as a whole. Its picture is 16 to 9. */
export function fit({ x, y, w }, wide, high) {
  const most = Math.max(160, Math.min(wide - EDGE * 2, ((high - EDGE * 2 - BAR) * 16) / 9))
  w = clamp(w, Math.min(LEAST, most), most)
  const tall = (w * 9) / 16 + BAR
  return { x: clamp(x, EDGE, Math.max(EDGE, wide - EDGE - w)), y: clamp(y, EDGE, Math.max(EDGE, high - EDGE - tall)), w, h: tall }
}

// Kept as shares of the free room, so that it finds its corner again in a window of another size.
const placed = keep('video', (v) => ({ w: number(v?.w, 160, 8000, 480), x: number(v?.x, 0, 1, 0.97), y: number(v?.y, 0, 1, 0.3) }))

export function makeTube(layer) {
  let frame, film, mode, slot, heard, silence, left
  let at = { x: 0, y: 0, w: 480, h: 314 }
  let playing = false
  let wanted = false
  let rested = false
  const queue = []
  const changed = new Set()
  const tell = () => changed.forEach((fn) => fn())

  const title = h('span', { class: 'wl-tube-title' })
  const note = h('div', { class: 'wl-tube-note', hidden: true }, h('p'), h('a', { target: '_blank', rel: 'noopener noreferrer', class: 'wl-press wl-main' }))
  const dock = press('dock', say('screen.video.dock'), () => (mode === 'dock' ? float() : goHome()), { quiet: true })
  const bar = h(
    'div',
    { class: 'wl-tube-bar', title: say('video.move') },
    title,
    dock,
    press('small', say('screen.video.small'), () => small(true), { quiet: true, class: 'wl-tube-small' }),
    press('close', say('screen.video.close'), () => close(), { quiet: true, class: 'wl-tube-close' }),
  )
  const stage = h('div', { class: 'wl-tube-stage' })
  const corners = ['left', 'right'].map((side) => h('button', { class: 'wl-tube-corner wl-' + side, 'aria-label': say('video.size'), title: say('video.size') }))
  const box = h('section', { class: 'wl-tube', 'aria-label': say('screen.apps.video'), hidden: true }, bar, stage, note, ...corners)
  // A press on the film gives its player the keys. When the pointer goes back to the road, so do they.
  box.addEventListener('pointerleave', () => { if (frame && document.activeElement === frame) layer.toGame() })

  const seen = () => !!slot?.parentElement?.offsetParent
  const room = () => [innerWidth, innerHeight]

  function lay() {
    if (!film || mode === 'small') return
    if (mode === 'dock') {
      const r = slot.getBoundingClientRect()
      at = { x: r.left, y: r.top, w: r.width, h: r.height }
    } else at = fit(at, ...room())
    box.style.transform = `translate(${at.x}px, ${at.y}px)`
    box.style.width = at.w + 'px'
    box.style.height = at.h + 'px'
  }

  function recall() {
    const [wide, high] = room()
    const share = placed.get()
    const size = fit({ x: 0, y: 0, w: share.w }, wide, high)
    at = fit({ x: EDGE + (wide - EDGE * 2 - size.w) * share.x, y: EDGE + (high - EDGE * 2 - size.h) * share.y, w: size.w }, wide, high)
  }

  function remember() {
    const [wide, high] = room()
    const share = (spot, free) => (free > 1 ? clamp((spot - EDGE) / free, 0, 1) : 0)
    placed.set({ w: at.w, x: share(at.x, wide - EDGE * 2 - at.w), y: share(at.y, high - EDGE * 2 - at.h) })
  }

  function be(next) {
    if (!film) return
    const before = mode
    mode = next
    if (next === 'float' && before !== 'float') recall()
    mark(box, 'data-mode', next)
    dock.setAttribute('aria-label', say(next === 'dock' ? 'screen.video.float' : 'screen.video.dock'))
    dock.title = dock.getAttribute('aria-label')
    dock.querySelector('.wl-icon').replaceWith(icon(next === 'dock' ? 'float' : 'dock'))
    // The place for the picture is made by whoever hears of it.
    tell()
    lay()
  }
  function float() {
    wanted = true
    be('float')
  }
  const small = (on) => {
    if (on) left = mode === 'small' ? left : mode
    be(on ? 'small' : left === 'dock' && seen() ? 'dock' : 'float')
  }
  // Back to its place in the screen, which opens for it.
  function goHome() {
    wanted = false
    layer.screen.open('video')
    be('dock')
  }

  // The player answers on its own channel. Only what it is known to say is used.
  const ask = (func, ...args) => frame?.contentWindow?.postMessage(JSON.stringify({ event: 'command', func, args, id: 'wl', channel: 'widget' }), HOST)
  function onMessage(event) {
    if (!frame || event.source !== frame.contentWindow || event.origin !== HOST || typeof event.data !== 'string') return
    let told
    try {
      told = JSON.parse(event.data)
    } catch {
      return
    }
    if (!heard) {
      heard = true
      clearTimeout(silence)
      ask('addEventListener', 'onStateChange')
      ask('addEventListener', 'onError')
    }
    const info = told.info
    if (told.event === 'onError') {
      // 5 is the player's own: it gave up in the middle of a film. It goes on from there, unless it came no further than the last time.
      if (info === 5 && film.id && film.at > (film.from ?? 0) + 5) play({ ...film, from: film.at })
      else trouble(say('screen.video.blocked'))
    }
    else if (told.event === 'onStateChange') onState(info)
    else if (info && typeof info === 'object') {
      if (typeof info.videoData?.title === 'string' && info.videoData.title) {
        film.title = info.videoData.title.slice(0, 200)
        put(title, film.title)
      }
      if (typeof info.currentTime === 'number') film.at = info.currentTime
      if (typeof info.playerState === 'number') onState(info.playerState)
    }
  }
  function onState(state) {
    const now = state === 1 || state === 3
    if (now) film.over = false
    if (now !== playing) {
      if (now) layer.radio?.hush()
      playing = now
      layer.duck('video', now)
      tell()
    }
    if (state === 0 && film && !film.over) {
      film.over = true
      if (queue.length) play(queue.shift())
    }
  }

  function trouble(words) {
    note.hidden = false
    put(note.firstChild, words)
    note.lastChild.href = page(film)
    note.lastChild.replaceChildren(icon('out'), h('span', { text: say('video.watch') }))
    layer.duck('video', false)
    playing = false
    tell()
  }

  function greet() {
    heard = false
    clearTimeout(silence)
    const from = frame
    let tries = 0
    const hello = () => {
      if (frame !== from || heard) return
      from.contentWindow?.postMessage(JSON.stringify({ event: 'listening', id: 'wl', channel: 'widget' }), HOST)
      if (++tries < 40) setTimeout(hello, 300)
    }
    hello()
    silence = setTimeout(() => frame === from && !heard && trouble(say('screen.video.offline')), 15000)
  }

  /** Nothing is fetched from YouTube's player before this is called, and only a press of the player's calls it. */
  function play(next) {
    if (!navigator.onLine) return say('screen.video.offline')
    film = { ...next }
    note.hidden = true
    put(title, film.title || 'YouTube')
    frame?.remove()
    const ask = new URLSearchParams({ autoplay: 1, playsinline: 1, rel: 0, enablejsapi: 1, origin: location.origin })
    if (film.list) ask.set('list', film.list)
    if (film.from) ask.set('start', Math.floor(film.from))
    frame = h('iframe', {
      src: `${HOST}/embed/${film.id || 'videoseries'}?${ask}`,
      title: film.title || 'YouTube',
      allow: 'autoplay; encrypted-media; picture-in-picture; fullscreen',
      allowfullscreen: true,
      referrerpolicy: 'strict-origin-when-cross-origin',
    })
    frame.addEventListener('load', greet, { once: true })
    stage.append(frame)
    box.hidden = false
    if (mode) be(mode === 'small' ? 'small' : mode)
    else be(seen() ? 'dock' : 'float')
    return ''
  }

  function close() {
    clearTimeout(silence)
    frame?.remove()
    frame = film = mode = null
    queue.length = 0
    playing = wanted = false
    box.hidden = true
    layer.duck('video', false)
    tell()
    layer.toGame()
  }

  // Drag by the bar, and by the arrow keys when a corner has them.
  function grab(handle, move) {
    handle.addEventListener('pointerdown', (event) => {
      if (mode !== 'float' || event.button || event.target.closest('.wl-press')) return
      event.preventDefault()
      handle.setPointerCapture(event.pointerId)
      box.classList.add('wl-held')
      const from = { px: event.clientX, py: event.clientY, ...at }
      const step = (e) => {
        at = move(from, e.clientX - from.px, e.clientY - from.py)
        lay()
      }
      const end = () => {
        box.classList.remove('wl-held')
        handle.removeEventListener('pointermove', step)
        remember()
      }
      handle.addEventListener('pointermove', step)
      handle.addEventListener('lostpointercapture', end, { once: true })
    })
  }
  const size = (right) => (from, dx, dy) => {
    // The corner follows the pointer along the picture's diagonal. The opposite side stays where it is.
    const grown = ((right ? dx : -dx) + (dy * 16) / 9) / 2
    const [wide, high] = room()
    const most = Math.min(right ? wide - EDGE - from.x : from.x + from.w - EDGE, ((high - EDGE - from.y - BAR) * 16) / 9)
    const w = clamp(from.w + grown, Math.min(LEAST, most), most)
    return { x: right ? from.x : from.x + from.w - w, y: from.y, w }
  }
  grab(bar, (from, dx, dy) => ({ x: from.x + dx, y: from.y + dy, w: from.w }))
  corners.forEach((corner, i) => {
    grab(corner, size(i === 1))
    corner.addEventListener('keydown', (event) => {
      const way = { ArrowLeft: [-1, 0], ArrowRight: [1, 0], ArrowUp: [0, -1], ArrowDown: [0, 1] }[event.key]
      if (!way || mode !== 'float') return
      event.preventDefault()
      // Arrows move the frame, and with Shift they change its size.
      if (event.shiftKey) at = size(i === 1)({ ...at }, way[0] * 32 * (i ? 1 : -1), way[1] * 18)
      else at = { ...at, x: at.x + way[0] * 24, y: at.y + way[1] * 24 }
      lay()
      remember()
    })
  })
  bar.addEventListener('dblclick', (event) => !event.target.closest('.wl-press') && mode === 'float' && goHome())
  addEventListener('message', onMessage)
  addEventListener('resize', () => {
    if (mode === 'float') recall()
    lay()
  })

  layer.root.append(box)
  return {
    queue,
    changed,
    play,
    close,
    float,
    small,
    lay,
    get film() {
      return film
    },
    get mode() {
      return mode
    },
    get playing() {
      return playing
    },
    setSlot: (node) => (slot = node),
    add(next) {
      queue.push(next)
      tell()
    },
    pause: () => ask('pauseVideo'),
    /** Silent while the game shows a film, and on again afterwards if it was on. */
    rest(on) {
      if (on && playing) {
        rested = true
        ask('pauseVideo')
      } else if (!on && rested) {
        rested = false
        ask('playVideo')
      }
    },
    next: () => queue.length && play(queue.shift()),
    /** The place in the screen has come or gone. */
    home(there) {
      if (!film) return
      // Who has floated it on purpose keeps it there.
      if (there && mode === 'float' && !wanted) be('dock')
      else if (!there && mode === 'dock') be('float')
    },
    toggleFloat() {
      if (!film) return
      if (mode === 'dock') float()
      else goHome()
    },
    toggleSmall: () => film && small(mode !== 'small'),
  }
}
