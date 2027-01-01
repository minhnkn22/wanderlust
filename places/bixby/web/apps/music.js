// Three stations that the browser plays itself. The game has no music of its own.
import { h, icon, keep, mark, number, press, put, swap } from '../ui.js'
import { list as rows, say } from '../words.js'
import { makeRadio } from '../radio.js'

const liked = keep('music', (v) => ({ station: number(v?.station, 0, 2, 0) | 0, volume: number(v?.volume, 0, 1, 0.6) }))
const pictures = [
  // Fog between hills, a road to the evening sun, a city after dark.
  '<rect width="120" height="80" fill="#b9cbd2"/><circle cx="84" cy="24" r="10" fill="#f6efe0"/><path d="M0 46q20-22 42-6t36-4 42 8v36H0z" fill="#7f9aa3"/><path d="M0 58q26-14 54-4t66-6v32H0z" fill="#4f6f78"/><path d="M-4 52h86M30 60h94M-4 44h50" stroke="#e9f0f1" stroke-width="5" stroke-linecap="round" opacity=".75"/>',
  '<rect width="120" height="80" fill="#f6a65f"/><rect width="120" height="22" fill="#ec7f63"/><circle cx="60" cy="44" r="17" fill="#ffe2a1"/><path d="M0 46h120v34H0z" fill="#31506b"/><path d="M57 46h6l26 34H31z" fill="#1c2c3c"/><path d="M60 49v4m0 5v6m0 6v8" stroke="#ffd75f" stroke-width="2"/><path d="M0 46l22-9 16 9zM120 46l-26-14-18 14z" fill="#22394e"/>',
  '<rect width="120" height="80" fill="#1b2347"/><circle cx="92" cy="18" r="8" fill="#f3ead2"/><circle cx="96" cy="16" r="8" fill="#1b2347"/><path d="M0 80V52h14V40h12v16h12V30h14v22h10V44h16V26h6v-8h2v8h6v26h12V42h16v38z" fill="#0c1128"/><path d="M18 46h3m-3 7h3m19-16h3m3 8h3m-9 7h3m28-18h3m4 8h3m-9 9h3m31 0h3m-3 9h3M5 59h3m58-7h3m-3 9h3" stroke="#ffcf7a" stroke-width="3"/>',
]

/** What plays, for the whole layer. It lives on when the screen is closed. */
export function makeMusic(layer) {
  const radio = makeRadio()
  let now = null
  const changed = new Set()
  const tell = () => changed.forEach((fn) => fn())
  radio.volume(liked.get().volume)
  const music = {
    changed,
    now: () => now,
    last: () => liked.get().station,
    volume: () => liked.get().volume,
    play(which) {
      layer.tube.pause()
      now = which
      liked.set({ ...liked.get(), station: which })
      radio.play(which)
      layer.duck('music', true)
      tell()
    },
    hush() {
      if (now === null) return
      now = null
      radio.stop()
      layer.duck('music', false)
      tell()
    },
    rest: (on) => radio.volume(on ? 0 : liked.get().volume),
    loud(value) {
      liked.set({ ...liked.get(), volume: value })
      radio.volume(value)
    },
  }
  return music
}

export function music(pane, layer) {
  const { radio } = layer
  const stations = rows('screen.music.stations')
  const art = h('div', { class: 'wl-art' })
  const title = h('b', { class: 'wl-now-title' })
  const line = h('p', { class: 'wl-quiet' })
  const play = press('play', say('music.play'), () => (radio.now() === null ? radio.play(radio.last()) : radio.hush()), { quiet: true, class: 'wl-round wl-main' })
  const volume = h('input', { type: 'range', class: 'wl-range', min: 0, max: 100, step: 1, 'aria-label': say('music.volume') })
  volume.value = radio.volume() * 100
  const loud = () => {
    radio.loud(volume.value / 100)
    volume.style.setProperty('--at', volume.value / 100)
  }
  volume.addEventListener('input', loud)
  volume.style.setProperty('--at', radio.volume())
  const waves = () => h('span', { class: 'wl-waves', 'aria-hidden': 'true' }, h('i'), h('i'), h('i'), h('i'))
  const buttons = stations.map((station, i) =>
    h('button', { class: 'wl-station', 'data-station': i, onclick: () => (radio.now() === i ? radio.hush() : radio.play(i)) }, picture(i), h('span', {}, h('b', { text: station.name }), h('small', { text: station.line })), waves()),
  )
  const off = h('button', { class: 'wl-press wl-off', onclick: () => radio.hush(), text: say('screen.music.off') })
  pane.append(
    h('div', { class: 'wl-now' }, art, title, line, h('div', { class: 'wl-now-row' }, play, icon('sound'), volume)),
    h('div', { class: 'wl-stations wl-scroll' }, ...buttons, off, h('p', { class: 'wl-quiet', text: say('music.made') })),
  )
  function picture(i) {
    const holder = h('i', { class: 'wl-picture' })
    holder.innerHTML = `<svg viewBox="0 0 120 80" preserveAspectRatio="xMidYMid slice" aria-hidden="true">${pictures[i]}</svg>`
    return holder
  }
  function draw() {
    const now = radio.now()
    const which = now ?? radio.last()
    if (art.dataset.which !== String(which)) {
      art.dataset.which = which
      art.replaceChildren(picture(which))
    }
    put(title, stations[which]?.name ?? '')
    put(line, stations[which]?.line ?? '')
    swap(play, now === null ? 'play' : 'pause')
    play.title = say(now === null ? 'music.play' : 'music.pause')
    play.setAttribute('aria-label', play.title)
    pane.classList.toggle('wl-playing', now !== null)
    buttons.forEach((button, i) => mark(button, 'aria-pressed', i === now))
    mark(off, 'aria-pressed', now === null)
  }
  radio.changed.add(draw)
  draw()
  return {}
}
