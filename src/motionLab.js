import * as T from 'three'
import { walker } from './walker'
import { driverLook } from './studio'
import { dress } from './identity'
import { car } from './cars'
import { doorPose } from './boarding'
import { plan, ease } from './rituals'
import { sampleTrack, phaseRate } from './gait'
import clips from './data/stride.json'
import './motionLab.css'

const takes = [
  [
    'Walk',
    1.04,
    'CMU walk',
    'Ankle paths show the recorded stride and the solved motion on level ground.',
  ],
  ['Run', 0.72, 'CMU jog', 'Both feet leave the ground between contacts.'],
  [
    'Sit & sip',
    6,
    'Café stool',
    'Adjust the cushion height to test how the knees and hips adapt.',
  ],
  [
    'Open bottle',
    2.45,
    'Water break',
    'Follow the cap, left wrist and bottle through the first drink.',
  ],
  [
    'Step out',
    2.48,
    'Driver’s door',
    'Watch the lead foot clear the sill before the hips rise.',
  ],
  [
    'Get in',
    2.48,
    'Driver’s door',
    'Inspect the turn, hand placement and final seated pose.',
  ],
  [
    'Stand',
    48,
    'Standing idle',
    'Weight settles on one leg, dwells and shifts while the chest breathes.',
  ],
]
export function motionLab() {
  document.title = 'Motion Lab · Wanderlust'
  document.body.innerHTML = `<div id="motion">
  <div class="mlhead"><strong><em>WANDERLUST</em> &nbsp; / &nbsp; Motion Lab</strong><a href="?">Return to drive &nbsp; ↗</a></div>
  <div class="mlstage"><canvas aria-label="3D movement study"></canvas>
    <div class="mlbar"><div id="mlviews">${['Orbit', 'Side', 'Front', 'Back'].map((a) => '<button>' + a + '</button>').join('')}</div>
    <div id="mlhint">Drag to orbit &nbsp; · &nbsp; Scroll to zoom</div></div>
    <div class="mlkey"><span>●</span> Solved ankles &nbsp; &nbsp; <b>●</b> CMU reference</div>
  </div>
  <div class="mlpanel">
    <small>01 &nbsp; / &nbsp; Movement</small>
    <div id="mltakes">${takes.map(([a]) => '<button>' + a + '</button>').join('')}</div>
    <h2></h2><p></p>
    <div id="mlseat" hidden><label>Seat height <output></output></label><input type="range" min="40" max="62" value="50" aria-label="Seat height"></div>
    <small>02 &nbsp; / &nbsp; Overlays</small>
    <label>Skeleton<input type="checkbox" id="mlbones"></label>
    <label id="mlcompare">Compare ankle paths<input type="checkbox" id="mlpaths" checked></label>
    <small>03 &nbsp; / &nbsp; Joint measurements</small>
    <div class="mlstats"><span></span><span>Left</span><span>Right</span>
    <span>Ankle height</span><output></output><output></output>
    <span>Knee flexion</span><output></output><output></output>
    <span class="mlplant">Stance drift</span><output class="mlplant"></output><output class="mlplant"></output></div>
    <p>Heights measure joint centers above the stage. A straight knee reads 0°. <span class="mlplant">Drift measures forward ankle travel during midstance on flat ground.</span></p>
  </div>
  <div class="mltransport">
  <div><button id="mlback" aria-label="Previous frame">‹</button><button id="mlplay" aria-label="Play or pause">Ⅱ</button><button id="mlnext" aria-label="Next frame">›</button></div>
  <div class="mltime"><input type="range" aria-label="Scrub motion" id="mltime" min="0" max="10000" value="0"><div><output></output><span>60 fps timeline</span></div></div>
  <div id="mlspeed"><button>¼×</button><button>½×</button><button>1×</button></div>
  </div></div>`
  const $ = (s) => document.querySelector('#motion ' + s)
  const stage = $('.mlstage'),
    canvas = $('canvas'),
    renderer = new T.WebGLRenderer({ canvas, antialias: true })
  renderer.setPixelRatio(Math.min(devicePixelRatio, 2))
  renderer.shadowMap.enabled = true
  renderer.shadowMap.type = T.PCFShadowMap
  renderer.toneMapping = T.ACESFilmicToneMapping
  const scene = new T.Scene(),
    camera = new T.PerspectiveCamera(32, 1, 0.02, 60)
  scene.background = new T.Color(0x243342)
  scene.fog = new T.FogExp2(0x243342, 0.115)
  const rig = walker(),
    actor = rig.root,
    look = driverLook(),
    auto = car(3, look.paint[3])
  dress(look)
  scene.add(actor, auto.root, new T.HemisphereLight(0xe8f4ff, 0xfbd5b6, 1.64))
  const key = new T.DirectionalLight(0xffe5cc, 3.1),
    edge = new T.DirectionalLight(0xa9dbff, 3.4)
  key.position.set(-3, 5, 3)
  edge.position.set(3, 2, -4)
  key.castShadow = true
  Object.assign(key.shadow.camera, {
    left: -3,
    right: 3,
    top: 3,
    bottom: -3,
    near: 0.1,
    far: 15,
  })
  key.shadow.mapSize.set(1536, 1536)
  key.shadow.normalBias = 0.005
  key.shadow.bias = -0.00012
  scene.add(key, edge)
  const floor = new T.Mesh(
    new T.PlaneGeometry(60, 60),
    new T.MeshStandardMaterial({ color: 0x293947 }),
  )
  floor.rotation.x = -Math.PI / 2
  floor.receiveShadow = true
  const grid = new T.GridHelper(36, 72, 0x7894a1, 0x445867)
  grid.position.y = 0.005
  grid.material.transparent = true
  grid.material.opacity = 0.45
  grid.material.depthWrite = false
  const stool = new T.Group()
  for (const [r, h, y] of [
    [0.24, 0.08, -0.04],
    [0.04, 0.6, -0.38],
    [0.2, 0.025, -0.68],
  ]) {
    const m = new T.Mesh(
      new T.CylinderGeometry(r, r, h, 48),
      new T.MeshStandardMaterial({ color: y > -0.1 ? 0xb56538 : 0x26343f }),
    )
    m.position.y = y
    m.castShadow = m.receiveShadow = true
    stool.add(m)
  }
  scene.add(grid, floor, stool)
  const point = (name) => rig.bones[name].getWorldPosition(new T.Vector3())
  const chains = [['Hips', 'Spine', 'Spine1', 'Spine2', 'Neck', 'Head']]
  const sides = ['Left', 'Right']
  for (const side of sides)
    chains.push(
      ['Hips', ...['UpLeg', 'Leg', 'Foot', 'ToeBase'].map((x) => side + x)],
      [
        'Spine2',
        ...['Shoulder', 'Arm', 'ForeArm', 'Hand'].map((x) => side + x),
      ],
    )
  const pairs = chains.flatMap((row) =>
    row.slice(1).flatMap((n, i) => [row[i], n]),
  )
  const line = (color, n, segments = false) => {
    const geom = new T.BufferGeometry()
    geom.setAttribute(
      'position',
      new T.BufferAttribute(new Float32Array(3 * n), 3),
    )
    const l = new (segments ? T.LineSegments : T.Line)(
      geom,
      new T.LineBasicMaterial({
        color,
        transparent: true,
        depthTest: false,
        toneMapped: false,
      }),
    )
    l.frustumCulled = false
    l.renderOrder = 21
    scene.add(l)
    return l
  }
  const bones = line(0x81ffda, pairs.length, true)
  const joints = new T.Points(
    bones.geometry,
    new T.PointsMaterial({
      color: 0xffffff,
      size: 0.021,
      transparent: true,
      depthTest: false,
    }),
  )
  joints.frustumCulled = false
  joints.renderOrder = 22
  scene.add(joints)
  const paths = [0, 1, 2, 3].map((i) => line(i < 2 ? 0x81ffda : 0xffbb71, 97))
  let take = 0,
    playing = true,
    u = 0.12,
    speed = 0.5,
    yaw = 0,
    pitch = 0.105,
    distance = 4,
    drag,
    previous = performance.now()
  const duration = () => takes[take][1]
  const active = (sel, n) =>
    Array.from($(sel).children).forEach((b, i) =>
      b.setAttribute('aria-pressed', String(i === n)),
    )
  const view = (i) => {
    yaw = [
      take === 4 || take === 5 ? -1.12 : 0.85,
      take === 4 || take === 5 ? -Math.PI / 2 : Math.PI / 2,
      0,
      Math.PI,
    ][i]
    pitch = i === 0 ? 0.128 : 0.028
    distance = take === 4 || take === 5 ? 5.9 : 4.05
    active('#mlviews', i)
  }
  function pose(k) {
    const t = k * duration(),
      phase = k * Math.PI * 2
    const transfer = take === 4 || take === 5,
      move = take < 2,
      seat = take === 2
    const sit = seat ? ease(k, 0, 0.12) * (1 - ease(k, 0.88, 1)) : 0
    const door = transfer ? doorPose(take === 4 ? k : 1 - k, 1.55) : null
    const kind = seat ? 'coffee' : 'water',
      pct = seat ? (t - 1.55) / 2.9 : k
    const action =
      (take === 3 || seat) && pct >= 0 && pct <= 1
        ? { kind, prop: kind, pct, ...plan(kind, {}) }
        : null
    const height = Number($('#mlseat input').value) / 100
    stool.scale.y = height / 0.69
    stool.position.y = height
    actor.position.set(
      door?.x || 0,
      door ? 0.019 : 0,
      door?.z ?? (seat ? 0.392 * (1 - sit) : 0),
    )
    actor.rotation.y = door ? Math.PI + door.yaw : 0
    const handle = door ? auto.doors(-1, door.open) : null
    rig.pose(
      t,
      move ? phase : 1.55,
      move ? 1 : 0,
      take === 1 ? 1 : 0,
      action,
      seat ? 'coffee' : null,
      false,
      0,
      sit,
      0,
      0,
      null,
      0,
      door ? -door.brace : 0,
      handle,
      0,
      {},
      door,
      height,
    )
    actor.updateMatrixWorld(true)
  }
  function choose(i) {
    take = i
    u = 0.12
    view(0)
    active('#mltakes', i)
    $('h2').textContent = takes[i][2]
    $('p').textContent = takes[i][3]
    $('#mlseat').hidden = i !== 2
    $('#mlcompare').hidden = i >= 2
    auto.root.visible = i === 4 || i === 5
    stool.visible = i === 2
    for (const el of document.querySelectorAll('.mlplant')) el.hidden = i >= 2
    if (i < 2) {
      const travel = [[], []]
      for (let j = 0; j <= 96; j++) {
        pose(j / 96)
        sides.forEach((side, n) => {
          const p = point(side + 'Foot'),
            start = n ? 17 : 13
          const v = (idx) =>
            sampleTrack(clips[i], (j * Math.PI) / 48, start + idx)
          const phase = (j / 96 + (n ? 0 : 0.5)) % 1
          if (phase >= 0.09 && phase <= (i ? 0.16 : 0.42))
            travel[n].push(p.z + (phase * 2 * Math.PI) / phaseRate(i))
          paths[n].geometry.attributes.position.setXYZ(j, p.x, p.y, p.z)
          paths[n + 2].geometry.attributes.position.setXYZ(
            j,
            v(2),
            v(0) + 0.098 * 1.038,
            v(3),
          )
        })
      }
      travel.forEach(
        (arr, n) =>
          (metrics[n + 4].textContent =
            ((Math.max(...arr) - Math.min(...arr)) * 1000).toFixed(1) + ' mm'),
      )
      for (const l of paths) l.geometry.attributes.position.needsUpdate = true
    }
  }
  for (const [id, cb] of [
    ['#mlviews', view],
    ['#mltakes', choose],
    [
      '#mlspeed',
      (i) => {
        speed = [0.25, 0.5, 1][i]
        active('#mlspeed', i)
      },
    ],
  ])
    Array.from($(id).children).forEach((b, i) => (b.onclick = () => cb(i)))
  const pause = (play) => {
    playing = play
    $('#mlplay').textContent = play ? 'Ⅱ' : '▶︎'
  }
  function step(n) {
    pause(false)
    u = (1 + u + n / (duration() * 60)) % 1
  }
  $('#mltime').oninput = (e) => {
    pause(false)
    u = e.target.value / 10000
  }
  $('#mlplay').onclick = () => pause(!playing)
  $('#mlnext').onclick = () => step(1)
  $('#mlback').onclick = () => step(-1)
  window.addEventListener('keydown', (e) => {
    if (
      e.target.tagName === 'INPUT' &&
      e.target.id !== 'mltime' &&
      e.code !== 'Space'
    )
      return
    if (!['Space', 'ArrowLeft', 'ArrowRight'].includes(e.code)) return
    e.preventDefault()
    if (e.code === 'Space') pause(!playing)
    else step(e.code === 'ArrowLeft' ? -1 : 1)
  })
  canvas.onpointerdown = (e) => {
    canvas.setPointerCapture(e.pointerId)
    drag = [e.clientX, e.clientY, yaw, pitch]
  }
  canvas.onlostpointercapture = () => (drag = null)
  canvas.onpointermove = (e) => {
    if (!drag) return
    yaw = drag[2] + (drag[0] - e.clientX) * 0.009
    pitch = T.MathUtils.clamp(
      drag[3] + (e.clientY - drag[1]) * 0.007,
      -0.11,
      1.5,
    )
    active('#mlviews', 0)
  }
  canvas.onwheel = (e) =>
    (distance = T.MathUtils.clamp(
      distance * Math.exp(e.deltaY * 0.001),
      1.2,
      11,
    ))
  new ResizeObserver(() => {
    const w = stage.clientWidth,
      h = stage.clientHeight
    renderer.setSize(w, h, false)
    camera.aspect = w / h
    camera.updateProjectionMatrix()
  }).observe(stage)
  const metrics = document.querySelectorAll('.mlstats output')
  choose(0)
  active('#mlspeed', 1)
  let lastFrame = null
  renderer.setAnimationLoop((now) => {
    if (playing)
      u =
        (u +
          (Math.min(0.1, (now - previous) / 1000) * speed) / duration() +
          1) %
        1
    previous = now
    // A paused inspection needs a frame only when the view or pose changes.
    const state = [
      take,
      u,
      yaw,
      pitch,
      distance,
      canvas.width,
      canvas.height,
      $('#mlseat input').value,
      $('#mlbones').checked,
      $('#mlpaths').checked,
      document.readyState,
    ].join(',')
    if (!playing && lastFrame === state && now > 3000) return
    lastFrame = state
    pose(u)
    const center = new T.Vector3(
      take === 4 || take === 5 ? -1.12 : 0,
      0.97 +
        (take === 3 ? 0.32 : 0) * T.MathUtils.smoothstep(4 - distance, 0, 2),
      0,
    )
    camera.position
      .setFromSphericalCoords(distance, Math.PI / 2 - pitch, yaw)
      .add(center)
    camera.lookAt(center)
    bones.visible = joints.visible = $('#mlbones').checked
    if (bones.visible) {
      pairs.forEach((name, i) =>
        point(name).toArray(bones.geometry.attributes.position.array, 3 * i),
      )
      bones.geometry.attributes.position.needsUpdate = true
    }
    for (const l of paths) l.visible = take < 2 && $('#mlpaths').checked
    $('.mlkey').hidden = !paths[0].visible
    sides.forEach((side, n) => {
      const hip = point(side + 'UpLeg'),
        knee = point(side + 'Leg'),
        ankle = point(side + 'Foot')
      metrics[n].textContent = (ankle.y * 100).toFixed(1) + ' cm'
      metrics[n + 2].textContent =
        Math.round(
          180 - T.MathUtils.radToDeg(hip.sub(knee).angleTo(ankle.sub(knee))),
        ) + '°'
    })
    $('#mlseat output').textContent = $('#mlseat input').value + ' cm'
    $('#mltime').value = u * 10000
    $('.mltime output').textContent =
      (u * duration()).toFixed(2) + ' / ' + duration().toFixed(2) + ' s'
    renderer.render(scene, camera)
  })
}
