import { coastalBackdrop } from './coastalBackdrop'
import { quote, items } from './livelihood'
import { money } from './goods'
import * as T from 'three'
import { features, traits } from './sculpt'
import { dress } from './identity'
import { walker } from './walker'
import { models, printPlate } from './cars'
import { paint } from './geometry'
import './studio.css'

import { accountKey } from './profiles'
import cast from './data/rocketbox.json' with { type: 'json' }
// Ready-made characters the player can choose, then the generated figure.
const characters = [
  ...Object.entries(cast.variants).map(([k, v]) => [k, v.label]),
  ...Object.entries(cast.avatars)
    .filter(([, a]) => !a.reserved)
    .map(([k, a]) => [k, a.name.replace(/_Adult_/, ' ')]),
  ['classic', 'Custom figure'],
]
const key = accountKey('coastline.style.v1')
const travellers = {
  2: {
    gender: 2,
    sculpt: [46, -17, 29, 31, -44, -5, 24, 54, -14, 68, 59, 27, -22, -28, 21],
    body: 1,
    face: 4,
    top: 4,
    hair: 2,
    hairColor: '#231e20',
    tone: '#ffffff',
    jacket: '#253650',
    denim: '#ae9e85',
  },
  1: {
    gender: 1,
    sculpt: [-16, -8, 8, 20, 13, -16, 0, 33, 14, 73, 48, 27, 10, 8, 0],
    body: 0,
    face: 5,
    top: 5,
    hair: 4,
    hairColor: '#282024',
    tone: '#ffffff',
    jacket: '#f6f1e7',
    denim: '#435e7a',
  },
}
const defaults = {
  face: 0,
  gender: 0,
  body: 0,
  eyes: '#241811',
  tone: '#ffffff',
  top: 0,
  owned: [],
  created: false,
  hair: 1,
  hairColor: '#492f24',
  jacket: '#34455c',
  denim: '#5c7080',
  shades: false,
  ...travellers[2],
  characterName: '',
  plate: 'FRANK',
  dark: false,
  paint: models.map((m) => '#' + m.color.toString(16).padStart(6, '0')),
}
const sanitize = (s) =>
  String(s)
    .toUpperCase()
    .replace(/[^A-Z0-9 ]/g, '')
    .slice(0, 7)
function normalize(input = {}) {
  const o = structuredClone(defaults)
  for (const name of ['hair', 'face', 'gender', 'top'])
    if (
      Number.isInteger(input[name]) &&
      input[name] >= 0 &&
      input[name] <= { hair: 6, face: 5, gender: 3, top: 5 }[name]
    )
      o[name] = input[name]
  if ([0, 1, 2, 3, 4].includes(input.body)) o.body = input.body
  o.character = characters.some(([k]) => k === input.character)
    ? input.character
    : cast.player
  o.characterName =
    typeof input.characterName === 'string'
      ? input.characterName
          .replace(/[\u0000-\u001f\u202a-\u202e]/g, '')
          .trim()
          .slice(0, 24)
      : ''
  o.sculpt = features(input.sculpt || travellers[o.gender]?.sculpt)
  o.build = features(input.build).slice(0, 4)
  o.created = !!input.created
  o.owned = Array.isArray(input.owned)
    ? input.owned.filter((k) => typeof k === 'string')
    : []
  const color = (c) => typeof c === 'string' && /^#[0-9a-f]{6}$/i.test(c)
  for (const name of ['hairColor', 'jacket', 'denim', 'eyes', 'tone'])
    if (color(input[name])) o[name] = input[name]
  o.paint = o.paint.map((c, i) =>
    color(input.paint?.[i]) ? input.paint[i] : c,
  )
  o.plate = sanitize(input.plate || '').trim() || 'FRANK'
  o.dark = !!input.dark
  o.shades = !!input.shades
  return o
}
export function studio(renderer, cars, modelIndex, finish, wallet) {
  const el = (id) => document.getElementById(id)
  const dialog = document.createElement('dialog')
  dialog.id = 'styleStudio'
  dialog.setAttribute('aria-label', 'Character and vehicle studio')
  document.body.append(dialog)
  dialog.innerHTML = `<header><strong>WANDERLUST</strong><span id='studioChapter'>CALIFORNIA　 /　 01</span><div><button id="editPerson">Driver</button><button id="editCar">Vehicle</button></div><button id="leaveStyle" aria-label="Cancel changes">×</button></header>
 <main><section><canvas id="styleCanvas" aria-label="3D preview"></canvas>
 <div id="rotateHelp">Drag to rotate</div>
 <div id="angles" aria-label="Preview angles"><button data-angle="0">Front</button><button data-angle="1.570796">Side</button><button data-angle="3.141593">Back</button></div><button id="zoomStyle">Full length</button></section><article><label id="naming">Character name<input id="characterName" type="text" autocomplete="off" placeholder="Enter a name" maxlength="24" required></label><div id="options"></div></article></main>
 <footer><button id="resetStyle">Reset</button><span id="quote" role="status"></span><div><button id="discardStyle">Cancel</button><button id="saveStyle">Apply changes</button></div></footer>`
  const canvas = el('styleCanvas'),
    panel = el('options')
  const scene = new T.Scene(),
    cam = new T.PerspectiveCamera(28, 1, 0.01, 30)
  scene.background = coastalBackdrop(invalidate)
  scene.add(new T.HemisphereLight(0xfff6ed, 0x9ca2b6, 1.2))
  for (const [x, y, z, k, col] of [
    [4, 5, 4, 2.15, 0xfff1e7],
    [-3, 2, -3, 4.2, 0xffd095],
    [-2, 1, 3, 0.94, 0xe5f6ff],
  ]) {
    const light = new T.DirectionalLight(col, k)
    light.position.set(x, y, z)
    scene.add(light)
  }
  const contact = new T.Mesh(
    new T.PlaneGeometry(1, 1),
    new T.MeshBasicMaterial({
      transparent: true,
      depthWrite: false,
      map: paint(128, 128, (c) => {
        const g = c.createRadialGradient(64, 64, 4, 64, 64, 64)
        g.addColorStop(0, '#0f1217dd')
        g.addColorStop(1, '#12152000')
        c.fillStyle = g
        c.fillRect(0, 0, 128, 128)
      }),
    }),
  )
  contact.rotation.x = -Math.PI / 2
  scene.add(contact)
  let first = false,
    shop,
    tab,
    draft,
    car = false,
    near = true,
    yaw = 0,
    model,
    actor,
    dirty = false,
    live = normalize()
  try {
    live = normalize(JSON.parse(localStorage.getItem(key) || '{}'))
  } catch {}
  function bind(o) {
    dress(o)
    cars.forEach((v, i) => v.coat.color.set(o.paint[i]))
    const signature = o.plate + '|' + o.dark
    if (bind.signature !== signature) {
      bind.signature = signature
      bind.image = printPlate(o.plate.trim() || 'FRANK', o.dark)
    }
    const image = bind.image
    const pv = el('plateSample')
    if (pv) pv.getContext('2d').drawImage(image, 0, 0)
  }
  bind(live)
  function render() {
    dirty = false
    if (!dialog.open) return
    for (const b of el('angles').children)
      b.setAttribute(
        'aria-pressed',
        Math.cos(yaw - Number(b.dataset.angle)) > 0.9999,
      )
    const ratio = canvas.clientWidth / Math.max(1, canvas.clientHeight)
    const h = car
      ? near
        ? 0.77
        : Math.max(2.56, 5.65 / ratio)
      : near
        ? 0.539
        : 2.02
    const target = car
      ? near
        ? 0.57
        : 0.83
      : near
        ? draft.gender === 2
          ? 1.634
          : 1.516
        : draft.gender === 2
          ? 0.91
          : 0.85
    const radius = h / (2 * Math.tan((cam.fov * Math.PI) / 360))
    const z = car && near ? 2.18 : 0
    cam.aspect = ratio
    cam.updateProjectionMatrix()
    cam.position.set(
      Math.sin(yaw) * radius,
      target + (car ? (near ? 0.03 : 0.2) : 0.018) * radius,
      z + Math.cos(yaw) * radius,
    )
    cam.lookAt(0, target, z)
    canvas.parentElement.toggleAttribute('data-loading', !car && actor.waiting())
    const obj = car ? cars[model].root : actor.root
    const parent = obj.parent,
      vis = obj.visible
    const pos = obj.position.clone(),
      rot = obj.rotation.clone()
    obj.visible = true
    obj.position.set(0, 0, 0)
    obj.rotation.set(0, 0, 0)
    scene.add(obj)
    contact.scale.set(car ? 3.9 : 1.24, car ? 6.8 : 0.86, 1)
    try {
      renderer.render(scene, cam)
      const src = renderer.domElement
      canvas.dataset.calls = renderer.info.render.calls
      canvas.dataset.triangles = renderer.info.render.triangles
      canvas.width = src.width
      canvas.height = src.height
      canvas.getContext('2d').drawImage(src, 0, 0)
    } finally {
      scene.remove(obj)
      parent?.add(obj)
      obj.position.copy(pos)
      obj.rotation.copy(rot)
      obj.visible = vis
    }
  }
  function invalidate() {
    if (!dirty) {
      dirty = true
      requestAnimationFrame(render)
    }
  }
  function group(title, name, items, colors = false) {
    return (
      '<fieldset class="picker-' +
      name +
      '"><legend>' +
      title +
      '</legend>' +
      (name === 'face' && travellers[draft.gender]
        ? draft.gender === 2
          ? [4, 3, 1]
          : [5, 0, 2]
        : items.map((_, i) => i)
      )
        .map((i) => {
          const v = items[i]
          const val = colors ? v[0] : i,
            label = colors ? v[1] : v
          const line = ['face', 'hair', 'top'].indexOf(name)
          const row = line > 0 && draft.gender === 1 ? line + 2 : line
          const icon =
            line < 0
              ? ''
              : `<i aria-hidden="true" style="background-position:${(i * 100) / 6}% ${row * 25}%"></i>`
          return `<button data-name="${name}" data-style-option="${val}" title="${label}" aria-label="${label}" ${colors ? 'class="swatch" style="--tone:' + val + '"' : ''}>${icon}${colors ? '' : label}</button>`
        })
        .join('') +
      '</fieldset>'
    )
  }
  const finishes = [
    ['#f9fbff', 'Pearl'],
    ['#252c36', 'Graphite'],
    ['#bcbab2', 'Silver'],
    ['#992430', 'Garnet'],
    ['#25527c', 'Pacific blue'],
    ['#275f54', 'Evergreen'],
    ['#d78b44', 'Copper'],
  ]
  function refresh() {
    for (const b of panel.querySelectorAll('[data-name]')) {
      const name = b.dataset.name
      let val = name === 'paint' ? draft.paint[model] : draft[name]
      if (typeof val === 'boolean') val = Number(val)
      b.setAttribute('aria-pressed', String(val) === b.dataset.styleOption)
    }
    const q = quote(live, draft, shop, wallet)
    el('saveStyle').disabled = !q.ok
    el('saveStyle').textContent = first
      ? 'Start journey　→'
      : q.cost
        ? 'Pay ' + money(q.cost)
        : 'Save look'
    el('quote').textContent = q.missing
      ? 'Visit ' +
        (q.missing === 'outlet' ? 'an ' : 'a ') +
        q.missing +
        ' for this change'
      : !q.ok
        ? 'Need ' + money(q.cost - wallet.cash) + ' more'
        : shop
          ? money(wallet.cash) + ' available'
          : q.first
            ? 'First look is on us'
            : 'No charge'
    if (first && q.ok)
      el('quote').textContent = 'Santa Monica　 →　 San Francisco'
    const info = el('fitStatus')
    if (info) {
      const ids = items(draft)
      info.hidden = !shop
      info.textContent = ['top', 'denim', 'shades']
        .filter(
          (k) =>
            ids[k] &&
            (!shop || (shop.kind === 'boutique' ? k === 'top' : k !== 'top')),
        )
        .map(
          (k) =>
            (k === 'top' ? 'Top' : k === 'denim' ? 'Jeans' : 'Shades') +
            ' · ' +
            (live.owned.includes(ids[k]) ||
            Object.values(items(live)).includes(ids[k])
              ? 'owned'
              : q.first
                ? 'free'
                : shop
                  ? money(shop.rates[k])
                  : 'free'),
        )
        .join('    /    ')
    }
    bind(draft)
    invalidate()
  }
  function closet() {
    if (!live.created || shop) return ''
    const labels = [
      'Shell',
      'Crew',
      'Stripe',
      'Varsity',
      'Blazer & slacks',
      'Tank & jeans',
    ]
    const owned = [...new Set([...live.owned, ...Object.values(items(live))])]
    const buttons = owned
      .map((entry, index) => {
        if (!/^(top\/[0-5]\/|denim\/)#[0-9a-f]{6}$/i.test(entry)) return ''
        const [slot, n, tint] = entry.split('/')
        return (
          '<button data-owned="' +
          index +
          '"><i style="background:' +
          (tint || n) +
          '"></i>' +
          (slot === 'top' ? labels[n] : 'Jeans') +
          '</button>'
        )
      })
      .join('')
    return (
      '<details id="closet" open><summary>My wardrobe</summary>' +
      buttons +
      '</details>'
    )
  }
  function controls() {
    el('editPerson').setAttribute('aria-pressed', !car)
    el('editCar').setAttribute('aria-pressed', car)
    el('zoomStyle').textContent = car
      ? near
        ? 'Whole vehicle'
        : 'Plate detail'
      : near
        ? 'Full length'
        : 'Portrait'
    panel.innerHTML = car
      ? `<small>VEHICLE &nbsp; / &nbsp; ${model + 1} OF 4</small><h2>${models[model].name}</h2>` +
        group('Paint', 'paint', finishes, true) +
        '<label for="plateText">Personal plate</label><input id="plateText" type="text" spellcheck="false" maxlength="7" autocomplete="off" placeholder="FRANK"><p>Up to 7 letters, numbers or spaces · All vehicles</p>' +
        group('Plate style', 'dark', ['Classic', 'Legacy']) +
        '<canvas id="plateSample" width="768" height="340"></canvas>'
      : '<small>' +
        (shop
          ? shop.rates.title.toUpperCase() + '   /   ' + money(wallet.cash)
          : first
            ? '01   /   DEPARTURE'
            : 'DRIVER   /   PROFILE') +
        '</small><h2>' +
        (shop ? shop.name : first ? 'Build your character' : 'Your look') +
        '</h2>' +
        (shop
          ? ''
          : '<nav>' +
            ['Identity', 'Hair', 'Wardrobe', 'Sculpt']
              .map(
                (t, i) =>
                  '<button data-style-tab="' +
                  i +
                  '" aria-pressed="' +
                  (tab === i) +
                  '">' +
                  t +
                  '</button>',
              )
              .join('') +
            '</nav>') +
        (tab === 0
          ? group('Gender', 'gender', ['Open', 'Woman', 'Man', 'Nonbinary']) +
            group('Build', 'body', [
              'Classic',
              'Lean',
              'Broad',
              'Curvy',
              'Full',
            ]) +
            group('Face', 'face', [
              'Avery',
              'Jordan',
              'Riley',
              'Kai',
              'Ren',
              'Mina',
            ]) +
            group(
              'Complexion · tint',
              'tone',
              [
                ['#ffffff', 'Natural'],
                ['#ffe7db', 'Rose'],
                ['#fad6af', 'Golden'],
                ['#dfb098', 'Bronze'],
                ['#b67e62', 'Umber'],
                ['#916456', 'Deep'],
              ],
              true,
            ) +
            group(
              'Eyes',
              'eyes',
              [
                ['#241811', 'Espresso'],
                ['#955d29', 'Amber'],
                ['#526644', 'Hazel'],
                ['#557995', 'Blue'],
                ['#919590', 'Silver'],
              ],
              true,
            )
          : tab === 1
            ? group('Hair', 'hair', [
                'Shaved',
                'Bob',
                'Side part',
                'Cap',
                'Long',
                'Layered',
                'Crop',
              ]) +
              group(
                'Hair color',
                'hairColor',
                [
                  ['#221f1e', 'Black'],
                  ['#492f24', 'Brunette'],
                  ['#9c4827', 'Auburn'],
                  ['#ebba80', 'Honey'],
                  ['#d7d5d3', 'Platinum'],
                ],
                true,
              ) +
              (shop
                ? '<p>Cut ' +
                  money(shop.rates.hair) +
                  ' · Color ' +
                  money(shop.rates.hairColor) +
                  '</p>'
                : '')
            : (shop?.kind === 'outlet'
                ? ''
                : group('Layer', 'top', [
                    'Shell',
                    'Crew',
                    'Stripe',
                    'Varsity',
                    'Blazer & slacks',
                    'Tank & jeans',
                  ]) +
                  group(
                    'Fabric color',
                    'jacket',
                    [
                      ['#34455c', 'Navy'],
                      ['#18242b', 'Midnight'],
                      ['#b2402c', 'Paprika'],
                      ['#3b755c', 'Pine'],
                      ['#d18c35', 'Saffron'],
                      ['#735e9e', 'Violet'],
                      ['#c8b6a3', 'Sand'],
                    ],
                    true,
                  )) +
              (shop?.kind === 'boutique'
                ? ''
                : group(
                    'Jeans',
                    'denim',
                    [
                      ['#5c7080', 'Denim'],
                      ['#282936', 'Charcoal'],
                      ['#9aaebe', 'Faded'],
                      ['#ae8f66', 'Khaki'],
                    ],
                    true,
                  ) + group('Eyewear', 'shades', ['None', 'Sunglasses'])) +
              '<p id="fitStatus"></p>' +
              closet())
    if (!car) {
      // A ready-made character comes as one piece: its hair, face and
      // clothes are not options. The generated figure keeps every option.
      const fixed = draft.character !== 'classic'
      if (fixed) {
        // A shop keeps its own tab for when the custom figure is tried on.
        if (!shop) tab = 0
        for (const o of [...panel.children])
          if (!/^(SMALL|H2)$/.test(o.tagName)) o.remove()
      }
      const note = shop
        ? 'This character comes as one piece. Switch to your custom figure to change ' +
          (shop.kind === 'barber' ? 'hair' : 'clothes') +
          ' here.'
        : 'Hair, face and clothes come with this character. Choose Custom figure to build your own.'
      if (!shop && (fixed || tab === 0))
        (panel.querySelector('nav') ?? panel.querySelector('h2')).insertAdjacentHTML(
          'afterend',
          '<fieldset class="picker-character"><legend>Character</legend>' +
            characters
              .map(
                ([k, label]) =>
                  `<button data-character="${k}" aria-pressed="${draft.character === k}">${label}</button>`,
              )
              .join('') +
            '</fieldset>',
        )
      if (fixed)
        panel.insertAdjacentHTML(
          'beforeend',
          `<p id="fixedLook">${note}</p>` +
            (shop
              ? '<button data-character="classic">Use custom figure</button>'
              : ''),
        )
    }
    el('naming').hidden = !!shop || car || tab !== 0
    if (!car && !shop && tab === 0 && draft.character === 'classic') {
      const fit = panel.querySelector('.picker-body')
      fit.insertAdjacentHTML(
        'afterend',
        '<details id="proportions"><summary>Fine-tune proportions</summary><div class="sculpt">' +
          ['Hips', 'Waist', 'Chest', 'Shoulders']
            .map(
              (name, i) =>
                `<label>${name}<input type="range" min="-100" max="100" data-build="${i}" value="${draft.build[i]}"></label>`,
            )
            .join('') +
          '</div></details>',
      )
    }
    if (!car && tab === 3) {
      const nav = panel.querySelector('nav')
      while (nav.nextSibling) nav.nextSibling.remove()
      nav.insertAdjacentHTML(
        'afterend',
        '<div class="sculpt">' +
          traits
            .map(
              (name, i) =>
                `<label>${name}<input type="range" min="-100" max="100" data-trait="${i}" value="${draft.sculpt[i]}"></label>`,
            )
            .join('') +
          '</div><button data-random="1">Shuffle face</button> <button data-random="0">Reset face</button>',
      )
    }
    if (car) {
      const input = el('plateText')
      input.value = draft.plate
      input.oninput = () => {
        input.value = draft.plate = sanitize(input.value)
        refresh()
      }
    }
    refresh()
  }
  function select(vehicle) {
    car = vehicle
    el('angles').hidden = car
    near = !car && tab !== 2
    yaw = car ? -0.58 : -0.13
    controls()
  }
  el('editPerson').onclick = () => select(false)
  el('editCar').onclick = () => select(true)
  const player = el('characterName')
  player.onkeydown = (e) => {
    if (e.key === 'Enter' && !e.isComposing) {
      e.preventDefault()
      el('saveStyle').click()
    }
  }
  player.oninput = () => {
    draft.characterName = player.value.trim()
    player.setCustomValidity('')
  }
  panel.oninput = (e) => {
    const k = e.target.dataset.build
    if (k != null) {
      near = false
      el('zoomStyle').textContent = 'Portrait'
      draft.build[k] = +e.target.value
      dress(draft)
      invalidate()
    }
    const i = e.target.dataset.trait
    if (i != null) {
      draft.sculpt[i] = +e.target.value
      dress(draft)
      invalidate()
    }
  }
  panel.onclick = (e) => {
    if (e.target.dataset.random != null) {
      draft.sculpt = traits.map(() =>
        +e.target.dataset.random ? Math.round(Math.random() * 170 - 85) : 0,
      )
      controls()
      return
    }
    const item = e.target.closest('[data-owned]')
    if (item) {
      const owned = [...new Set([...live.owned, ...Object.values(items(live))])]
      const [slot, n, tint] = owned[+item.dataset.owned].split('/')
      if (slot === 'top') {
        draft.top = +n
        draft.jacket = tint
      } else draft.denim = n
      refresh()
      return
    }
    if (e.target.dataset.character) {
      draft.character = e.target.dataset.character
      dress(draft)
      const oldYaw = yaw
      select(false)
      yaw = oldYaw
      return
    }
    if (e.target.dataset.styleTab != null) {
      tab = +e.target.dataset.styleTab
      panel.scrollTop = 0
      const oldYaw = yaw
      select(false)
      yaw = oldYaw
      return
    }
    const button = e.target.closest('button[data-name]')
    if (!button) return
    const { name, styleOption: choice } = button.dataset
    if (!name) return
    if (name === 'paint') draft.paint[model] = choice
    else draft[name] = choice.startsWith('#') ? choice : +choice
    if (
      name === 'face' ||
      name === 'hair' ||
      name === 'shades' ||
      name === 'eyes'
    ) {
      near = true
      el('zoomStyle').textContent = 'Full length'
    }
    if (name === 'gender' && travellers[draft.gender]) {
      const look = travellers[draft.gender]
      Object.assign(draft, structuredClone(look), { build: [0, 0, 0, 0] })
    }
    if (name === 'gender') {
      near = true
      yaw = -0.13
      controls()
      return
    }
    if (
      name === 'denim' ||
      name === 'top' ||
      name === 'body' ||
      name === 'jacket'
    ) {
      near = false
      el('zoomStyle').textContent = 'Portrait'
    }
    refresh()
  }
  el('angles').onclick = (e) => {
    if (!e.target.dataset.angle) return
    yaw = Number(e.target.dataset.angle)
    invalidate()
  }
  canvas.onpointerdown = (e) => canvas.setPointerCapture(e.pointerId)
  canvas.onpointermove = (e) => {
    if (!canvas.hasPointerCapture(e.pointerId)) return
    yaw += e.movementX * 0.012
    if (car && near) yaw = T.MathUtils.clamp(yaw, -0.59, 0.59)
    invalidate()
  }
  el('zoomStyle').onclick = () => {
    near = !near
    if (car) yaw = near ? 0 : -0.58
    controls()
  }
  el('resetStyle').onclick = () => {
    draft = shop
      ? structuredClone(live)
      : {
          ...normalize(),
          characterName: player.value.trim(),
        }
    controls()
  }
  function leave(save) {
    if (first && !save) return
    if (save && (first || live.characterName) && !draft.characterName) {
      tab = 0
      select(false)
      player.setCustomValidity('Choose a name for your character')
      player.reportValidity()
      return
    }
    let persisted = true
    if (save) {
      const q = quote(live, draft, shop, wallet)
      if (!q.ok || !dialog.open) return
      wallet.cash -= q.cost
      if (q.cost) wallet.receipt = shop.name + ' · ' + money(q.cost)
      live = normalize({ ...draft, owned: q.owned, created: true })
      for (const { root } of cars)
        root.userData.styleRevision = (root.userData.styleRevision || 0) + 1
      try {
        localStorage.setItem(key, JSON.stringify(live))
      } catch {
        persisted = false
      }
    }
    bind(live)
    dialog.close()
    finish(save, persisted)
  }
  el('saveStyle').onclick = () => leave(true)
  el('discardStyle').onclick = el('leaveStyle').onclick = () => leave(false)
  dialog.oncancel = (e) => {
    e.preventDefault()
    leave(false)
  }
  addEventListener('resize', () => {
    if (dialog.open) invalidate()
  })
  addEventListener('castready', () => {
    if (dialog.open) invalidate()
  })
  function launch(v = null, setup = false) {
    first = setup
    dialog.classList.toggle('setup', first)
    player.value = live.characterName
    player.setCustomValidity('')
    shop = v
    tab = !v ? 0 : v.kind === 'barber' ? 1 : 2
    el('editCar').parentElement.hidden = !!shop
    el('editCar').parentElement.style.display = shop ? 'none' : ''
    actor ??= walker()
    actor.pose(1, 0, 0)
    model = modelIndex()
    live.paint = cars.map((v) => '#' + v.coat.color.getHexString())
    draft = structuredClone(live)
    dialog.showModal()
    select(false)
    panel.scrollTop = 0
    if (first) player.focus()
  }
  launch.snapshot = () => structuredClone(live)
  launch.restore = (o) => {
    if (!o) return
    live = normalize({
      ...o,
      characterName: o.characterName || live.characterName,
    })
    bind(live)
    try {
      localStorage.setItem(key, JSON.stringify(live))
    } catch {}
  }
  return launch
}
export function driverLook() {
  try {
    return normalize(JSON.parse(localStorage.getItem(key) || '{}'))
  } catch {
    return normalize()
  }
}
