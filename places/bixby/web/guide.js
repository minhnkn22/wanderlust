// The trip guide: a card about the real place that one has just come to, and a list of all of them.
import { away, h, icon, keep, mark, press, put, swap } from './ui.js'
import { say } from './words.js'

// So long a card stays that came by itself.
const STAYS = 15000
const AFTER = 5000
const known = (v) => (Array.isArray(v) ? [...new Set(v.filter((id) => typeof id === 'string' && /^[\w-]{1,40}$/.test(id)))].slice(0, 400) : [])
const memory = keep('guide', (v) => ({ seen: known(v?.seen), quiet: v?.quiet === true, stamps: Number.isInteger(v?.stamps) ? v.stamps : 0 }))

/** Metres between two points that are close together. */
export function apart(lat, lon, place) {
  const north = (place.lat - lat) * 110950
  const east = (place.lon - lon) * 111320 * Math.cos((lat * Math.PI) / 180)
  return Math.hypot(north, east)
}

/** The place that one is at: of all whose circle one stands in, the one whose middle is nearest for its size. */
export function arrived(places, lat, lon) {
  let best = null
  let least = 1
  for (const place of places) {
    const share = apart(lat, lon, place) / place.radius_m
    if (share < least) {
      least = share
      best = place
    }
  }
  return best
}

export function makeGuide(layer) {
  let places = []
  let asked
  let now = null
  let open = false
  let byHand = false
  let listing = false
  let here = null
  let fresh = null
  let timer = 0
  let over = false
  let leaving

  const photo = h('figure', { class: 'wl-photo' })
  const kicker = h('small', { class: 'wl-where' })
  const title = h('h2', { class: 'wl-title' })
  const story = h('p', { class: 'wl-story' })
  const links = h('div', { class: 'wl-links' })
  const credit = h('p', { class: 'wl-credit' })
  const real = h('p', { class: 'wl-credit' }, h('span', { text: say('guide.real') }))
  const voice = press('voice', say('guide.read'), () => speak(), { class: 'wl-voice' })
  voice.hidden = !('speechSynthesis' in window)
  const time = h('i', { class: 'wl-time' })
  const card = h('article', { class: 'wl-story-card wl-scroll' }, photo, h('div', { class: 'wl-story-text' }, credit, kicker, title, story, h('div', { class: 'wl-story-row' }, voice, links), real))
  const all = h('div', { class: 'wl-places wl-scroll', hidden: true })
  const quiet = h('input', { type: 'checkbox', onchange: () => memory.set({ ...memory.get(), quiet: quiet.checked }) })
  quiet.checked = memory.get().quiet
  const head = h('b', { text: say('guide.tab') })
  const more = press('list', say('guide.all'), () => list(!listing), { class: 'wl-all' })
  const box = h(
    'section',
    { class: 'wl-guide', 'aria-label': say('guide.tab'), hidden: true },
    h('header', { class: 'wl-guide-head' }, head, more, press('small', say('screen.video.small'), () => close(), { quiet: true, class: 'wl-guide-away' })),
    card,
    all,
    h('label', { class: 'wl-check' }, quiet, h('span', { text: say('guide.quiet') })),
    time,
  )
  layer.root.append(box)

  function show(place) {
    hush()
    now = place
    card.scrollTop = 0
    put(kicker, place.where)
    put(title, place.title)
    put(story, place.story)
    photo.replaceChildren()
    credit.replaceChildren()
    photo.hidden = !place.photo
    credit.hidden = !place.photo
    if (place.photo) {
      const { file, w, h: tall, author, license, licenseUrl, page } = place.photo
      const img = h('img', { alt: place.title, width: w, height: tall, decoding: 'async' })
      img.addEventListener('error', () => img.replaceWith(h('figcaption', { text: say('guide.offline') })))
      img.src = new URL(file, import.meta.url)
      photo.append(img)
      credit.append(`${say('guide.photo')} `, away(page, author), ' · ', licenseUrl ? away(licenseUrl, license) : license)
    }
    links.replaceChildren(...place.links.map(([name, url], i) => h('a', { class: 'wl-link', href: url, target: '_blank', rel: 'noopener noreferrer', title: new URL(url).hostname }, i ? name : say('guide.more'), icon('out'))))
    seen(place.id)
  }

  function seen(id) {
    const book = memory.get()
    if (!book.seen.includes(id)) memory.set({ ...book, seen: [...book.seen, id] })
  }

  function list(on) {
    listing = on
    stay()
    if (on && !all.childElementCount) {
      all.append(
        ...places.map((place) =>
          h(
            'button',
            { class: 'wl-place', 'data-place': place.id, onclick: () => (show(place), list(false)) },
            h('i', { class: 'wl-thumb' }, place.photo ? h('img', { src: new URL(place.photo.file, import.meta.url), alt: '', loading: 'lazy', decoding: 'async' }) : icon('guide')),
            h('span', {}, h('b', { text: place.title }), h('small', { text: place.where })),
            h('em'),
          ),
        ),
      )
    }
    if (on) {
      const book = memory.get().seen
      for (const row of all.children) {
        put(row.lastChild, row.dataset.place === here?.id ? say('guide.nearby') : book.includes(row.dataset.place) ? say('guide.seen') : '')
        mark(row, 'aria-current', row.dataset.place === here?.id)
      }
    }
    all.hidden = !on
    card.hidden = on || !now
    put(head, say(on ? 'guide.all' : here && now === here ? 'guide.nearby' : 'guide.tab'))
    const back = on && now
    more.hidden = on && !now
    swap(more, back ? 'back' : 'list')
    put(more.lastChild, say(back ? 'guide.back' : 'guide.all'))
    mark(more, 'aria-label', more.lastChild.textContent)
    if (on) all.querySelector('[aria-current=true]')?.scrollIntoView({ block: 'center' })
  }

  // A card that came by itself goes by itself, unless somebody is reading.
  function leaveIn(ms) {
    clearTimeout(timer)
    box.classList.remove('wl-timed')
    if (byHand || over || !open || speaking) return
    time.style.animationDuration = ms + 'ms'
    void time.offsetWidth
    box.classList.add('wl-timed')
    timer = setTimeout(close, ms)
  }
  function stay() {
    byHand = true
    clearTimeout(timer)
    box.classList.remove('wl-timed')
  }
  box.addEventListener('pointerenter', () => {
    over = true
    clearTimeout(timer)
    box.classList.remove('wl-timed')
  })
  box.addEventListener('pointerleave', () => {
    over = false
    leaveIn(AFTER)
  })
  box.addEventListener('pointerdown', stay)
  box.addEventListener('focusin', stay)

  function appear(hand) {
    clearTimeout(leaving)
    byHand = hand
    open = true
    over = false
    fresh = null
    box.hidden = false
    box.classList.remove('wl-leaves')
    layer.arrange()
  }
  function close() {
    if (!open) return
    open = false
    hush()
    clearTimeout(timer)
    box.classList.add('wl-leaves')
    leaving = setTimeout(() => {
      box.hidden = true
      photo.replaceChildren()
      now = null
    }, 220)
    layer.arrange()
    if (box.contains(document.activeElement) || byHand) layer.toGame()
  }

  // A film begins over a card that nobody has asked for: it comes again afterwards.
  function wait() {
    if (!open || byHand) return
    const book = memory.get()
    memory.set({ ...book, seen: book.seen.filter((id) => id !== now?.id) })
    close()
  }

  function openIt(id) {
    asked = id
    document.exitPointerLock?.()
    const place = places.find((one) => one.id === id) ?? (id ? forStop(id) : fresh ?? here)
    appear(true)
    if (place) show(place)
    else if (!now) now = null
    list(!place)
  }

  // A voice of the machine itself. One that asks a server would tell it what is read.
  let speaking = false
  function hush() {
    if (!speaking) return
    speaking = false
    speechSynthesis.cancel()
    layer.duck('voice', false)
    tellVoice()
  }
  function tellVoice() {
    put(voice.lastChild, say(speaking ? 'guide.stop' : 'guide.read'))
    mark(voice, 'aria-label', voice.lastChild.textContent)
    swap(voice, speaking ? 'pause' : 'voice')
  }
  function speak() {
    if (speaking) return hush()
    const voices = speechSynthesis.getVoices().filter((one) => one.localService && one.lang.startsWith('en'))
    const words = new SpeechSynthesisUtterance(`${now.title}. ${now.story}`)
    words.lang = 'en-US'
    words.voice = voices.find((one) => /samantha|ava|allison|google us/i.test(one.name)) ?? voices[0] ?? null
    words.rate = 0.96
    words.onend = words.onerror = () => speaking && hush()
    speaking = true
    layer.duck('voice', true)
    tellVoice()
    speechSynthesis.cancel()
    speechSynthesis.speak(words)
  }

  const forStop = (id) => places.find((place) => place.stop?.includes(id))

  function tick(s, shy) {
    if (!places.length || typeof s.lat !== 'number' || typeof s.lon !== 'number') return
    // A journey that begins again meets its places again.
    if (Array.isArray(s.trip) && s.trip.length) {
      const stamps = s.trip.filter((stop) => stop.stamped).length
      const book = memory.get()
      if (stamps !== book.stamps) memory.set({ ...book, stamps, seen: stamps === 0 ? [] : book.seen })
    }
    const at = arrived(places, s.lat, s.lon)
    if (at !== here) here = at
    if (!here || shy || memory.get().quiet || memory.get().seen.includes(here.id)) return
    // Not while somebody is reading something else. It waits behind the tab then.
    if ((open && byHand) || layer.busy()) {
      if (fresh !== here) {
        fresh = here
        layer.arrange()
      }
      return
    }
    appear(false)
    show(here)
    list(false)
    byHand = false
    leaveIn(STAYS)
  }

  return {
    tick,
    open: openIt,
    openStop: openIt,
    close,
    wait,
    forStop,
    isOpen: () => open,
    byHand: () => byHand,
    fresh: () => fresh,
    enter: () => box.querySelector('button').focus(),
    nearest() {
      const { lat, lon } = layer.now
      return typeof lat === 'number' && places.length ? places.reduce((a, b) => (apart(lat, lon, a) < apart(lat, lon, b) ? a : b)) : null
    },
    box,
    fill(rows) {
      places = rows
      // It was opened before the book had come.
      if (open) openIt(asked)
    },
  }
}
