import { narrator } from './narrator'
import { compileStories, guideTracker } from './guidebook'
import photos from './builder/pacificPhotos.json'
import stories from './builder/pacificStories.json'
import { accountKey } from './profiles'
import './travelGuide.css'
const local = import.meta.glob('./assets/journey/*.webp', {
  eager: true,
  query: '?url&no-inline',
  import: 'default',
})
export const photoUrl = (id) =>
  photos[id].url || local['./assets/journey/' + id + '.webp']
const link = (url, text) =>
  '<a target="_blank" rel="noopener noreferrer" href="' +
  url +
  '">' +
  text +
  '</a>'
const icon = (d) =>
  '<svg width="19" height="19" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.8" aria-hidden="true"><path d="' +
  d +
  '"/></svg>'
const bookIcon = icon('M12 6Q8 3 2 5V19Q8 17 12 20Q16 17 22 19V5Q16 3 12 6V20')
const back = icon('M15 5l-7 7 7 7'),
  next = icon('M9 5l7 7-7 7')
export function rights(pic) {
  const cc = pic.license.match(/^CC (BY(?:-SA)?) ([0-9.]+)$/)
  const url = cc
    ? 'https://creativecommons.org/licenses/' +
      cc[1].toLowerCase() +
      '/' +
      cc[2] +
      '/'
    : pic.license === 'CC0'
      ? 'https://creativecommons.org/publicdomain/zero/1.0/'
      : null
  return (
    link(pic.file, pic.author) +
    ' · ' +
    (url ? link(url, pic.license) : pic.license)
  )
}
export function travelGuide(hud, places, { notes, navigate, quiet = false }) {
  const book = compileStories(stories, photos, places),
    key = accountKey('wanderlust.guide.v1')
  let saved = {}
  try {
    saved = JSON.parse(localStorage.getItem(key)) || {}
  } catch {}
  const tracker = guideTracker(
    book,
    new Set(
      book
        .filter(
          (row) => Array.isArray(saved.seen) && saved.seen.includes(row.id),
        )
        .map((row) => row.id),
    ),
  )
  let spoken = saved.spoken === true,
    auto = saved.auto ?? !quiet,
    active = book.find((row) => row.id === saved.last) || book[0],
    last = active,
    page = 0,
    mode = 'tab',
    manual = false,
    remaining = 0,
    clock = 0,
    pending = null
  function persist() {
    try {
      localStorage.setItem(
        key,
        JSON.stringify({
          seen: [...tracker.seen],
          auto,
          spoken,
          last: last.id,
        }),
      )
    } catch {}
  }
  const root = document.createElement('section')
  root.id = 'coastGuide'
  root.setAttribute('aria-label', 'Travel guide')
  root.hidden = true
  root.innerHTML =
    '<button data-do="expand" class="guideTab" title="Travel guide (semicolon)">' +
    bookIcon +
    '<span>Guide</span></button><div class="guideSheet"><div class="guideBar"><button data-do="index">' +
    bookIcon +
    ' Coast guide</button><button data-do="speak" title="Read stories aloud" aria-label="Read stories aloud">' +
    icon('M3 9h4l5-4v14l-5-4H3zM16 8q4 4 0 8M19 5q7 7 0 14') +
    '</button><button data-do="pin" title="Keep this page open" aria-label="Keep this page open">' +
    icon('M7 3h10l-2 2v6l3 3v1H6v-1l3-3V5zM12 15v6') +
    '</button><button data-do="close" title="Minimize" aria-label="Minimize guide">' +
    next +
    '</button></div><div class="guideContent"></div><div class="guideFoot"></div><div class="guideTimer"></div></div>'
  hud.appendChild(root)
  const find = (q) => root.querySelector(q),
    content = find('.guideContent'),
    foot = find('.guideFoot'),
    timer = find('.guideTimer')
  const action = (id, txt, label) =>
    '<button data-do="' +
    id +
    '" aria-label="' +
    label +
    '">' +
    txt +
    '</button>'
  const speaker = find('[data-do=speak]')
  const voice = narrator(
    window.speechSynthesis,
    window.SpeechSynthesisUtterance,
    () => {
      spoken = false
      speaker.title =
        'No voice available. Check your browser’s speech settings.'
      speaker.setAttribute('aria-pressed', 'false')
      speaker.textContent = 'No voice'
      persist()
    },
  )
  const speakerIcon = speaker.innerHTML
  function state() {
    speaker.setAttribute('aria-pressed', String(spoken))
    speaker.hidden = mode === 'index'
    root.dataset.mode = mode
    if (mode !== 'story') root.classList.remove('guideZoom')
    root.dataset.story = active.id
    find('[data-do=pin]').setAttribute('aria-pressed', String(manual))
    timer.hidden = manual
    find('.guideTab').setAttribute(
      'aria-label',
      'Open travel guide · ' + last.title,
    )
  }
  function picture() {
    const id = active.photos[page],
      pic = photos[id],
      n = active.photos.length
    const holder = find('.guidePhoto')
    const img = new Image()
    img.referrerPolicy = 'no-referrer'
    img.alt = pic.url
      ? 'Blueys Kitchen gallery'
      : decodeURIComponent(pic.file.split('File:').pop())
          .replaceAll('_', ' ')
          .replace(/\.jpe?g$/i, '')
    const credit = find('.guideCredit')
    credit.innerHTML = rights(pic)
    img.onerror = () => {
      if (!holder.contains(img)) return
      img.remove()
      holder.dataset.failed = 'true'
      root.classList.remove('guideZoom')
      credit.innerHTML = link(pic.file, 'View photos at ' + pic.author)
    }
    holder.dataset.failed = 'false'
    holder.innerHTML =
      '<span>Photo unavailable</span>' +
      action(
        'zoom',
        icon('M8 3H3v5m13-5h5v5M3 16v5h5m13-5v5h-5'),
        'Toggle full photo',
      ) +
      (n > 1
        ? '<div class="guidePager">' +
          action('prevPhoto', back, 'Previous photo') +
          (page + 1) +
          ' / ' +
          n +
          action('nextPhoto', next, 'Next photo') +
          '</div>'
        : '')
    holder.prepend(img)
    img.src = photoUrl(id)
  }
  function open(row, pin) {
    root.classList.remove('guideZoom')
    mode = 'story'
    active = row
    page = 0
    manual = pin
    remaining = 12
    state()
    content.innerHTML =
      '<div class="guidePhoto"></div><div class="guideText"><small>' +
      row.where +
      '</small><h2 aria-live="polite">' +
      row.title +
      '</h2><p>' +
      row.story +
      '</p>' +
      (row.feature
        ? '<div class="guideFeature"><strong>' +
          row.feature +
          '</strong><p>' +
          row.detail +
          '</p></div>'
        : '') +
      '<div class="guideLinks">' +
      link(row.source, 'Read more ↗') +
      (places.includes(row.anchor)
        ? action('directions', 'Directions', 'Set directions to ' + row.title)
        : '') +
      (row.references || [])
        .map(([label, url]) => link(url, label + ' ↗'))
        .join('') +
      '</div><div class="guideCredit"></div></div>'
    if (spoken) voice.speak(row)
    picture()
    content.scrollTop = 0
    foot.innerHTML =
      action(
        'list',
        tracker.seen.size + ' / ' + book.length + ' visited',
        'Browse all places',
      ) +
      action('previous', back, 'Previous place') +
      action('next', next, 'Next place')
  }
  function catalog() {
    voice.stop()
    mode = 'index'
    manual = true
    state()
    content.innerHTML =
      '<div class="guideList"><small>FROM SOUTH TO NORTH</small>' +
      book
        .map(
          (row, i) =>
            '<button data-do="entry" data-i="' +
            i +
            '"><span>' +
            String(i + 1).padStart(2, '0') +
            '</span>' +
            row.title +
            (tracker.seen.has(row.id) ? '<b aria-label="visited">✓</b>' : '') +
            '</button>',
        )
        .join('') +
      '</div>'
    foot.innerHTML =
      action('local', 'Nearby', 'Return to current stop') +
      action('notes', 'Roadbook', 'Open your roadbook') +
      action(
        'auto',
        'Auto-open ' + (auto ? 'on' : 'off'),
        'Toggle automatic stories',
      )
    content.scrollTop = Math.max(
      0,
      find('[data-i="' + book.indexOf(active) + '"]').offsetTop - 125,
    )
  }
  function close() {
    voice.stop()
    mode = 'tab'
    manual = false
    pending = null
    active = last
    state()
    root.querySelector(':focus')?.blur()
  }
  function toggle() {
    if (mode === 'tab') open(last, true)
    else close()
  }
  root.onclick = (e) => {
    const btn = e.target.closest('button')
    if (!btn) return
    const op = btn.dataset.do
    if (op === 'expand' || op === 'close') toggle()
    else if (op === 'speak') {
      speaker.innerHTML = speakerIcon
      speaker.title = 'Read stories aloud'
      spoken = !spoken
      if (spoken) voice.speak(active)
      else voice.stop()
      state()
      persist()
    } else if (op === 'zoom') {
      root.classList.toggle('guideZoom')
      manual = true
      state()
      content.scrollTop = 0
    } else if (op === 'notes') {
      close()
      notes()
    } else if (op === 'directions') {
      const dest = active.anchor
      close()
      navigate(dest)
    } else if (op === 'list' || op === 'index')
      mode === 'index' ? open(active, true) : catalog()
    else if (op === 'pin') {
      if (mode === 'index') open(active, true)
      else {
        manual = !manual
        remaining = 12
        state()
      }
    } else if (op === 'auto') {
      auto = !auto
      persist()
      catalog()
    } else if (op === 'entry') open(book[+btn.dataset.i], true)
    else if (op === 'local') open(last, true)
    else if (op === 'prevPhoto' || op === 'nextPhoto') {
      const n = active.photos.length
      page = (page + (op === 'prevPhoto' ? -1 : 1) + n) % n
      picture()
      remaining = 12
    } else if (op === 'previous' || op === 'next')
      open(
        book[
          (book.indexOf(active) + (op === 'previous' ? -1 : 1) + book.length) %
            book.length
        ],
        true,
      )
    if (e.detail) btn.blur()
  }
  state()
  return {
    toggle,
    suspend: () => voice.pause(true),
    update(area, p, now, blocked) {
      voice.pause(blocked)
      if (root.hidden !== blocked) root.hidden = blocked
      const dt = Math.min(0.35, Math.max(0, now - clock))
      clock = now
      const hit = tracker.update(area, p)
      if (hit) {
        if (hit.first || hit.row.rank >= 2 || mode === 'tab') last = hit.row
        if (hit.first) {
          pending = hit.row
          persist()
        }
        if (mode === 'tab') {
          active = last
          state()
        }
      }
      if (blocked) return
      const reading =
        mode !== 'tab' &&
        (root.matches(':hover') || root.contains(document.activeElement))
      // A transfer can leave the pointer over a card from the old district.
      // Respect pinned cards, but let the local welcome replace a stale one.
      if (pending && (!reading || pending.anchor.id !== active.anchor.id)) {
        if (auto && !manual) open(pending, false)
        pending = null
      }
      if (mode === 'story' && !manual) {
        if (!reading && !voice.busy) remaining -= dt
        timer.style.transform = 'scaleX(' + Math.max(0, remaining / 12) + ')'
        if (remaining <= 0) close()
      }
    },
  }
}
