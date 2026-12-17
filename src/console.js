import sunset from './assets/sky.webp?inline'
import storm from './assets/storm.webp?inline'
import { dashboardPanel, arcade } from './dash'
import { player } from './player'
import { el, toast } from './hud'
import { mediaCenter } from './media'
import { browserApp, external } from './web'
import './console.css'
import './dash.css'
import './os.css'
import './video.css'

const glyphs = {
  Arcade:
    'M7 6h10c3 0 6 11 4 13-2 2-4-3-6-3H9c-2 0-4 5-6 3C1 17 4 6 7 6zM6 11h4m-2-2v4m7-2h1m1-1h1',
  Map: 'M3 5l6-3 6 3 6-3v17l-6 3-6-3-6 3zM9 2v17m6-14v17',
  Apps: 'M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM14 14h6v6h-6z',
  Browser: 'M12 2a10 10 0 1 0 .01 0M2 12h20M12 2q-9 10 0 20Q21 12 12 2',
  Split: 'M3 4h18v16H3zM11 4v16',
  Spotify: 'M4 8Q12 4.5 21 9M5 12q7-3 14 1M6 16q6-2 12 1',
  Weather:
    'M8 9a5 5 0 1 1 9 3M13 2v1M4 11h1M21 11h1M6 4l1 1M20 4l-1 1M6 20a3 3 0 1 1 1-6 5 5 0 0 1 9 0 3 3 0 1 1 1 6Z',
  Music: 'M4 10v4m4-8v12m4-15v18m4-15v12m4-8v4',
  YouTube: 'M3 6Q12 4 21 6v12q-9 2-18 0zM10 9l5 3-5 3z',
  Drive: 'M4 8h16M4 16h16M8 5v6m8 2v6',
  Expand: 'M4 10V4h6M14 4h6v6M20 14v6h-6m-4 0H4v-6',
}
const svg = (k) =>
  '<svg viewBox="0 0 24 24"><path d="' + glyphs[k] + '"/></svg>'
export function consoleUI(t, travel, maximum, renderer, scene, pilot, vehicle) {
  const box = document.querySelector('aside')
  box.id = 'deck'
  box.style.setProperty('--sunset', 'url(' + sunset + ')')
  box.style.setProperty('--storm', 'url(' + storm + ')')
  const map = el('map'),
    place = el('place')
  const tabs = [
    'Map',
    'Music',
    'YouTube',
    'Drive',
    'Arcade',
    'Browser',
    'Apps',
    'Weather',
    'Spotify',
  ]
  box.innerHTML = `<div id="deckTitle"><b id="osBrand">Car<span>OS</span></b><span id="deckName">Navigation</span><button title="Map alongside an app" id="split">${svg('Split')}<span>Split</span></button><button id="tuck" aria-label="Minimize to edge">−</button><strong id="setting"></strong><button id="expand" aria-label="Expand screen (X)">${svg('Expand')}</button></div>
 <div id="deckBody">
 <div class="pane" id="liveMap"><div class="tools"><button id="mapFit" title="Fit full route" aria-label="Fit full route" aria-pressed="false"><svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2"><path d="M4 10V4h6m4 0h6v6m0 4v6h-6m-4 0H4v-6"/><circle cx="12" cy="12" r="2"/></svg></button><button hidden id="satellite" title="Toggle aerial imagery" aria-label="Aerial imagery" aria-pressed="false"><svg width="19" height="19" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linejoin="round"><path d="m12 3 10 5-10 5L2 8Zm-10 9 10 5 10-5M2 16l10 5 10-5"/></svg></button><button aria-label="Zoom in" id="closer">+</button><button aria-label="Zoom out" id="wider">−</button></div>
 <button id="followMap" hidden>Follow</button><button id="find">Directions</button></div>
 <div class="pane" hidden id="fm">
</div>
 <div class="pane" hidden id="video"><form id="tube"><strong class="ytBrand"><em class="tinyPlay"></em>YouTube</strong>
 <input id="videoUrl" type="text" required aria-label="YouTube search or link" placeholder="Search YouTube or paste a link"><button type="submit">Play</button><button type="button" id="enqueue">+ Queue</button></form>
 <div id="tubeNav"></div>
 <div id="ytBody"><div id="videoSlot"></div><div id="phones" hidden></div>
 <section id="upNext"><div><strong>Up next</strong><button id="clearVideos">Clear</button></div><div id="videoQueue"></div></section><div id="videoResults"></div></div>
 <div id="links"><button id="popPlayer" disabled>Float</button><button id="stashVideo" title="Minimize to edge (backtick)" disabled>Minimize</button><button id="closePlayer">Stop</button><button id="phoneLinks">Open on phone</button>
 <button id="browseClips">Browse</button><button id="connectTube" hidden>Connect YouTube</button><button id="showQueue">Queue</button>
 <a target="_blank" rel="noopener" href="https://www.youtube.com/" id="openTube">Open YouTube</a></div><div id="ytHint" aria-live="polite"></div></div>
 <div class="pane" hidden id="settings">
 <div class="control"><label for="handlingMode">Handling</label><select id="handlingMode"><option value="arcade">Arcade</option><option value="touring">Touring</option></select></div>

 <div class="control"><label for="density">Traffic</label><select id="density"><option>Off</option><option>Light</option><option selected>Normal</option></select></div><div class="control"><span>Cruise speed</span><button id="less">−</button><strong id="setSpeed"></strong><button id="more">+</button></div>
 <div class="control"><label for="skyMode">Weather</label><select id="skyMode"><option>Dynamic</option><option>Clear</option><option>Marine layer</option><option>Rain</option></select></div>
 <div class="control"><label for="qualityMode">Graphics</label><select id="qualityMode"><option>Adaptive</option><option>Cinematic</option><option>Light</option></select></div>
 <div class="control"><label for="lightMode">Time</label><select id="lightMode"><option value="">Set time</option><option value="6.8">Morning</option><option value="13">Midday</option><option value="17.4">Sunset</option><option value="22">Night</option></select></div>
 </div><div class="pane" hidden id="arcade"></div><div class="pane" id="webSlot" hidden></div>
 <div class="pane" id="apps" hidden><div id="gridApps">${[0, 1, 5, 8, 2, 7, 4, 3].map((i) => app(i).replace('data-tab', 'data-icon')).join('')}</div></div>
 <div class="pane" hidden id="weatherPane"><div><h3 id="skyTown"></h3><strong id="skyNow"></strong><div id="skyTime"></div><div id="presets"></div></div></div></div>
 <div id="tabs"><div id="dockApps">${[6, 0, 1, 5, 2, 4, 3].map((i) => app(i)).join('')}</div><button id="miniSky" title="Weather">${svg('Weather')}<span></span></button></div>`
  function app(i) {
    return (
      '<button data-tab="' +
      i +
      '" title="' +
      tabs[i] +
      (i === 8 ? ' ↗' : '') +
      '" aria-label="' +
      tabs[i] +
      '">' +
      svg(tabs[i]) +
      '<span>' +
      tabs[i] +
      (i === 8 ? ' <em class="goOut"></em>' : '') +
      '</span></button>'
    )
  }
  el('liveMap').prepend(map)
  el('deckTitle').prepend(place)
  let tab = 0,
    split = false,
    second = 1
  try {
    second = Number(localStorage.getItem('coastline.split')) || 1
    if (![1, 2, 3, 4, 5, 7].includes(second)) second = 1
  } catch {}
  const tube = player(show, expand, (i) => music.tune(i))
  const web = browserApp(show, expand, tube)
  const music = mediaCenter(
    () => tube.close(),
    () => show(1),
  )
  document.body.insertAdjacentHTML(
    'beforeend',
    '<button class="edge" id="carEdge" title="Open CarOS (X)">' +
      svg('Apps') +
      '</button>',
  )
  const edge = el('carEdge')
  const isBig = () => box.classList.contains('big')
  function tuck(v) {
    if (v && tab === 2 && !tube.detached() && tube.active()) tube.float()

    box.hidden = v
    edge.hidden = !v
    web.update(!v && tab === 5)
    tube.fit()
  }
  edge.onclick = () => {
    tuck(false)
    expand(true)
  }
  el('tuck').onclick = () => tuck(true)
  el('miniSky').onclick = () => show(7)
  el('presets').innerHTML = ['Dynamic', 'Clear', 'Marine layer', 'Rain']
    .map((v, i) => '<button data-sky="' + i + '">' + v + '</button>')
    .join('')
  el('presets').onclick = (e) => {
    if (e.target.dataset.sky) t.weather = +e.target.dataset.sky
  }
  const renderPanel = dashboardPanel(t, renderer, scene, pilot, vehicle)
  const stopGame = arcade()
  const handling = el('handlingMode')
  try {
    if (localStorage.getItem('wanderlust.handling') === 'touring') t.handling = 'touring'
  } catch {}
  handling.value = t.handling
  handling.onchange = () => {
    t.handling = handling.value
    handling.blur()
    try {
      localStorage.setItem('wanderlust.handling', t.handling)
    } catch {}
  }
  el('density').onchange = (e) => {
    t.density = e.target.selectedIndex
    e.target.blur()
    try {
      localStorage.setItem('coastline.traffic', String(t.density))
    } catch {}
  }
  try {
    const value = localStorage.getItem('coastline.traffic')
    if (['0', '1', '2'].includes(value)) t.density = +value
  } catch {}
  function expand(v) {
    if (!v && tab === 2 && tube.active() && !tube.detached()) {
      tube.float()
      return
    }
    if (!v && tab !== 0) show(0)
    box.classList.toggle('big', v)
    el('expand').innerHTML = v ? '×' : svg('Expand')
    el('expand').ariaLabel = v ? 'Collapse screen' : 'Expand screen (X)'
    web.update(tab === 5)
    tube.fit()
  }
  function show(i) {
    if (i === 8) {
      external('https://open.spotify.com/')
      return
    }
    if (i === 2 && tube.detached()) {
      tube.dock()
      return
    }
    if (i === 5) web.dock()
    if (tab === 2 && i !== 2 && !tube.detached() && tube.active()) {
      tube.float()
      if (i === 0) {
        expand(true)
        return
      }
    }
    if (tab === 4 && i !== 4) stopGame()
    if (!i || i === 6) split = false
    if (i !== 0 && i !== 6) second = i
    tab = i
    box.dataset.app = tabs[i]
    box.classList.toggle('split', split)
    el('split').classList.toggle('selected', split)
    el('split').ariaPressed = String(split)
    box
      .querySelectorAll('.pane')
      .forEach((p, j) => (p.hidden = i !== j && !(split && j === 0)))
    box
      .querySelectorAll('[data-tab]')
      .forEach((p) => p.classList.toggle('lit', +p.dataset.tab === i))
    el('deckName').textContent = i ? tabs[i] : ''
    tuck(false)
    if (i) expand(true)
    if (i === 2) tube.show()
    if (split)
      try {
        localStorage.setItem('coastline.split', second)
      } catch {}
  }
  box
    .querySelectorAll('[data-icon]')
    .forEach((b) => (b.onclick = () => show(+b.dataset.icon)))
  box
    .querySelectorAll('[data-tab]')
    .forEach((b) => (b.onclick = () => show(+b.dataset.tab)))
  el('split').onclick = () => {
    split = !split
    show(tab === 0 || tab === 6 ? second : tab)
  }
  el('expand').onclick = () => {
    const open = isBig()
    tuck(false)
    expand(!open)
  }
  el('find').onclick = () => {
    expand(false)
    travel()
  }
  map.onclick = () => {
    if (split) show(0)
    else el('expand').click()
  }
  el('satellite').onclick = () => {
    map.dataset.satellite = String(map.dataset.satellite !== 'true')
    el('satellite').setAttribute('aria-pressed', map.dataset.satellite)
  }
  const state = map.dataset
  function follow() {
    state.zoom = 1
    state.fit = 'no'
  }
  el('followMap').onclick = follow
  el('mapFit').onclick = () => {
    if (state.fit === 'yes') follow()
    else state.fit = 'yes'
  }
  function change(f) {
    let scale = Number(state.scale || 1),
      zoom = Number(state.zoom || 1)
    if (state.fit === 'yes' || scale < 0.078) {
      if (f < 1 && state.fit === 'yes') return
      zoom *= Number(state.chart || scale) / scale
      state.fit = 'no'
    }
    state.zoom = Math.min(12, Math.max(0.00002, zoom * f))
  }
  el('closer').onclick = () => change(1.55)
  el('wider').onclick = () => change(1 / 1.55)
  map.onwheel = (e) => {
    e.stopPropagation()
    e.preventDefault()
    change(e.deltaY > 0 ? 0.8 : 1.25)
  }
  el('less').onclick = () => {
    t.limit = Math.max(20, t.limit - 5)
  }
  el('more').onclick = () => {
    t.limit = Math.min(maximum(), t.limit + 5)
  }
  el('qualityMode').onchange = (e) => {
    t.graphics = e.target.selectedIndex
    e.target.blur()
  }
  el('skyMode').onchange = (e) => {
    t.weather = e.target.selectedIndex
    e.target.blur()
  }
  el('lightMode').onchange = (e) => {
    if (e.target.value) t.hour = Number(e.target.value)
    e.target.selectedIndex = 0
    e.target.blur()
  }
  show(0)
  return {
    update(model, p, ride, parked, time, driver, cars) {
      renderPanel(model, p, ride, parked, time, driver, cars)
      if (el('density').selectedIndex !== t.density)
        el('density').selectedIndex = t.density
      if (el('skyMode').selectedIndex !== t.weather)
        el('skyMode').selectedIndex = t.weather
      el('more').disabled = t.limit >= maximum()
      el('less').disabled = t.limit <= 20
      el('more').title = 'Vehicle limit · ' + maximum() + ' mph'
      music.update(p)
      const sky =
        t.rain > 0.25
          ? 'Rain'
          : (t.weather || [1, 2, 3, 2, 1, 1][Math.floor(time / 103) % 6]) === 2
            ? 'Marine layer'
            : 'Clear'
      box.classList.toggle('dusk', t.hour < 6 || t.hour >= 18.5)
      el('skyTown').textContent = el('district').textContent
      el('skyNow').textContent = sky
      el('skyTime').textContent =
        el('clock').textContent +
        '  ·  ' +
        (t.weather ? 'Manual weather' : 'Dynamic weather')
      el('miniSky').querySelector('span').textContent = sky
      el('weatherPane').dataset.wet = sky !== 'Clear'
      el('presets')
        .querySelectorAll('button')
        .forEach((b, i) => b.classList.toggle('selected', t.weather === i))
      el('setSpeed').textContent = t.limit + ' mph'
      el('setting').textContent =
        (model === 3 ? '⚡ ' + Math.round(t.tanks[3]) + '%' : '') +
        (t.auto
          ? '  ·  ' +
            (t.localAssist
              ? Math.min(t.limit, t.rain > 0.32 ? 40 : 60)
              : t.limit) +
            ' mph'
          : '')
    },
    dashboard(uv) {
      if (!box.hidden && isBig()) return expand(false)
      const index =
        uv.y < 0.14 ? Math.min(4, Math.floor(uv.x * 5)) : uv.x < 0.36 ? 3 : 1
      show([6, 0, 1, 5, 3][index])
      expand(true)
    },
    handle(code) {
      if (code === 'Backquote' && tube.active()) {
        tube.minimize()
        return true
      }
      if (code === 'KeyO' && tube.active()) {
        if (tube.detached()) tube.dock()
        else tube.float()
        return true
      }
      if (code === 'KeyU') {
        const v = el('hud').classList.toggle('cinema')
        if (
          v &&
          el('webShell').classList.contains('floating') &&
          !el('webShell').hidden
        )
          el('webMini').click()
        tuck(v)
        return true
      }
      if (code === 'Escape' && !box.hidden && isBig()) {
        expand(false)
        return true
      }
      if (code === 'KeyX') {
        if (box.hidden) edge.click()
        else el('expand').click()
        return true
      }
      if (code === 'KeyI') {
        if (tab === 3 && !box.hidden) expand(false)
        else show(3)
        return true
      }
      if (code === 'KeyN') {
        show(1)
        music.next()
        return true
      }
      return false
    },
  }
}
