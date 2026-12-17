import { driverOptics, mirrorSettings, wiperModes } from './cabinSystems.js'
import { modes } from './illumination'
import { el } from './hud'
import './cabin.css'
const fields = [
  'windowOpen',
  'arm',
  'lean',
  'roof',
  'smoking',
  'dome',
  'visor',
  'rightVisor',
]
const symbols = [
  'M3 18V7h9q3 0 5 3l4 7v1zM6 14h10',
  'M4 19V8a2 2 0 0 1 4 0v4m0-3V5a2 2 0 0 1 4 0v7m0-4V6a2 2 0 0 1 4 0v6m0-3a2 2 0 0 1 4 0v6q0 6-6 6H9q-4 0-5-2',
  'M13 4h7v16H8v-5M4 5v7h7M4 12l8-8',
  'M3 19h18M12 16V4M6 10l6-6 6 6',
  'M3 14h18v4H3zM7 14v4M18 11q-4-2-1-4t0-4M21 10q-2-2 0-4',
  'M8 15c0-2-3-3-3-7a7 7 0 1 1 14 0c0 4-3 5-3 7zM9 18h6m-5 3h4',
  'M3 5h18l-3 12H5zM8 8h8v5H8z',
]
const glyph = (i) =>
  '<svg viewBox="0 0 24 24"><path d="' + symbols[i] + '"/></svg>'
export function cabinMenu(t, change, select, shift, saveSlot) {
  const entry = document.createElement('button')
  entry.id = 'cabinBtn'
  entry.innerHTML =
    '<svg viewBox="0 0 24 24"><path d="M6 4a2 2 0 1 1 4 0v2H6zM5 9l4 1 2 6h9v3H8zM7 21h13"/></svg> Cabin <kbd>Tab</kbd>'
  el('hud')
    .querySelector('header')
    .insertBefore(entry, el('hud').querySelector('nav'))
  const menu = document.createElement('section')
  menu.id = 'cabinMenu'
  menu.hidden = true
  menu.innerHTML = `<div><strong>Cabin</strong><button id="closeCabin" aria-label="Close cabin">×</button></div>
 <div id="views">${['Chase', 'Wide', 'Hood', 'Driver', 'Track'].map((v, i) => '<button data-view="' + (i === 4 ? 6 : i) + '">' + v + '</button>').join('')}</div>
 <div id="shiftRow">
 <button data-gear="P" title="Park">Park</button>
 <button data-gear="R" title="Select reverse and show rear camera">Reverse</button>
 <button data-gear="D" title="Drive">Drive</button>
 <button data-glass="left" title="Adjust mirrors">Mirrors</button>
 </div>
 <div id="cabKeys">${['Window', 'Arm out', 'Lean out', 'Sunroof', 'Smoke', 'Lights', 'Visor'].map((v, i) => '<button data-cabin="' + i + '">' + glyph(i) + '<span>' + v + '</span><kbd>' + ('JKLYZ'[i] || '') + '</kbd></button>').join('')}
 <button id="sweepMode" title="Cycle wiper speed"><svg viewBox="0 0 24 24"><path d="M2 7Q12 1 22 7L17 18H7ZM12 18L18 8"/></svg><span>Wipers · Auto</span><kbd>/</kbd></button>
 <button id="beams" title="Headlights"><svg viewBox="0 0 24 24"><path d="M11 5Q24 4 21 13Q20 20 11 19ZM2 8H8M2 12H8M2 16H8"/></svg><span>Beams · Auto</span><kbd>5</kbd></button>
 <button id="centerView">Center view <kbd>Home</kbd></button></div>
 <div id="seatTune"><label>Seat height<input id="heightSeat" type="range" min="-5" max="8" value="0"></label>
 <label>Field of view<input id="angleSeat" type="range" min="50" max="84" value="67"></label></div>
 <div id="cabNote">Drag to look around · Double-click to face forward</div>`
  const panel = document.createElement('section')
  panel.id = 'mirrorPanel'
  panel.hidden = true
  panel.ariaLabel = 'Adjust mirrors'
  panel.innerHTML = `
    <div><strong>Mirrors</strong><button id="finishMirror">Done</button></div>
    <div id="mirrorSides"><button data-glass="left">Left</button><button data-glass="center">Center</button><button data-glass="right">Right</button></div>
    <label>Horizontal<input id="mirrorYaw" type="range" min="-13" max="13" step=".5"><output></output></label>
    <label>Vertical<input id="mirrorTilt" type="range" min="-9" max="9" step=".5"><output></output></label>
    <div><label><input id="mirrorDip" type="checkbox"> Tilt down in reverse</label><button id="resetMirror">Reset</button></div>`
  document.body.append(menu, panel)
  let prefs
  try {
    prefs = JSON.parse(localStorage.getItem(saveSlot))
  } catch {}
  t.mirrors = mirrorSettings(prefs?.angles)
  t.mirrorDip = prefs?.dip !== false
  const yaw = el('mirrorYaw'),
    tilt = el('mirrorTilt'),
    dip = el('mirrorDip')
  dip.checked = t.mirrorDip
  let editing
  function readout() {
    for (const r of [yaw, tilt])
      r.nextElementSibling.textContent =
        (+r.value > 0 ? '+' : '') + r.value + '°'
  }
  function adjust(id) {
    editing = id
    menu.hidden = true
    panel.hidden = false
    entry.ariaExpanded = 'true'
    select(3, driverOptics.mirrors[id])
    for (const button of panel.querySelectorAll('[data-glass]'))
      button.ariaPressed = String(button.dataset.glass === id)
    yaw.value = t.mirrors[id].yaw
    tilt.value = t.mirrors[id].tilt
    readout()
  }
  function setAngle() {
    t.mirrors[editing] = { yaw: +yaw.value, tilt: +tilt.value }
    t.mirrorDip = dip.checked
    readout()
    try {
      localStorage.setItem(
        saveSlot,
        JSON.stringify({ angles: t.mirrors, dip: t.mirrorDip }),
      )
    } catch {}
  }
  for (const input of [yaw, tilt, dip]) {
    input.oninput = setAngle
    input.onchange = () => input.blur()
  }
  panel.onclick = (e) => {
    if (e.target.dataset.glass) adjust(e.target.dataset.glass)
    if (e.target.id === 'finishMirror') hide()
    if (e.target.id === 'resetMirror') {
      yaw.value = tilt.value = 0
      setAngle()
    }
  }
  try {
    const [height, angle] = JSON.parse(localStorage.getItem('coastline.driver'))
    el('heightSeat').value = height
    el('angleSeat').value = angle
  } catch {}
  function tune() {
    t.eyeHeight = +el('heightSeat').value * 0.01
    t.seatFov = +el('angleSeat').value
    try {
      localStorage.setItem(
        'coastline.driver',
        JSON.stringify([t.eyeHeight * 100, t.seatFov]),
      )
    } catch {}
  }
  tune()
  for (const slider of menu.querySelectorAll('input')) {
    slider.oninput = tune
    slider.onchange = () => slider.blur()
  }
  function hide(recenter = true) {
    if (recenter && !panel.hidden) select(-1)
    panel.hidden = true
    menu.hidden = true
    entry.ariaExpanded = 'false'
  }
  function toggle() {
    if (!menu.hidden || !panel.hidden) return hide()
    menu.hidden = false
    entry.ariaExpanded = 'true'
  }
  entry.onclick = toggle
  el('closeCabin').onclick = hide
  menu.addEventListener('click', (e) => {
    const b = e.target.closest('button')
    if (!b) return
    if (b.dataset.glass) adjust(b.dataset.glass)
    if (b.dataset.gear) shift(b.dataset.gear)
    if (b.dataset.view !== undefined) select(+b.dataset.view)
    if (b.dataset.cabin !== undefined) change(+b.dataset.cabin)
    if (b.id === 'sweepMode') change(8)
    if (b.id === 'beams') change(9)
    if (b.id === 'centerView') select(-1)
    b.blur()
  })
  document.addEventListener('pointerdown', (e) => {
    if (
      !menu.contains(e.target) &&
      !entry.contains(e.target) &&
      !panel.contains(e.target)
    )
      hide()
  })
  const keys = [...menu.querySelectorAll('[data-cabin]')],
    views = [...menu.querySelectorAll('[data-view]')]
  let old = ''
  return {
    get adjusting() {
      return !panel.hidden
    },
    get open() {
      return !menu.hidden || !panel.hidden
    },
    toggle,
    hide,
    adjust,
    menu,
    update(model, view, parked, blocked) {
      const hidden = !!parked || blocked
      if (entry.hidden !== hidden) entry.hidden = hidden
      if (hidden || (view !== 3 && !panel.hidden)) hide(view === 3 && !parked)
      if (menu.hidden) return
      const state = [
        model,
        view,
        t.lamps,
        t.driveGear,
        t.wipers,
        ...fields.map((f) => !!t[f]),
      ].join()
      if (state === old) return
      old = state
      for (const b of menu.querySelectorAll('[data-gear]'))
        b.ariaPressed = String(b.dataset.gear === t.driveGear)
      el('beams').querySelector('span').textContent =
        'Beams · ' + modes[t.lamps]
      el('sweepMode').querySelector('span').textContent =
        'Wipers · ' + wiperModes[t.wipers || 0]
      views.forEach(
        (b, i) =>
          (b.ariaPressed = String(i === (view === 6 ? 4 : Math.min(view, 3)))),
      )
      keys.forEach((b, i) => (b.ariaPressed = String(!!t[fields[i]])))
      keys[3].disabled = model !== 1
      keys[3].querySelector('span').textContent =
        model === 1 ? 'Sunroof' : 'Fixed roof'
      el('cabNote').textContent =
        view === 6
          ? 'Drag to orbit · Scroll to zoom · 7 to save photo'
          : 'Drag to look around · Double-click to face forward'
      el('seatTune').hidden = view !== 3
    },
  }
}
