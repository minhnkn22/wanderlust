// The opening film over the loading page. It is here before the engine, so this is a plain script without any imports.
// film.json, made by tools/film.py, tells the film's file, when each line comes and what the buttons say.
// The game is told "film:on" and "film:off" (or "film:seen" when it was a first morning) and stands still while the film runs.
;(() => {
  const asked = new URLSearchParams(location.search)
  if (asked.has('drive') || asked.has('nofilm')) return
  const SEEN = 'wanderlust.film'
  const beside = (name) => new URL('web/film/' + name, document.baseURI).href
  let seen = false
  try { seen = !!localStorage.getItem(SEEN) } catch { /* A page that may not remember shows the film again. */ }

  const style = document.createElement('style')
  style.textContent = `
#film { position: fixed; inset: 0; z-index: 90; background: #05060a center / cover no-repeat; color: #fff; font: 400 clamp(15px, 1.25vw, 22px) / 1.45 system-ui, sans-serif; transition: opacity 1.1s; cursor: default; user-select: none; -webkit-user-select: none }
#film.leaves { opacity: 0; pointer-events: none }
#film video { position: absolute; inset: 0; width: 100%; height: 100%; object-fit: cover; opacity: 0; transition: opacity .9s }
#film.runs video { opacity: 1 }
#film::after { content: ''; position: absolute; inset: 0; background: linear-gradient(0deg, #05060ac7, #05060a59 24%, transparent 48%); pointer-events: none }
#film h1 { position: absolute; z-index: 1; left: 0; right: 0; top: 36%; margin: 0; text-align: center; font: 600 clamp(44px, 7.4vw, 132px) / 1 system-ui, sans-serif; letter-spacing: -.02em; text-shadow: 0 .03em .3em #0007; opacity: 0; transition: opacity 1.4s }
#film h1.on { opacity: 1 }
#film p { position: absolute; z-index: 1; left: 50%; bottom: 17%; width: min(34em, 86vw); margin: 0; transform: translateX(-50%); text-align: center; text-wrap: balance; font-size: 1.5em; font-weight: 500; line-height: 1.32; text-shadow: 0 1px 2px #000a, 0 0 1.2em #000a; opacity: 0; transition: opacity .7s }
#film p.on { opacity: 1 }
#film .foot { position: absolute; z-index: 1; left: 2em; right: 2em; bottom: 1.6em; display: flex; align-items: center; gap: .7em }
#film .foot div { flex: 1; min-width: 0; color: #ffffffd1; font-variant-numeric: tabular-nums }
#film progress { display: block; width: min(15em, 60%); height: 4px; margin-top: .5em; appearance: none; border: 0; border-radius: 2px; overflow: hidden; background: #ffffff33 }
#film progress::-webkit-progress-bar { background: #ffffff33 }
#film progress::-webkit-progress-value { background: #ffd28a }
#film progress::-moz-progress-bar { background: #ffd28a }
#film button { font: inherit; font-weight: 600; color: #fff; min-height: 44px; padding: .5em 1.2em; border: 0; border-radius: 99em; background: #0b1520b8; cursor: pointer }
#film button:hover { background: #1c3044e0 }
#film button:focus-visible { outline: 3px solid #ffd28a; outline-offset: 3px }
#film button.main { background: #ffd28a; color: #241803 }
#film button.main:hover { background: #ffe0ab }
#film [hidden] { display: none }
@media (prefers-reduced-motion: reduce) { #film, #film * { transition: none } }
@media (max-width: 700px) { #film p { font-size: 1.2em; bottom: 24% } #film .foot { left: 1em; right: 1em; flex-wrap: wrap } #film .foot div { flex-basis: 100% } }`
  const make = (tag, props = {}, ...inside) => {
    const node = Object.assign(document.createElement(tag), props)
    node.append(...inside)
    return node
  }
  const video = make('video', { playsInline: true, preload: 'auto' })
  const name = make('h1', { textContent: 'Wanderlust' }), line = make('p'), told = make('span'), bar = make('progress', { max: 1, value: 0 }), load = make('div', {}, told, bar)
  const sound = make('button', { type: 'button', hidden: true }), again = make('button', { type: 'button', hidden: true }), go = make('button', { type: 'button', className: 'main', hidden: true })
  const film = make('section', { id: 'film' }, video, name, line, make('div', { className: 'foot' }, load, sound, again, go))
  film.setAttribute('aria-label', 'Wanderlust')
  line.setAttribute('aria-live', 'polite')
  film.style.backgroundImage = `url("${beside('poster.webp')}")`
  document.head.append(style)
  document.body.append(film)

  let words = null, over = false, runs = false, skipped = seen, told_game = ''
  const tell = (what) => { if (told_game !== what) (window.__storyCmds ??= []).push('film:' + (told_game = what)) }
  const ready = () => !!window.storyState?.ready
  // The page's own bar says how far it is, and its button that it cannot go on.
  const failed = () => !!document.getElementById('bar')?.hidden || document.getElementById('retry')?.hidden === false

  function leave() {
    if (over) return
    over = true
    clearInterval(beat)
    tell(seen ? 'off' : 'seen')
    try { localStorage.setItem(SEEN, '1') } catch { /* Then not. */ }
    film.classList.add('leaves')
    const fade = setInterval(() => { video.volume = Math.max(video.volume - 0.08, 0) }, 60)
    setTimeout(() => { clearInterval(fade); video.pause(); video.removeAttribute('src'); video.load(); film.remove(); style.remove() }, 1200)
    document.getElementById('canvas')?.focus()
  }
  function next() {
    if (over) return
    if (ready()) return leave()
    // Nothing to begin yet: the picture stays and the loading goes on.
    skipped = true
    runs = false
    video.pause()
    film.classList.remove('runs')
    look()
  }
  async function play() {
    runs = true
    skipped = false
    video.currentTime = 0
    film.classList.add('runs')
    tell('on')
    try { await video.play() } catch {
      // A page may not sound before somebody has touched it.
      video.muted = true
      await video.play().catch(next)
    }
    look()
  }

  function look() {
    if (over || !words) return
    // What the page itself has to say when it cannot go on is under here.
    if (failed()) { over = true; clearInterval(beat); video.pause(); film.remove(); return }
    const there = ready(), at = video.currentTime, ended = video.ended
    const shot = runs ? words.shots.findLast((one) => at >= one.at) : null
    // The name has the first seconds to itself.
    name.classList.toggle('on', !runs || (at > 0.8 && at < words.title_secs))
    const says = shot && at > Math.max(shot.at, words.title_secs) + 0.5 && (ended || at < shot.at + shot.secs - 0.6)
    if (says && line.textContent !== shot.text) line.textContent = shot.text
    line.classList.toggle('on', !!says)
    const part = there ? 1 : Number(document.getElementById('bar')?.getAttribute('aria-valuenow') ?? 0) / 100
    load.hidden = there
    bar.value = part
    told.textContent = words.loading.replace('%d', Math.round(part * 100)).replace('%%', '%')
    sound.hidden = !(runs && video.muted && !ended)
    again.hidden = !((skipped && !runs) || ended)
    go.hidden = !(there || (runs && !ended))
    go.textContent = there && (ended || !runs) ? words.start : words.skip
    go.classList.toggle('main', there)
    // Somebody who knows the film goes straight on.
    if (there && skipped && !runs) leave()
  }
  sound.onclick = () => { video.muted = false; look() }
  again.onclick = () => { play() }
  go.onclick = next
  const beat = setInterval(look, 100)

  // Keys and presses are for the film while it is there, not for the game below.
  const keys = (event) => {
    if (over || event.ctrlKey || event.metaKey || event.altKey) return
    event.stopImmediatePropagation()
    if (event.type !== 'keydown' || event.repeat) return
    const on = film.contains(document.activeElement) && document.activeElement.tagName === 'BUTTON'
    if (event.code === 'Escape' || (!on && ['Enter', 'Space'].includes(event.code))) { event.preventDefault(); next() }
  }
  addEventListener('keydown', keys, true)
  addEventListener('keyup', keys, true)
  for (const kind of ['pointerdown', 'mousedown', 'mouseup', 'touchstart', 'touchend', 'wheel', 'contextmenu']) film.addEventListener(kind, (event) => event.stopPropagation(), { passive: true })

  tell('on')
  fetch(beside('film.json')).then((answer) => answer.json()).then((got) => {
    words = got
    name.textContent = got.title
    sound.textContent = got.sound
    again.textContent = got.again
    video.src = beside(got.film)
    video.onerror = () => { if (runs) next() }
    if (!seen) play()
    look()
  }).catch((why) => {
    console.warn('No film:', why)
    tell('off')
    clearInterval(beat)
    over = true
    film.remove()
  })
  window.wanderlustFilm = { leave, next, state: () => ({ over, runs, at: video.currentTime, line: line.textContent, muted: video.muted }) }
})()
