import { assistDisplay } from './assist'
import * as T from 'three'
import { el } from './hud'
import { models } from './cars'
import { fuelRange, clock } from './journey'
import { cue } from './sound'

// A studio view uses the current vehicle's mesh, wheels and paint, cached between changes.
function turntable(renderer, world) {
  const canvas = el('turntable'),
    ctx = canvas.getContext('2d')
  const w = 600,
    h = 340
  const camera = new T.PerspectiveCamera(25, w / h, 0.1, 100),
    studio = new T.Scene()
  const target = new T.WebGLRenderTarget(w, h, { samples: 2 })
  target.texture.colorSpace = T.SRGBColorSpace
  const color = new T.Color()
  const light = new T.DirectionalLight(0xfff8ed, 3.1)
  light.position.set(-3, 7, -1)
  studio.add(light, new T.HemisphereLight(0xe9f6ff, 0x95acc0, 1.54))
  let az = -0.94,
    down,
    cache
  canvas.onpointerdown = (e) => {
    canvas.setPointerCapture(e.pointerId)
    down = e.clientX
  }
  canvas.onpointermove = (e) => {
    if (down !== undefined) {
      az += (e.clientX - down) * 0.016
      down = e.clientX
    }
  }
  canvas.onlostpointercapture = () => (down = undefined)
  return (ride, name, assist) => {
    const rotation = assist ? 0 : az
    const key =
      name +
      ride.coat.color.getHex() +
      ',' +
      rotation +
      ',' +
      (ride.root.userData.styleRevision || 0)
    if (cache === key) return
    cache = key
    const subject = ride.root.clone()
    subject.position.setScalar(0)
    subject.visible = true
    subject.rotation.set(0, rotation, 0)
    subject.traverse((m) => {
      if (m.name === 'roof') m.visible = true
      if (
        m.name === 'cabin' ||
        (m.material?.transparent && m.geometry?.type === 'PlaneGeometry') ||
        m.isSprite
      )
        m.visible = false
    })
    studio.add(subject)
    camera.position.set(0, 3.64, 7.24)
    camera.lookAt(0, 0.75, 0)
    studio.environment = world.environment
    const alpha = renderer.getClearAlpha()
    renderer.getClearColor(color)
    renderer.setClearColor(0, 0)
    renderer.setRenderTarget(target)
    renderer.render(studio, camera)
    const data = new Uint8Array(w * h * 4)
    renderer.readRenderTargetPixels(target, 0, 0, w, h, data)
    renderer.setRenderTarget(null)
    renderer.setClearColor(color, alpha)
    ctx.putImageData(
      new ImageData(new Uint8ClampedArray(data.buffer), w, h),
      0,
      0,
    )
    studio.remove(subject)
  }
}
export function dashboardPanel(t, renderer, scene, pilot, vehicle) {
  el('deckBody').insertAdjacentHTML(
    'afterbegin',
    `
 <div id="telemetry">
   <div class="readout"><div><b id="velocity">0</b> <span>MPH</span></div>
   <div id="soc"><i></i><strong></strong></div></div>
   <div class="dashmodel"><strong id="trim"></strong><small id="range"></small></div>
   <div id="studio"><canvas width="600" height="340" id="lanes"></canvas><small></small><div id="plinth"></div><canvas id="turntable" width="600" height="340" title="Drag to rotate the car"></canvas></div>
   <div id="vdata"><div><small>TRIP</small><b id="roadMiles"></b></div><div><small>CRUISE</small><b id="targetMph"></b></div><div><small>TOP SPEED</small><b id="rating"></b></div></div>
   <div id="quick"><button id="pilotSwitch"></button><button id="swapRide" title="Find Swell Car Rental">Rentals</button></div>
 </div>`,
  )
  el('deckTitle').insertAdjacentHTML('beforeend', '<div id="dashClock"></div>')
  el('hud').insertAdjacentHTML(
    'beforeend',
    '<div id="signals"><span>◀</span><span>▶</span></div>',
  )
  el('liveMap').insertAdjacentHTML(
    'beforeend',
    '<button id="navSearch"><svg viewBox="0 0 24 24"><circle cx="10" cy="10" r="7"/><path d="m16 16 5 5"/></svg> Where to?</button><span id="heading"></span><div id="navSummary"></div>',
  )
  el('navSearch').onclick = () => el('find').click()
  const spin = turntable(renderer, scene),
    lanes = assistDisplay(el('lanes'))
  el('pilotSwitch').onclick = pilot
  el('swapRide').onclick = vehicle
  return (model, p, ride, parked, time, driver, cars) => {
    const a = t.signal,
      flash = time % 0.78 < 0.43
    el('signals').className =
      !a || !flash ? '' : a === 2 ? 'both' : a === 1 ? 'right' : 'left'
    if (!el('deck').classList.contains('big')) return
    const spec = models[model],
      pct = t.tanks[model]
    el('velocity').textContent = Math.round(Math.abs(p.speed) / 0.44704)
    el('soc').querySelector('strong').textContent = Math.round(pct) + '%'
    el('soc').style.setProperty('--soc', pct + '%')
    el('trim').textContent = spec.name
    el('range').textContent = t.charging
      ? 'Charging  ·  ' + Math.ceil(t.charging.left) + ' sec'
      : Math.round((fuelRange[model] * pct) / 160934.4) + ' mi est. range'
    el('targetMph').textContent = t.limit + ' mph'
    el('rating').textContent = Math.round(spec.top / 0.44704) + ' mph'
    el('roadMiles').textContent = (t.mileage / 1609.344).toFixed(1) + ' mi'
    el('dashClock').textContent = clock(t.hour)
    el('pilotSwitch').textContent =
      'Autopilot' + (t.auto || t.footAssist ? '  •  ON' : '  •  OFF')
    el('pilotSwitch').classList.toggle('on', !!(t.auto || t.footAssist))
    el('swapRide').disabled = false
    el('heading').textContent = ['N', 'NW', 'W', 'SW', 'S', 'SE', 'E', 'NE'][
      ((Math.round((p.angle * 4) / Math.PI) % 8) + 8) % 8
    ]
    el('navSummary').textContent = t.destination
      ? t.destination.name +
        '  ·  ' +
        ((t.nav?.d || 0) / 1609.344).toFixed(1) +
        ' mi'
      : el('street').textContent + '  ·  ' + el('district').textContent
    if (el('telemetry').offsetWidth) {
      lanes(t, p, driver, cars, flash)
      spin(ride, spec.name, t.auto)
    }
  }
}

export function arcade() {
  const area = el('arcade')
  area.innerHTML =
    '<div id="arcadeTabs"><button id="pairs">Coast Pairs</button><button id="reflex">Launch Test</button></div><div id="board"></div><span id="arcMsg"></span>'
  const board = el('board'),
    msg = el('arcMsg')
  let timer, mode
  function memory() {
    clearTimeout(timer)
    mode = 'pairs'
    el('reflex').classList.remove('lit')
    el('pairs').classList.add('lit')
    board.className = 'cards'
    const deck = ['☼', '♢', '♫', '♣', '✧', '⚑', '☽', '≈']
    const cards = [...deck, ...deck]
    for (let i = 15; i > 0; i--) {
      const j = Math.floor(Math.random() * (i + 1))
      ;[cards[i], cards[j]] = [cards[j], cards[i]]
    }
    let pick,
      busy = false,
      n = 0,
      moves = 0
    msg.textContent = 'Find eight matching pairs.'
    board.replaceChildren()
    cards.forEach((symbol) => {
      const b = document.createElement('button')
      b.textContent = '///'
      b.onclick = () => {
        if (busy || b === pick || b.disabled) return
        b.textContent = symbol
        b.className = 'flipped'
        if (!pick) {
          pick = b
          return
        }
        const previous = pick
        pick = null
        moves++
        if (previous.textContent === symbol) {
          n++
          b.disabled = previous.disabled = true
          cue('plug')
        } else {
          busy = true
          timer = setTimeout(() => {
            for (const c of [b, previous]) {
              c.textContent = '///'
              c.className = ''
            }
            busy = false
          }, 690)
        }
        msg.textContent =
          n === 8
            ? 'All pairs in ' + moves + ' moves · Select Coast Pairs to replay'
            : n + ' / 8 pairs   ·   ' + moves + ' moves'
      }
      board.appendChild(b)
    })
  }
  let best = Infinity
  function reflex() {
    clearTimeout(timer)
    mode = 'reflex'
    el('pairs').classList.remove('lit')
    el('reflex').classList.add('lit')
    board.className = 'race'
    board.innerHTML = '<button id="launch">Tap to start</button>'
    const button = el('launch')
    msg.textContent = 'Tap the panel as soon as it turns green.'
    let state = 0,
      start
    button.onclick = () => {
      if (!state) {
        state = 1
        button.style.background = '#963a3a'
        button.textContent = 'Wait for green'
        timer = setTimeout(
          () => {
            start = performance.now()
            state = 2
            button.style.background = '#138d68'
            button.textContent = 'GO'
          },
          1200 + Math.random() * 3100,
        )
      } else {
        clearTimeout(timer)
        const ms = Math.round(performance.now() - start)
        if (state === 2) {
          best = Math.min(best, ms)
          msg.textContent = 'Personal best · ' + best + ' ms'
          cue('full')
        }
        button.textContent =
          (state === 2 ? ms + ' ms' : 'Too soon') + '  ·  Try again'
        button.style.background = ''
        state = 0
      }
    }
  }
  el('pairs').onclick = memory
  el('reflex').onclick = reflex
  memory()
  return () => {
    if (mode === 'reflex') reflex()
  }
}
