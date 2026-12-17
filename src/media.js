import { el } from './hud'
import { music } from './sound'

const symbol = (d) =>
  '<svg aria-hidden="true" viewBox="0 0 24 24"><path fill="currentColor" stroke="none" d="' +
  d +
  '"/></svg>'
const play = symbol('M5 3Q5 1 7 2L21 11Q23 12 21 13L7 22Q5 23 5 21Z')
const pause = symbol('M5 3h5v18H5zM14 3h5v18h-5z')
const regional = [
  [
    'KCLU',
    'Southern California',
    'https://kclustream.callutheran.edu/kclump3',
    'https://www.kclu.org/',
  ],
  [
    'KCBX',
    'Central Coast',
    'https://kcbx-ice.streamguys1.com/kcbx-hi.mp3',
    'https://www.kcbx.org/',
  ],
  [
    'KALW',
    'San Francisco',
    'https://kalw-live.streamguys1.com/kalw.aac',
    'https://www.kalw.org/',
  ],
]
export function mediaCenter(stopVideo, openMusic) {
  const pane = el('fm')
  pane.innerHTML = `<section id="coverPanel"><div id="album"><i></i><b>01</b><span>WANDERLUST<br/>ORIGINALS</span></div>
 <div id="trackName"></div><div id="trackState"></div>
 <input id="seeker" aria-label="Position in song" hidden type="range" min="0" max="1000">
 <div class="transport"><button id="backTrack" aria-label="Previous">${symbol('M20 4L7 12 20 20ZM4 4h3v16H4z')}</button><button id="playTrack" aria-label="Play or pause"></button><button id="nextTrack" aria-label="Next">${symbol('M4 4L17 12 4 20ZM17 4h3v16h-3z')}</button></div>
 <div class="soundBar"><span>−</span><input id="volume" aria-label="Music volume" type="range" min="0" max="100" value="72"><span>+</span></div></section>
 <section id="musicList"><h3>On the road</h3>
 <button data-track="1"><i></i>Sunset Keys <small>Downtempo</small></button><button data-track="2"><i></i>Night Drive <small>Synthwave</small></button>
 <h3>Live in California</h3><div id="stations"></div>
 <h3>Your music</h3><button id="loadSongs">＋ Add audio files</button><input hidden type="file" id="songs" accept="audio/*" multiple><div id="mySongs"></div>
 <button data-track="0">Stop playback</button>
 </section>`
  el('tabs').insertAdjacentHTML(
    'afterbegin',
    '<div id="now"><button id="nowArt" aria-label="Open Music"></button><button id="nowTitle"></button><button id="nowPlay" aria-label="Play or pause"></button></div>',
  )
  const a = new Audio()
  const names = ['', 'Sunset Keys', 'Night Drive', ...regional.map((s) => s[0])]
  let current = 1,
    playing = false,
    loading = false,
    zone = -1,
    timeout,
    generation = 0
  const songs = []
  function refresh() {
    const name = names[current],
      glyph = playing || loading ? pause : play
    el('nowTitle').textContent = el('trackName').textContent = name
    el('nowPlay').innerHTML = el('playTrack').innerHTML = glyph
    el('now').classList.toggle('active', playing)
    el('album').dataset.type = current < 3 ? current : current < 6 ? 3 : 4
    el('album').querySelector('span').textContent =
      current < 3
        ? 'WANDERLUST ORIGINALS'
        : current < 6
          ? 'CALIFORNIA LIVE'
          : 'YOUR MUSIC'
    el('album').querySelector('b').textContent =
      current < 3 ? '0' + current : current < 6 ? 'FM' : '♫'
    el('seeker').hidden = current < 6
    pane
      .querySelectorAll('[data-track]')
      .forEach((b) =>
        b.classList.toggle('selected', +b.dataset.track === current),
      )
  }
  function status(s) {
    el('trackState').textContent = s
    refresh()
  }
  function volume() {
    const v = +el('volume').value / 100
    a.volume = v * 0.77
    if (playing && current < 3) music(current, 1.85 * v)
    try {
      localStorage.setItem('coastline.volume', el('volume').value)
    } catch {}
  }
  try {
    const v = localStorage.getItem('coastline.volume')
    if (v !== null) el('volume').value = v
  } catch {}
  function stop(clear = false) {
    generation++
    clearTimeout(timeout)
    playing = loading = false
    music(0)
    a.pause()
    if (clear || current < 6) {
      a.removeAttribute('src')
      a.load()
    }
    status('Paused')
  }
  function tune(i) {
    if (!i) {
      stop(true)
      return
    }
    if (current !== i) stop(true)
    else stop(false)
    current = i
    stopVideo()
    const ticket = generation
    if (i < 3) {
      music(i, 1.85 * (+el('volume').value / 100))
      playing = true
      status('Playing  ·  Wanderlust Originals')
      return
    }
    const live = i < 6
    loading = true
    status(live ? 'Tuning in…' : 'Loading…')
    if (live || !a.getAttribute('src'))
      a.src = live ? regional[i - 3][2] : songs[i - 6]
    volume()
    const failed = () => {
      if (ticket !== generation) return
      stop(true)
      status(
        live
          ? 'Stream unavailable · Try an offline track'
          : 'Unable to play this file',
      )
    }
    timeout = setTimeout(failed, 12000)
    a.play()
      .then(() => {
        if (generation !== ticket) return
        clearTimeout(timeout)
        playing = true
        loading = false
        status(live ? 'Live  ·  ' + regional[i - 3][1] : 'Playing from device')
      })
      .catch(failed)
  }
  a.onerror = () => {
    if (playing && a.getAttribute('src')) {
      stop(true)
      status('Playback interrupted · Press play to retry')
    }
  }
  a.ontimeupdate = () => {
    if (current >= 6 && a.duration)
      el('seeker').value = (a.currentTime / a.duration) * 1000
  }
  el('seeker').oninput = (e) => {
    if (isFinite(a.duration))
      a.currentTime = (a.duration * e.target.value) / 1000
  }
  const toggle = () => (playing || loading ? stop() : tune(current))
  a.onended = () =>
    current >= 6
      ? tune(current + 1 < names.length ? current + 1 : 6)
      : stop(true)
  el('volume').oninput = volume
  el('volume').onchange = el('seeker').onchange = (e) => e.target.blur()
  el('songs').onchange = (e) => {
    const start = names.length
    for (const file of e.target.files) {
      if (!file.type.startsWith('audio/')) continue
      const b = document.createElement('button')
      b.textContent = file.name.replace(/\.[^.]+$/, '')
      b.dataset.track = names.length
      names.push(b.textContent)
      songs.push(URL.createObjectURL(file))
      el('mySongs').appendChild(b)
    }
    if (start < names.length) tune(start)
    e.target.value = ''
  }
  el('loadSongs').onclick = () => el('songs').click()
  el('nowTitle').onclick = el('nowArt').onclick = openMusic
  el('nowPlay').onclick = el('playTrack').onclick = toggle
  el('nextTrack').onclick = () =>
    tune(current === names.length - 1 ? 1 : current + 1)
  el('backTrack').onclick = () =>
    tune(current === 1 ? names.length - 1 : current - 1)
  pane.onclick = (e) => {
    const b = e.target.closest('[data-track]')
    if (b) tune(+b.dataset.track)
  }
  status('Wanderlust Originals')
  return {
    tune,
    next() {
      tune(playing ? (current === 1 ? 2 : 0) : 1)
    },
    update(p) {
      const n = p.s < 162000 ? 0 : p.s < 555000 ? 1 : 2
      if (zone === n) return
      zone = n
      el('stations').innerHTML = [n, ...[0, 1, 2].filter((x) => x !== n)]
        .map(
          (i) =>
            `<div><button data-track="${i + 3}"><b>${regional[i][0]}</b> ${regional[i][1]}${i === zone ? '<small>Local</small>' : ''}</button><a title="Station website" href="${regional[i][3]}" target="_blank" rel="noopener" aria-label="Station website"><em class="goOut"></em></a></div>`,
        )
        .join('')
      refresh()
    },
  }
}
