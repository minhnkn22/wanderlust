import { excursionExit } from './chargeCourt.js'
import { crestMotion } from './crest.js'
import { slideInput } from './tireForces.js'
import { playerChassis } from './chassisRuntime.js'
import { wheelLimit, rackInput, corner } from './handling.js'
import { routeSites, portalEdge, headroom } from './corridorSites.js'
import { channel as coastalRoad } from './channelRoad.js'
import { streetStart as scenicApproach } from './builder/golden'
import {
  byways,
  bywayFor,
  bywayNav,
  followByway,
  launchByway,
  onByway,
  driveGoal,
} from './cliffDrive.js'
import { cliffWalk, walkChoices } from './cliffWalk.js'
import { bayAudio } from './bayMotion.js'
import { cliffAt, cliffClear, cliffSeat } from './cliffAccess.js'
import { cliffMix } from './cliffMotion.js'
import { strandAt, strandState, strandOut } from './strandWalk.js'
import { advanceCommunity } from './community.js'
import { arrivalCruise, startArrival, stepArrival } from './arrival.js'
import {
  portGoal,
  promenadePlan,
  gap,
  seafrontInn,
  footLine,
} from './promenade.js'
import { pierOutings as cityPiers } from './builder/cityPiers.js'
import { show as pierMenu, shoreMenu, surfMenu, collect } from './portMenu.js'
import { waterfrontAt, waterfronts } from './waterfronts.js'
import {
  coffeeStops,
  coffeeByUid,
  coffeeAt,
  coffeeMix,
  coffeeFloor,
  residentChair,
} from './coffeeStops.js'
import { blockAt, blockStart } from './blockGraph.js'
import { neighborhoodReturn } from './blockReturn.js'
import { blockCues } from './blockCues.js'
import { streetProjection } from './routePosition'
import coastalFrame from './builder/bigSur.json'
import { bedCamera } from './bedCamera'
import {
  lodges,
  nearestLodge,
  nearestPad,
  lodgeInside,
  blockedLodge,
} from './lodges'
import { nextInn, routeClock, sleepLength } from './roadBreak'
import { roadVisits } from './roadVisits'
import { requestDrive } from './mileMenu'
import { spanView } from './viaduct'
import { hasStand } from './strand'
import { roadFeel } from './roadFeel'
import { weightShift } from './performanceClips'
import { travelGuide } from './travelGuide'
import region from './builder/malibu.json'
import {
  parkBlocked,
  vistaPose,
  trailAt,
  trailPlan,
  distance as trailDistance,
} from './reserves'
import { terrainSample, localShore } from './parkGround'
import {
  album,
  pageTarget,
  mealNext,
  findPage,
  snapshotPage,
} from './goldenJournal'
import { collectPage } from './goldenRoute'
import { outingMenu, visit, stops as chapterStops } from './chapter'
import { boardPace, casting, lure } from './outings'
import { buyKit, fitted } from './outfitters'
import { angling, byStand, promenade } from './pier'
import { marineLife } from './marineLife'
import { shoreGear } from './shoreGear'
import { keyGuide } from './keyGuide'
import {
  advanceMealStop,
  openNow,
  hoursLabel,
  regularAt,
  greetLocal,
} from './localLife'
import { placed, roomPoint } from './builder/roomFrame'
import { background } from './background.js'
import { surveyLab } from './plateau'
import { milestones, roadbook, destination as journeyEnd } from './itinerary'
import itinerary from './builder/pacific.json'
import { fieldNotes } from './journal'
import {
  vistaBlock,
  around,
  restSeat,
  remember,
  onWalk,
  scenicGround,
  placesOfInterest,
} from './stops'
import { diningRoom } from './tableService'
import { served } from './dining'
import { account, accountKey, milestoneReached } from './profiles'
import { parkingPath, stepParking, parkedIn, parkingSpace } from './parking'
import { pushAside, slide, glideAlongRail, easePast, brushPast, impactResponse } from './rightOfWay'
import { roofAt, roofProfile } from './roofProfile.js'
import { prologue } from './opening'
import { showLedger } from './ledger'
import { cafeMenu } from './cafeUI'
import {
  inCity,
  exitPoint,
  highwayReturn,
  townPath,
  startTown,
  stepTown,
  smooth,
} from './townDrive'
import { junction, approachLine } from './junction'
import { courierPack } from './courier'
import { offer, handOff } from './livelihood'
import { goods, money } from './goods'
import { moveStack, curb, payMeter, timeLeft } from './travelLife'
import { frameMeter } from './frameMeter'
import { leap } from './leap'
import { walkPath } from './footGuide'
import { sleep } from './rest'
import { landingSpray } from './landing'
import { clearanceHit, arc, planReturn, manoeuvre } from './recovery'
import { motionLab } from './motionLab'
import { wardrobeLab } from './wardrobeLab'
import {
  worldAt,
  landing,
  localAt,
  doorPose,
  approachPath,
  walkIn,
} from './boarding'
import { consumable, startSmoke, endSmoke } from './rituals'
import { suspension, studCrossings } from './suspension'
import { districtBlocked, origin, sandSeat, sites } from './corridor'
import { studio } from './studio'
import { phaseRate } from './gait'
import { bodyAt, occupied, yieldSpeed, steps as footMotion } from './foot'
import { highBeams, modes } from './illumination'
import { reflections } from './reflections'
import { coverage } from './survey'
import { slopePace } from './terrain'
import { surf } from './tide'
import { surveySound } from './surfSound.js'
import { beachReach, throughGate, swellAt, surfMix } from './swell'
import { footprints } from './footprints'
import { approachPlan, canEnter, exitPlan } from './sideReturn.js'
import { facadeBlocked } from './architecture'
import {
  onPier,
  approach,
  pierSeat,
  pierPoint,
  byCafe,
  pierStation,
} from './pier'
import { advanceBlades, directionGear, driverSeat, wiperModes } from './cabinSystems.js'
import { cabinMenu } from './cabinControls'
import { interior } from './interior'
import { ridge, highlandStart } from './highland'
import { trafficStep, resetFlow, mainLane, passingLane, stallClock } from './traffic'
import { townNodes, branchAt } from './townNetwork.js'
import { roadControls } from './junctionCycle'
import { reduced } from './crowdDetail'
import { indicators } from './signals'
import { photography } from './film'
import { market, orderLabel } from './market'
import { accelerate, maxCruise } from './powertrain'
import { brand } from './roadside'
import { consoleUI } from './console'
import { walker } from './walker'
import { kiosk, nearestStop } from './services'
import { trackingRig, photograph } from './tracking'
import { wheelSpray } from './spray'
import { drivingLights } from './environment'
import { scanDetail } from './finishes.js'
import { treeDetail } from './treeCards.js'
import './style.css'
import { classic } from './main'
import { fingers, touchControls, wheel } from './touch.js'
import * as T from 'three'
import { car, models, streetCar, groundShadow } from './cars'
import { sky } from './sky'
import { el, toast } from './hud'
import { chargingLead } from './charger'
import { reel } from './reel'
import { sound, toggle, cue, captureAudio } from './sound'
import { district, closest } from './district'
import { along, project, highwayWorld, length, railSpan } from './coast'
import { districts } from './builder'
import { prepare, hints, instruments } from './interface'
import {
  newTrip,
  engage,
  cruise,
  roadLimit,
  tick,
  stationDistance,
  service,
} from './journey'
import {
  places,
  endpoints,
  distance,
  directions,
  guideRoute,
  serviceTarget,
} from './navigation'
import { dashboard, tripHUD, planner } from './tripUI'

if (new URLSearchParams(location.search).get('lab') === 'tokyo') surveyLab()
else if (new URLSearchParams(location.search).get('lab') === 'human')
  motionLab()
else if (new URLSearchParams(location.search).get('lab') === 'wardrobe')
  wardrobeLab()
else if (new URLSearchParams(location.search).get('lab') === 'rocketbox')
  import('./rocketboxLab.js').then((m) => m.rocketboxLab())
else if (new URLSearchParams(location.search).has('classic')) {
  classic()
  el('panel')
    .querySelector('article')
    .insertAdjacentHTML(
      'beforeend',
      '<a style="display:block;color:white;margin-top:16px" href=".">Return to California</a>',
    )
} else explore()

function explore() {
  prepare()
  const renderer = new T.WebGLRenderer({
    antialias: true,
    powerPreference: 'high-performance',
  })
  const meter = frameMeter(renderer)
  renderer.shadowMap.enabled = true
  renderer.shadowMap.type = T.PCFShadowMap
  el('game').appendChild(renderer.domElement)
  const scene = new T.Scene(),
    camera = new T.PerspectiveCamera(54, 1, 0.065, 1100)
  const serviceRoot = new T.Group()
  scene.add(serviceRoot)
  const deckService = diningRoom(serviceRoot)
  const light = sky(scene, renderer, true)
  const spring = leap(),
    dust = landingSpray(scene)
  let touchdown = false
  const tracks = footprints(scene)
  let shoreFoot = null
  const outing = { cast: null, ride: null }
  function stow() {
    outing.cast = outing.ride = null
  }
  function hiking() {
    if (!parked || area.id !== 'route') return
    const r = trailAt(parked.s)
    if (!r) return
    const a = around(p, along)
    if (!a || a.x > -6 || (Math.abs(a.z) > 20 && a.x > -19)) return
    return {
      r,
      end: trailDistance(p, r.points.at(-1)) < 5,
      back: trailDistance(p, parked) > 15,
      stop: a.spot,
    }
  }
  function launchStop(stop) {
    if (transfer || store.action || trip.charging)
      return toast('Finish your current stop first')
    const q = stop.target
    if (stop.activity === 'pier') {
      disengage()
      trip.destination = trip.nav = null
      startDream()
      return
    }
    jump(q.id, q.s, false, false, q.venue, q)
    if (stop.activity === 'view') {
      const road = along(q.s)
      parked = {
        ...p,
        ...worldAt(road, -9, -5.9),
        angle: road.angle + Math.PI,
        speed: 0,
      }
      Object.assign(p, worldAt(road, -13.3, 1.5), {
        angle: road.angle + Math.PI / 2,
        speed: 0,
      })
      facing = p.angle
      pitch = -0.09
      intro = 0
      hints(true)
    }
    if (stop.activity === 'beach') {
      const road = along(q.s)
      const at = worldAt(road, -10.7, 0)
      if (valid(at.x, at.z, 0.27)) {
        parked = {
          ...p,
          ...worldAt(road, -8.23, 4),
          angle: road.angle + Math.PI,
          speed: 0,
        }
        Object.assign(p, at, { angle: road.angle + Math.PI / 2, speed: 0 })
        facing = p.angle
        pitch = -0.09
        intro = 0
        hints(true)
      }
    }
    toast(stop.tip, 6300)
  }
  function openAlbum() {
    open('journal')
    album(el('window'), pack, area.id, p, trip, choose, close)
  }
  function explore() {
    open('chapter')
    outingMenu(
      el('window'),
      visits,
      pack,
      choose,
      launchStop,
      close,
      pacificDrive,
      p.s,
      (v) => visitCoffee(v, trip.hour),
      (v, spot) => visitWaterfront(v, trip.hour, false, spot),
      (spot, id) => visitDrive(spot, trip.hour, bywayFor(id)),
      (site, spot) => visitPier(site, spot, trip.hour),
      openAlbum,
    )
  }
  function atPort() {
    if (parked && area.id === 'route' && !strandAt(p))
      return waterfrontAt(p.x, p.z)
  }
  function castAngle() {
    if (strandAt(p)) return null
    return waterfrontAt(p.x, p.z)?.cast ?? angling(p)
  }
  function activity(code) {
    if (!parked || seat || footPilot || transfer || store.action || spring.air)
      return
    const at =
      area.id === 'route' ? castAngle() : (area.boardwalk?.castAt(p) ?? null)
    if (outing.ride) {
      stow()
      return toast('Equipment returned')
    }
    if (code === 'KeyK') {
      if (
        outing.cast ||
        shoreFoot?.depth > 0 ||
        area.plan?.locate(p.x, p.z)?.inside ||
        at !== null
      )
        return toast('Find open, dry ground to ride')
      outing.ride = 'bike'
      cue('bell')
      return toast('WASD to cycle · Shift to sprint · K to dismount')
    }
    if (outing.cast) {
      if (lure(time, outing.cast) === 'bite') {
        pack.releases = (pack.releases || 0) + 1
        toast(
          'Released a ' + outing.cast.fish + ' · ' + pack.releases + ' catches',
        )
        cue('arrive')
      } else toast('Line retrieved · Try again with J')
      stow()
      return
    }
    if (at !== null) {
      facing = p.angle = at
      pitch = -0.16
      cue('cast')
      outing.cast = casting(time, Math.random, region.fish)
      outing.cast.delay *= fitted(pack, region.outfitter, 'delay')
      outing.cast.window = 1.65 * fitted(pack, region.outfitter, 'bite')
      return toast('Watch the float · Reel with J when it dips')
    }
    if (shoreFoot?.offset >= -1) {
      outing.ride = 'board'
      return toast(
        'WASD to ride · Shift to paddle harder · J to return your board',
      )
    }
    toast('Try J in the shallows or on the pier')
  }
  function beachState() {
    const qBeach = parked && area.id === 'route' && strandAt(p)
    if (qBeach) return strandState(qBeach, p, area, time, trip.rain || 0)
    if (
      !parked ||
      area.id !== 'route' ||
      !beachReach(p.s) ||
      waterfrontAt(p.x, p.z)
    )
      return null
    const q = project(p.x, p.z, p.s)
    if (q.side >= 0 || q.d < 7) return null
    const floor = area.height(p.x, p.z)
    const offset = surf(p.x, p.z)
    const wave = swellAt(p.x, p.z, offset, time, trip.rain || 0)
    const depth = wave.height - 2.4 - floor
    const swim = offset > 3.3
    return {
      floor,
      depth,
      offset,
      swim,
      phase: wave.phase,
      surface: wave.height - 2.4,
      height: area.height,
      press: area.press,
    }
  }
  const shadowForward = new T.Vector3()
  let present = photography(renderer)
  let quality = 1,
    economyMode = false
  function resize() {
    renderer.setPixelRatio(Math.min(fingers ? 1 : 1.3, devicePixelRatio) * quality)
    renderer.setSize(innerWidth, innerHeight)
    camera.aspect = innerWidth / innerHeight
    camera.updateProjectionMatrix()
  }
  resize()
  addEventListener('resize', resize)
  const areas = {},
    keys = new Set(),
    cars = models.map((_, i) => car(i))
  for (const ride of cars) ride.groundShadow = groundShadow(ride.root)
  const roofs = cars.map(({ root }) => roofProfile(root))
  const reflectors = cars.map((car) => studCrossings(car.wheels))
  let impacts = []
  const tires = cars.map((car) => roadFeel(car.wheels))
  const chassis = playerChassis(models,cars)
  const springs = cars.map((car) => suspension(car.wheels))
  scene.userData.capture = reflections(renderer, cars[3].root)
  const lead = chargingLead(scene)
  const inside = interior(scene)
  let bump = 0,
    pitchVelocity = 0,
    rollVelocity = 0,
    pitchLoad = 0,
    rollLoad = 0,
    lastSpeed = 0,
    prevAngle = 0,
    pitchView = 0

  const rig = trackingRig()
  let captureNext = false,
    lens = false,
    lensAngle = 42
  let tableView = null
  let lastView = null
  let connected = false
  const gait = footMotion()
  let turnLean = 0,
    effort = 0,
    lastPace = 0,
    running = 0,
    lookBack = 0,
    seat = null,
    seated = 0
  const avatar = walker(),
    deliveryBag = courierPack(avatar.bones.Spine2)
  scene.add(avatar.root)
  const gear = shoreGear(avatar),
    pods = marineLife(scene, region.pods, along)
  let stride = 0,
    phase = 0,
    facing = 0
  const trip = newTrip(),
    pack = {
      food: 2,
      water: 3,
      meal: 0,
      coffee: 0,
      sips: 0,
      cash: 5000,
      visits: {},
    }
  const p = { x: 4.6, z: 0, angle: 0, speed: 0, s: 0 }
  const { clamp, damp } = T.MathUtils
  let pedestrian,
    area,
    parked = null,
    ride = cars[3],
    model = 3,
    heading = 0,
    steer = 0,
    view = 0,
    yaw = 0,
    pitch = 0,
    orbit = 0,
    drag = false
  let assistBlend = 0,
    coastRelease = 0,
    manualThrust = 0
  let panorama = 0,
    panStart = 0,
    panTilt = 0
  let footPilot = null
  let transfer = null
  const flight = crestMotion(ridge.grade)
  const air = flight.state
  let slipping = false, scrub = 0, slidePower = 0, impactYaw = 0, resumeOnLanding = false
  let modal = '',
    time = 0,
    boost = 0,
    morning = false,
    bob = 0,
    intro = 0.205,
    visits = {},
    current,
    previous = performance.now(),
    refresh = 0
  const driver = { player: true }
  const signalAhead = roadControls(townNodes)
  const turnLamps = cars.map((c, i) => indicators(c.root, i))
  let signalUntil = 0,
    blinkLit = false,
    nextImpact = 0
  const traffic = Array.from({ length: 12 }, (_, i) => {
    const { root, animate, roof } = streetCar(
      i % 3,
      [
        0x315360, 0xeee9df, 0xbf3026, 0x672a38, 0x43484e, 0x8b929c, 0xadacad,
        0x27353e, 0xeff2f2, 0xc4a77d, 0x677c7c, 0x1c2935,
      ][i],
    )
    scene.add(root)
    return {
      root,
      roof,
      base: root.geometry,
      mass: models[i % 3].chassis.mass,
      i,
      animate,
      sign: i % 2 === 0 ? -1 : 1,
      desired: [24, 20, 27, 29, 22, 25, 30, 21, 25, 27, 23, 32][i],
    }
  })
  scene.add(ride.root)
  const roadLights = [...cars, ...traffic].map((v, i) =>
    drivingLights(v.root, i),
  )
  const spray = wheelSpray(scene, traffic.length + 1)
  const store = market(
    trip,
    pack,
    p,
    open,
    close,
    () => {
      boost = time + 120
    },
    handover,
  )
  const visitsOnRoad = roadVisits(
    trip,
    pack,
    p,
    store,
    along,
    open,
    close,
    hotelSleep,
    () => seafrontInn(atPort()?.shop, p),
  )
  renderer.domElement.ondblclick = () => {
    finishTransfer()
    if (parked) {
      p.angle = facing
      pitch = -0.134
    }
    intro = 0
    rig.reset()
    orbit = pitchView = 0
  }
  const saveKey = accountKey('coastline.trip.v1')
  const progressKey = accountKey('wanderlust.progress.v1')
  let pendingSave = false,
    nextSave = 0,
    leaving = false,
    unavailable = false,
    opening = null,
    creating = false,
    startFilm = null
  const normalStart = !location.search || location.search === '?morning'
  let progress = {}
  try {
    progress = JSON.parse(localStorage.getItem(progressKey)) || {}
  } catch {
    unavailable = true
  }
  const stamps = new Set(Array.isArray(progress.stamps) ? progress.stamps : [])
  function snapshotTrip() {
    const { hour, food, water, comfort, tanks, destination, mileage } = trip
    return {
      roadRevision: 3,
      roomRevision: 2,
      area: area.id,
      car: parked || p,
      foot: parked ? { ...p, facing, pitch, seat } : null,
      model,
      paint: cars.map((car) => car.coat.color.getHex()),
      pack,
      style: customize.snapshot(),
      visits,
      trip: {
        smoking: trip.smoking,
        cig: trip.cig,
        density: trip.density,
        limit: trip.limit,
        weather: trip.weather,
        hour,
        food,
        water,
        comfort,
        energy: trip.energy,
        caffeine: trip.caffeine || 0,
        tanks,
        destination,
        mileage,
      },
    }
  }
  function saveTrip() {
    if (parked && (spring.air || spring.perch)) {
      el('saveTrip').textContent = 'Step onto the ground to save'
      return
    }
    const snapshot = snapshotTrip()
    try {
      localStorage.setItem(saveKey, JSON.stringify(snapshot))
      el('loadTrip').disabled = false
      el('saveTrip').textContent = 'Saved on this device'
      // A browser quit can skip pagehide. Keep normal resume current even
      // when the player quits from this menu before the next timed save.
      autosave()
    } catch {
      el('saveTrip').textContent = 'Storage unavailable'
    }
  }
  function loadTrip(source) {
    try {
      const saved = source?.roadRevision
        ? structuredClone(source)
        : JSON.parse(localStorage.getItem(saveKey))
      if (
        !saved ||
        (saved.area !== 'route' && !districts.has(saved.area)) ||
        !cars[saved.model] ||
        !Number.isFinite(saved.car.s + saved.car.x + saved.car.z)
      )
        throw Error('Invalid save')
      disengage()
      const oldHighway = saved.area === 'route' && !saved.roadRevision
      if (oldHighway && saved.car.s > 21350) saved.car.s += 37.21
      if (oldHighway && saved.car.s > 12800 && saved.car.s <= 21350) {
        const a = along(saved.car.s)
        const heading =
          a.angle + (Math.cos(saved.car.angle - a.angle) < 0 ? Math.PI : 0)
        Object.assign(saved.car, {
          angle: heading,
          x: a.x + mainLane * Math.cos(heading),
          z: a.z - mainLane * Math.sin(heading),
        })
      }
      if (
        saved.area === 'route' &&
        (saved.roadRevision || 0) < 3 &&
        ridge.active(saved.car.s) &&
        !saved.foot
      ) {
        const a = along(saved.car.s),
          pos = project(saved.car.x, saved.car.z, saved.car.s)
        if (
          pos.d > ridge.width(saved.car.s) - 1.1 &&
          pos.d < 6.6 &&
          !ridge.bay(saved.car.s, pos.side)
        ) {
          Object.assign(saved.car, worldAt(a, pos.side * ridge.centre(a.s), 0))
        }
      }
      go(saved.area, saved.car.s)
      // Keep a previously saved indoor pose relative to the old frontage.
      if ((saved.roomRevision ?? 0) < 2 && saved.foot) {
        for (const v of area.plan?.venues ?? []) {
          if (!v.court?.previousFront) continue
          const old = saved.roomRevision
            ? v.court.priorCourt
            : v.court.previousFront
          if (!old) continue
          const [x, z] = old
          const [u, t] = roomPoint({ ...v, x, z }, saved.foot.x, saved.foot.z)
          if (
            saved.roomRevision &&
            saved.foot.seat?.patio &&
            saved.foot.seat?.table?.uid === v.uid
          ) {
            const previous = saved.foot.seat
            const candidates = v.seats.filter((s) => s.patio)
            const dist = (s) => Math.hypot(s.x - previous.x, s.z - previous.z)
            const next = candidates.sort((a, b) => dist(a) - dist(b))[0]
            if (next) {
              saved.foot.x += next.x - previous.x
              saved.foot.z += next.z - previous.z
              Object.assign(previous, next)
            }
            continue
          }
          if (saved.roomRevision && u < 0 && u >= -8.3 && Math.abs(t) <= 8) {
            // The old forecourt extended under the new building.
            const clear = placed(v, -0.85, 0)
            Object.assign(saved.foot, clear)
            continue
          }
          if (u < 0 || u > 12 || Math.abs(t) > 8) continue
          for (const item of [
            saved.foot,
            saved.foot.seat,
            saved.foot.seat?.table,
          ]) {
            if (item) {
              item.x += v.x - x
              item.z += v.z - z
            }
          }
        }
      }
      Object.assign(
        trip,
        { cig: null, smoking: false, energy: 95, caffeine: 0 },
        saved.trip,
        {
          nav: null,
        },
      )
      trip.tanks[3] ??= 78
      trip.charging = null
      Object.assign(
        pack,
        {
          roomKey: null,
          keepsakes: {},
          album: {},
          postcards: {},
          tastings: {},
          locals: null,
          job: null,
          trunks: {},
          meter: null,
          servings: {},
          tips: 0,
          journal: {},
          tripEnd: null,
          orderNumber: 0,
          cafes: {},
          roadPay: 0,
          earned: 0,
          deliveries: 0,
          sips: 0,
          ml: 0,
          bites: 0,
          boardMeters: 0,
          releases: 0,
          dolphinPhotos: 0,
          held: saved.pack.sips ? 'coffee' : null,
        },
        saved.pack,
      )
      customize.restore(saved.style)
      visits = saved.visits
      scene.remove(ride.root)
      model = saved.model
      trip.limit = Math.min(trip.limit, maxCruise(models[model]))
      ride = cars[model]
      scene.add(ride.root)
      cars.forEach((car, i) =>
        car.coat.color.set(saved.paint[i] ?? models[i].color),
      )
      Object.assign(p, saved.car, { speed: 0 })
      if (area.plan) p.s = area.plan.station
      const destination = districts.get(trip.destination?.id)
      if (destination) trip.destination.s = destination.station
      advanceMealStop(trip, pack, mealNext(trip.destination, journeyEnd))
      orient()
      if (saved.foot && Number.isFinite(saved.foot.x + saved.foot.z)) {
        parked = { ...p }
        const { facing: dir, pitch: look, seat: place, ...body } = saved.foot
        Object.assign(p, body)
        if (area.plan) p.s = area.plan.station
        facing = dir
        pitch = look
        seat = place
        seated = seat ? 1 : 0
        hints(true)
        area.update(p, false)
      }
      toast(parked ? 'Trip restored · on foot' : 'Trip restored · parked')
    } catch {
      el('loadTrip').textContent = 'Save unavailable'
    }
  }
  function trackStops() {
    for (const stop of milestones) {
      if (stamps.has(stop.id) || !milestoneReached(stop, area.id, p, pack))
        continue
      stamps.add(stop.id)
      pendingSave = true
    }
  }
  function autosave() {
    if (!normalStart || leaving || opening || creating) return
    trackStops()
    const busy =
      transfer ||
      store.action ||
      spring.air ||
      spring.perch ||
      recovery ||
      town?.slot
    nextSave = time + 12
    pendingSave = !!busy
    try {
      if (!busy) progress.snapshot = structuredClone(snapshotTrip())
      progress.stamps = [...stamps]
      localStorage.setItem(progressKey, JSON.stringify(progress))
      unavailable = false
    } catch {
      unavailable = true
    }
  }
  addEventListener('pagehide', autosave)
  function checkpoints() {
    trackStops()
    if (!progress.snapshot || pendingSave) autosave()
    const latest = progress.snapshot
    open('checkpoints')
    showLedger(el('window'), {
      stops: milestones,
      characterName: customize.snapshot().characterName,
      stamps,
      latest,
      unavailable: unavailable || !normalStart,
      travel,
      close,
      resume: () => loadTrip(latest),
      visit(stop, saved) {
        const t = stop.target
        if (!saved)
          return choose(
            stop.rule === 'order' ? { ...t, onward: true } : t,
            false,
          )
        jump(t.id, t.s, false, !!t.pier, t.venue, t)
        if (stop.rule === 'home') {
          const v = area.plan.venues.find((v) => v.uid === t.venue)
          settleIn(v)
          trip.destination = {
            ...places.find((q) => q.venue === itinerary.firstStop.venue),
            onward: true,
          }
          advanceMealStop(trip, pack, mealNext(trip.destination, journeyEnd))
        } else if (!t.finish) trip.destination = journeyEnd
        toast(t.name + ' · Checkpoint')
        autosave()
      },
      switchProfile(action, value) {
        autosave()
        if ((unavailable || pendingSave) && normalStart && action !== 'remove')
          throw Error(
            unavailable
              ? 'Browser storage unavailable.'
              : 'Finish the current action first.',
          )
        account.manage(action, value)
        leaving = true
        if (location.search) location.search = ''
        else location.reload()
      },
    })
  }
  function settleIn(v) {
    if (!v.parking) parked.z = v.z
    Object.assign(p, placed(v, v.spawnDepth ?? 3.35, 0), {
      angle: v.yaw + Math.PI / 2,
    })
    facing = p.angle
    pitch = -0.096
  }
  el('pauseKeys').insertAdjacentHTML(
    'afterend',
    '<button id="allTrips">Checkpoints &amp; players</button>',
  )
  el('allTrips').onclick = checkpoints
  el('resume').insertAdjacentHTML(
    'beforebegin',
    '<div class="saveRow"><button id="saveTrip">Save trip</button><button id="loadTrip" disabled>Load trip</button></div>',
  )
  el('saveTrip').onclick = saveTrip
  el('loadTrip').onclick = loadTrip
  try {
    el('loadTrip').disabled = !localStorage.getItem(saveKey)
  } catch {}
  function close() {
    keys.clear()
    drag = false
    modal = ''
    refresh = -1
    el('window').hidden = el('panel').hidden = true
    el('window').classList.remove('coffeehouse', 'dayMenu')
    document.activeElement.blur()
    previous = performance.now()
  }
  function open(type) {
    el('hud').classList.remove('cinema')
    close()
    modal = type
    if (type === 'pause') {
      roadsideStories.suspend()
      sound(0, true, false)
    }
    el(type === 'pause' ? 'panel' : 'window').hidden = false
  }
  let detour = null
  let dockDrive = null,
    activeRide = null,
    walkPortAfterExit = null
  let recovery = null
  const stall = stallClock()
  function cancelReturn() {
    stall.reset()
    recovery = null
    renderer.domElement.style.opacity = ''
  }
  function recover(reason) {
    if (!recovery) recovery = { reason, elapsed: 0, delay: 0.22, tries: 0 }
    recovery.path = null
    recovery.plan = null
    recovery.approach = recovery.waiting = false
    trip.thrust = trip.yawRate = 0
    trip.signal = 2
    driver.following = false
    stall.reset()
  }
  const bumper = (v) => ({
    x: v.root.position.x,
    z: v.root.position.z,
    angle: v.root.rotation.y,
  })
  const blockedByCar = (q) =>
    traffic.some(
      (v) => v.enabled && v.root.visible && clearanceHit(q, bumper(v)) > 0,
    )
  function bodyClear(q) {
    for (const z of [0, 1.38, -1.38]) {
      const b = worldAt(q, 0, z)
      if (!valid(b.x, b.z, 1.02)) return false
    }
    return true
  }
  function finishReturn(lane = mainLane) {
    cancelReturn()
    trip.thrust = trip.yawRate = 0
    resetFlow(driver, p.s, Math.abs(p.speed))
    driver.lane = driver.target = lane
    driver.following = true
    driver.sign = trip.dir
    heading = p.angle
    trip.signal = 0
    toast('Lane clear · Cruise resumed')
  }
  // If the car is physically fenced in, recover to a nearby verified gap.
  // Fade the scene and keep the destination, weather, vehicle and clock.
  function relocate(r, dt) {
    r.fade += dt
    canvas.style.opacity = String(clamp(1 - r.fade / 0.36, 0, 1))
    if (r.fade < 0.39) return
    for (let step = 0; step <= 120; step++) {
      const s = p.s + trip.dir * 7 * Math.ceil(step / 2) * (step % 2 ? 1 : -1)
      if (
        s < 8 ||
        s > length - 8 ||
        (step < 40 &&
          trip.destination &&
          (trip.destination.s - s) * trip.dir < 3)
      )
        continue
      const road = along(s)
      const angle = road.angle + (trip.dir < 0 ? Math.PI : 0)
      const next = {
        ...worldAt({ ...road, angle }, ridge.centre(s, mainLane), 0),
        s,
        angle,
        speed: 0,
      }
      if (
        !bodyClear(next) ||
        blockedByCar(next) ||
        traffic.some((v) => {
          if (!v.enabled || v.sign !== trip.dir) return false
          const gap = (v.d - s) * trip.dir
          return gap < 17 && gap > -Math.max(13, v.speed * 1.6)
        })
      )
        continue
      Object.assign(p, next)
      yaw = prevAngle = p.angle
      finishReturn()
      canvas.animate?.([{ opacity: 0 }, { opacity: 1 }], { duration: 420 })
      toast('Roadside recovery · Cruise resumed')
      return
    }
    if (r.fade > 1.3) {
      canvas.style.opacity = ''
      r.fade = 0
      r.tries++
      toast('Waiting for a clear road')
    }
  }
  function returnStep(dt) {
    const r = recovery
    r.elapsed += dt
    if (r.fade != null) {
      relocate(r, dt)
      return
    }
    if (!r.plan) {
      const old = p.speed
      p.speed = Math.sign(old) * Math.max(0, Math.abs(old) - 8.5 * dt)
      const q = arc(p, 0, (old + p.speed) * dt * 0.5)
      if (bodyClear(q) && !blockedByCar(q)) {
        Object.assign(p, q)
        p.s = project(q.x, q.z, p.s).s
      } else p.speed = 0
      if (p.speed) return
      if ((r.delay -= dt) > 0) return
      const hit = branchAt(p.s, p.x, p.z, 1.2)
      const side = hit && hit.d > 11.5 && project(p.x, p.z, p.s).d > 7
      // A car on a side street can project several metres upstream. Reserve
      // the actual junction, and let cars already in the crossing clear it.
      if (side) r.crossing = hit.n.s
      if (side && hit.d <= 16.45 && !canEnter(hit, time)) {
        r.waiting = true
        r.elapsed = 0
        return
      }
      r.gap = r.waiting = false
      if (++r.tries > 3 || r.elapsed > 13) {
        r.fade = 0
        return
      }
      const obstructed = (lane) =>
        traffic.some((v) => {
          if (!v.enabled || v.sign !== trip.dir) return false
          const gap = (v.d - p.s) * trip.dir
          return Math.abs(v.lane - lane) < 2.33 && gap > -5 && gap < 19
        })
      r.lane =
        obstructed(mainLane) && !obstructed(passingLane)
          ? passingLane
          : mainLane
      const district = !side && blockAt(p.x, p.z, 1.65)
      if (district) {
        const result = neighborhoodReturn(
          p,
          district,
          trip.dir,
          bodyClear,
          blockedByCar,
        )
        if (result) {
          r.path = result
          r.plan = result.plan
          r.approach = true
        }
      } else if (side && hit.d > 16.45) {
        r.plan = approachPlan(p, hit, bodyClear, blockedByCar)
        r.approach = !!r.plan
      } else if (side) {
        r.plan = exitPlan(
          p,
          hit,
          trip.dir,
          bodyClear,
          blockedByCar,
          ridge.centre(hit.n.s, r.lane),
        )
      } else
        r.plan = planReturn(
          p,
          along(p.s),
          trip.dir,
          bodyClear,
          blockedByCar,
          ridge.centre(p.s, r.lane),
        )
      if (!r.plan) {
        if (
          side &&
          hit.d <= 16.45 &&
          r.elapsed < 12 &&
          exitPlan(
            p,
            hit,
            trip.dir,
            bodyClear,
            () => false,
            ridge.centre(hit.n.s, r.lane),
          )
        ) {
          r.tries--
          r.delay = 0.5
          r.gap = true
          return
        }
        if (r.tries >= 2) r.fade = 0
        r.delay = 0.54
        return
      }
    }
    const piece = r.plan[0]
    if (r.pause > 0) {
      r.pause -= dt
      steer = damp(
        steer,
        clamp(Math.atan(piece.k * 2.89) / 0.415, -1, 1),
        9,
        dt,
      )
      return
    }
    trip.signal = piece.gear < 0 ? 2 : Math.sign(-piece.k)
    const curvature = manoeuvre(p, r.plan, dt, r.path ? 10.75 : 4.3)
    if (r.plan.length && r.plan[0].gear !== piece.gear) r.pause = 0.37
    p.s =
      cliffAt(p.x, p.z)?.site.s ??
      blockAt(p.x, p.z, 3)?.s ??
      project(p.x, p.z, p.s).s
    steer = damp(
      steer,
      clamp(Math.atan(curvature * 2.89) / 0.415, -1, 1),
      12,
      dt,
    )
    heading = p.angle
    if (!r.plan.length) {
      if (r.approach) {
        if (r.path) {
          p.s = r.path.gate.n.s
          r.path = null
        }
        r.approach = false
        r.tries = r.elapsed = 0
        r.plan = null
        r.delay = 0.37
        return
      }
      const here = along(p.s),
        dir = trip.dir
      const lateral =
        ((p.x - here.x) * Math.cos(here.angle) -
          (p.z - here.z) * Math.sin(here.angle)) *
        dir
      if (
        lateral < 1 ||
        lateral > 5.55 ||
        Math.cos(p.angle - here.angle) * dir < 0.87
      )
        recover('return alignment')
      else finishReturn(r.lane)
    }
  }
  // Rebase the two live scene roots at the junction. Neither the camera
  // controls nor the player's velocity are reset when crossing frames.
  const links = [...districts.values()]
    .filter((d) => d.junction || d.gateway)
    .map((d) => junction(d, along(d.station)))
  let neighbor = null,
    town = null
  const removeNeighbor = () => {
    if (!neighbor) return
    scene.remove(neighbor.group)
    neighbor.group.position.set(0, 0, 0)
    neighbor.group.rotation.y = 0
    neighbor = null
  }
  function nearby() {
    return links.find((l) =>
      area.id === 'route'
        ? Math.abs(p.s - l.plan.station) < (l.gateway ? 1020 : 265)
        : area.id === l.plan.id &&
          (l.gateway
            ? Math.hypot(p.x - l.x, p.z - l.z) < 405
            : p.z > l.z - 124 && Math.abs(p.x - l.x) < 180),
    )
  }
  function overlap() {
    const link = nearby()
    if (!link) {
      removeNeighbor()
      return
    }
    const onRoad = area.id === 'route',
      id = onRoad ? link.plan.id : 'route'
    if (neighbor?.id !== id) {
      removeNeighbor()
      neighbor = areas[id] ??= onRoad
        ? district(
            id,
            scene.userData.water,
            approachLine(
              links.find((l) => l.plan.id === id),
              along,
            ),
          )
        : highwayWorld()
      const origin = (onRoad ? link.global : link.local)({ x: 0, z: 0 })
      neighbor.group.position.set(origin.x, 0, origin.z)
      neighbor.group.rotation.y = origin.angle
      scene.add(neighbor.group)
    }
    const at = (onRoad ? link.local : link.global)(p)
    if (!onRoad) at.s = link.plan.station
    neighbor.update(at, true)
  }
  function rebase(link, into) {
    overlap()
    const next = neighbor
    if (!next) return false
    const transform = into ? link.local : link.global
    const delta = into ? -link.angle : link.angle
    removeNeighbor()
    scene.remove(area.group)
    area = next
    scene.add(area.group)
    for (const a of parked ? [p, parked] : [p]) {
      Object.assign(a, transform(a))
      a.s = into ? link.plan.station : project(a.x, a.z, link.plan.station).s
    }
    yaw += delta
    heading += delta
    prevAngle += delta
    facing += delta
    for (const t of traffic) {
      t.enabled = t.root.visible = false
    }
    driver.following = false
    overlap()
    refresh = -1
    return true
  }
  function manualJunction() {
    const link = nearby()
    if (!link || trip.auto || transfer) return
    if (link.gateway) {
      const dir = link.gateway.direction
      if (area.id === 'route') {
        if (Math.abs(p.s - link.plan.station) < 6) rebase(link, true)
      } else {
        const a = link.global(p),
          k = project(a.x, a.z, link.plan.station, 125)
        const d = (k.s - link.plan.station) * dir
        if (
          d > 13 &&
          d < 68 &&
          k.d < 6.5 &&
          Math.cos(a.angle - along(k.s).angle) * dir * (p.speed < 0 ? -1 : 1) >
            0.35
        )
          rebase(link, false)
      }
      return
    }
    if (area.id === 'route') {
      const a = link.local(p)
      if (Math.abs(a.x - link.x) < 8 && a.z < link.z - 9 && a.z > link.z - 22)
        rebase(link, true)
    } else if (Math.abs(p.x - link.x) < 22 && p.z >= link.z - 6.45)
      rebase(link, false)
  }
  function townPilot(entering = false) {
    if(area.plan.excursion && (!trip.destination || trip.destination.resume)) {
      const {to,rejoin}=area.plan.excursion
      disengage()
      trip.destination=trip.nav=null
      go('route',rejoin)
      engage(trip,p)
      toast('Back on Highway 1 · '+to+' · Northbound')
      return
    }
    const join = area.plan.junction
    const dest = (trip.destination ??= highwayReturn(area.plan, length))
    const from = area.plan.venues.find((v) => parkedIn(v, p))
    if (from && startParking(from, true)) return
    const outward = dest.id !== area.id
    const direction = outward && dest.s < area.plan.station ? -1 : 1
    const goal = outward ? exitPoint(area.data, join) : dest
    const start =
      entering && join ? { x: join.x + 2.65, z: join.z - 15, angle: 0 } : p
    let path = townPath(
      area.data,
      start,
      goal,
      join,
      area.plan.region.drivingSide === 'left' ? -1 : 1,
    )
    if (area.plan.gateway && outward) {
      const link = links.find((l) => l.plan === area.plan)
      const a = along(area.plan.station + direction * 42)
      const end = link.local(worldAt(a, direction * mainLane, 0)),
        last = path.at(-1) || p
      const n = Math.ceil(Math.hypot(end.x - last.x, end.z - last.z))
      path = smooth([
        ...(path.length ? path : [last]),
        ...Array.from({ length: n }, (_, i) => {
          const t = (i + 1) / n
          return {
            x: last.x + (end.x - last.x) * t * t * (3 - 2 * t),
            z: last.z + (end.z - last.z) * t,
          }
        }),
      ])
    } else if (entering && join) {
      // Round the turn from the inside highway lane onto the local street.
      const corner = { x: start.x, z: p.z }
      path = smooth([
        ...Array.from({ length: 21 }, (_, i) => {
          const t = i / 20,
            u = 1 - t
          return {
            x: p.x * u * u + 2 * t * u * corner.x + t * t * start.x,
            z: p.z * u * u + 2 * t * u * corner.z + t * t * start.z,
          }
        }),
        ...path,
      ])
    } else if (join && outward) {
      const end = path.at(-1) ?? p
      if (Math.hypot(end.x - goal.x, end.z - goal.z) > 7) {
        // A clipped edge is never permission to drive over unmapped land.
        town = startTown(
          townPath(
            area.data,
            { x: area.plan.spawn[0], z: area.plan.spawn[1], angle: Math.PI },
            goal,
            join,
          ),
          p,
        )
        if (town) {
          town.rescue = true
          town.replan = true
          trip.auto = true
          return
        }
        disengage()
        reset()
        return
      }
      const q = {
        x: join.x - direction * 16,
        z: join.z - direction * mainLane,
      }
      path = smooth([
        ...path,
        ...Array.from({ length: 24 }, (_, i) => {
          const t = (i + 1) / 24,
            u = 1 - t
          return {
            x: end.x * (1 - t * t) + q.x * t * t,
            z: end.z * u * u + q.z * (1 - u * u),
          }
        }),
      ])
    }
    town = startTown(path, p)
    if (!town) {
      if (
        goal &&
        bodyClear(p) &&
        !blockedByCar(p) &&
        Math.hypot(goal.x - p.x, goal.z - p.z) < 12
      ) {
        finishTown()
        return
      }
      // A damaged or disconnected map endpoint must never trap the player.
      const [x, z] = area.plan.spawn
      town = startTown(townPath(area.data, { x, z, angle: 0 }, goal, join), p)
      if (!town) {
        // Even if the goal is the spawn itself, locate a clear road.
        town = startTown(townPath(area.data, { x, z, angle: 0 }, null, join), p)
        if (!town) {
          disengage()
          reset()
          return
        }
      }
      town.rescue = true
    }
    trip.auto = true
    trip.thrust = 0
    trip.yawRate = 0
    trip.signal = 0

    toast('Town assist · G to take over')
  }
  function showView() {
    const point = area.plan?.suspension?.view
    if (
      !point ||
      view !== 0 ||
      parked ||
      drag ||
      Math.abs(orbit) > 0.05 ||
      Math.abs(pitchView) > 0.05
    )
      return
    panorama = 1
    panStart = orbit
    panTilt = pitchView
  }
  function arriveFinish(dest) {
    showView()
    trip.destination = trip.nav = null
    pack.tripEnd = {
      name: dest.name,
      hour: trip.hour,
      miles: Math.round(trip.mileage / 1609.344),
    }
    toast(
      dest.name +
        (pack.tripEnd.miles
          ? ' · ' + pack.tripEnd.miles + ' mi travelled'
          : '') +
        ' · 7 to photograph the bay',
      8500,
    )
  }
  function startParking(v, reverse = false, manual = false) {
    const motion = parkingPath(v, p, reverse)
    if (!motion || !motion.path.every(bodyClear) || (motion.approach && !motion.approach.path.every(bodyClear))) return false
    trip.auto = true
    town = { ...motion, slot: v, manual }
    return true
  }
  function finishTown(docked = false) {
    const dest = trip.destination
    const outward = dest && dest.id !== area.id
    if (outward) {
      const link = nearby()
      const south = dest.s < area.plan.station
      if (link && (area.plan?.junction || area.plan?.gateway))
        rebase(link, false)
      else go('route', clamp(excursionExit(area.plan,dest),38,length-38), south)
      town = null
      if (dest.resume) trip.destination = trip.nav = null
      engage(trip, p)
      return
    }
    p.speed = 0
    disengage()
    const venue = area.plan.venues.find((v) => v.uid === dest.venue)
    if (!docked && venue && startParking(venue)) return
    if (dest.finish && Math.hypot(dest.x - p.x, dest.z - p.z) < 45) {
      arriveFinish(dest)
      return
    }
    const cafe = area.plan.venues.find(
      (v) => v.uid === dest.venue && v.menu && dest.onward,
    )
    if (cafe && Math.hypot(cafe.x - p.x, cafe.z - p.z) < 45) {
      exit()
      if (parked) {
        assistMeal(cafe)
        return
      }
    }
    const hotel = area.plan.venues.find(
      (v) => v.uid === dest.venue && v.kind === 'hotel',
    )
    if (hotel && Math.hypot(hotel.x - p.x, hotel.z - p.z) < 70) {
      exit()
      if (parked) {
        assistWalk(hotel)
        return
      }
    }
    toast('Near ' + dest.name + ' · F to get out', 5300)
    // Keep the walking pin after drop-off. G can resume the road trip.
    trip.destination = { ...dest, dropoff: true }
    if (dest.district || Math.hypot(dest.x - p.x, dest.z - p.z) < 3)
      trip.nav = trip.destination = null
  }
  function driveTown(dt) {
    const old = p.speed
    if (town.slot) {
      if (town.reverse && !town.d && (town.preflight || 0) < 0.42) {
        town.preflight = (town.preflight || 0) + dt
        p.speed = 0
        return
      }
      const status = stepParking(town, p, dt, (q) => !blockedByCar(q))
      trip.signal = town.indicator
      trip.thrust = dt ? (p.speed - old) / dt : 0
      ride.brake.color.set(p.speed <= 0 ? 0xff824d : 0xff1421)
      if (status === 'done') {
        if (town.manual) {
          disengage()
          toast('Parked · F to get out')
        } else if (town.reverse) townPilot()
        else finishTown(true)
      } else if (status === 'blocked') {
        if (town.manual || town.reverse) {
          disengage()
          toast('Space blocked · G to try again')
        } else finishTown(true)
      }
      return
    }
    const state = stepTown(town, p, dt, {
      // A continuous gateway hands the car to the highway at speed.
      exitSpeed: area.plan.gateway && trip.destination?.id !== area.id ? 15 : 0,
      limit: Math.min(
        trip.limit * 0.44704,
        trip.rain > 0.32 ? 17.88 : Infinity,
      ),
      signal: area.crossing,
      intersection: area.avenues?.stop,
      clear: (q) => bodyClear(q),
      busy: blockedByCar,
    })
    trip.thrust = (p.speed - old) / dt
    ride.brake.color.set(
      trip.thrust < -0.9 || p.speed < 0.18 ? 0xff824d : 0xff1421,
    )
    trip.signal = town.rescue ? 2 : town.indicator || 0
    town.status = state
    if (state === 'restored') {
      prevAngle = yaw = heading = p.angle
      renderer.domElement.animate?.([{ opacity: 0.2 }, { opacity: 1 }], {
        duration: 310,
      })
      toast('Clear lane found · Assist resumed')
    }
    if (
      state === 'blocked' &&
      trip.destination?.id === area.id &&
      Math.hypot(p.x - trip.destination.x, p.z - trip.destination.z) < 32 &&
      bodyClear(p)
    ) {
      finishTown()
      return
    }
    if (state === 'blocked') {
      const [x, z] = area.plan.spawn
      const ref = { x, z, angle: 0 }
      for (let k = 0; k < 40; k++) {
        const s = z - k * 2
        const test = { ...ref, x: area.plan.lane(1, s), z: s, speed: 0 }
        if (bodyClear(test) && !blockedByCar(test)) {
          Object.assign(p, test)
          yaw = heading = prevAngle = p.angle
          townPilot()
          toast('Recovered on ' + area.plan.road)
          return
        }
      }
      town.delay = 0
    } else if (state === 'arrived') town.replan ? townPilot() : finishTown()
  }
  function disengage() {
    dockDrive = detour = null
    walkPortAfterExit = null
    footPilot = null
    trip.footAssist = ''
    town = null
    cancelReturn()
    if (trip.auto) {
      heading = p.angle
      coastRelease = 0.38
      steer = clamp(
        (steer * 0.415) / wheelLimit(models[model], p.speed, trip.handling),
        -1,
        1,
      )
    }
    trip.auto = false
    trip.signal = 0
    driver.following = false
    trip.breakAt = null
    trip.breakTime = 0
    if (trip.charging?.attended) {
      trip.charging.attended = false
      if (!trip.charging.left) trip.charging = null
    }
    trip.awaitPower = false
  }
  function jump(id, s, reverse, pier, uid, landmark) {
    trip.charging = null
    endSmoke(trip)
    disengage()
    trip.destination = trip.nav = null
    go(id, s, reverse, pier)
    if (area.plan?.court && !uid) return toast(area.plan.tip,8500)
    const venue = area.plan?.businesses.find((v) => v.uid === uid)
    if (venue) arriveAtShop(area.plan, venue)
    else if (area.plan && landmark?.id === id && !pier && !landmark.district) {
      // Use the same reachable approach as the pilot, never drop a car on a pin.
      const path = townPath(area.data, p, landmark, area.plan.junction)
      for (let i = path.length - 1; i > 0; i--) {
        const q = path[i],
          from = path[Math.max(0, i - 4)]
        if (!valid(q.x, q.z, 1.1)) continue
        Object.assign(p, {
          x: q.x,
          z: q.z,
          angle: Math.atan2(from.x - q.x, from.z - q.z),
        })
        orient()
        if (landmark.finish) showView()
        break
      }
    }
  }
  function choose(dest, auto) {
    close()
    disengage()
    trip.destination = dest
    trip.nav = null
    refresh = -1
    if (!dest) {
      toast('Route cleared')
      return
    }
    if (auto) pilot()
    else toast('Route set · ' + dest.name)
  }
  function offerWalk() {
    if (
      !parked ||
      seat ||
      trip.destination ||
      area.id !== 'route' ||
      Math.abs(p.s - pierStation) > 25
    )
      return false
    const start = promenade[0]
    return (
      Math.hypot(start.x - p.x, start.z - p.z) < 16 &&
      Math.hypot(parked.x - start.x, parked.z - start.z) < 18
    )
  }
  function assistWalk(hotel = null) {
    if (seat) stand()
    footPilot = { hotel, path: [], wait: 0, retries: 0 }
    trip.footAssist = hotel ? 'Walking to reception' : 'Walking to the car'
    keys.clear()
    toast(trip.footAssist + ' · G to take over')
  }
  function assistMeal(venue) {
    const preferred = itinerary.firstStop.seating
    const distance = (q) => Math.hypot(q.x - p.x, q.z - p.z)
    const choices = venue.seats
      .filter((s) => s.table && !regularAt(area.plan, s, trip.hour))
      .sort(
        (a, b) =>
          Number((b.patio && preferred === 'patio') || false) -
            Number((a.patio && preferred === 'patio') || false) ||
          distance(a) - distance(b),
      )
    let goal, path
    for (const q of choices) {
      const approach =
        q.patio && venue.court
          ? {
              x: q.x + 0.79 * Math.sin(q.angle),
              z: q.z + 0.79 * Math.cos(q.angle),
            }
          : placed({ ...q, yaw: venue.yaw }, -0.92, 0)
      const target = area.plan.chair(approach.x, approach.z)
      if (
        !footClear(approach.x, approach.z) ||
        target?.table?.uid !== venue.uid ||
        regularAt(area.plan, target, trip.hour)
      )
        continue
      path = walkPath(p, approach, footClear)
      if (path.length || distance(approach) < 0.41) {
        goal = approach
        break
      }
    }
    if (!goal) {
      disengage()
      toast('No free path to a table · E to sit')
      return
    }
    footPilot = {
      meal: venue,
      goal,
      path,
      wait: 0,
      retries: 0,
      ordered: !!(
        (seat?.table?.uid === venue.uid && seat.order) ||
        store.action?.delivery
      ),
    }
    trip.footAssist = 'Walking to a table'
    keys.clear()
    toast(venue.name + ' · ' + trip.footAssist + ' · G to take over')
  }
  function breakfast(g) {
    if (!seat || seat.rising || seated < 0.98 || store.action) return
    const v = g.meal
    if (!g.ordered) {
      if (!openNow(v, trip.hour)) {
        disengage()
        toast(v.name + ' · Kitchen closed · Q for opening hours', 4200)
        return
      }
      const spec = itinerary.firstStop
      const items = spec.order.map((id) => v.menu.find((r) => r.id === id))
      if (items.some((item) => !item)) {
        disengage()
        toast('Menu changed · Q to order')
        return
      }
      store.dine(items, spec.tip, v, seat)
      if (!store.action) {
        disengage()
        toast('Order at your table with Q or choose another stop')
        return
      }
      visits[v.uid] = true
      g.ordered = true
      trip.footAssist = 'Breakfast at ' + v.name
      toast(items.map((r) => r.name).join(' · ') + ' · ' + spec.tip + '% tip')
      return
    }
    // Autopilot samples each new dish once. Do not open a second item
    // or finish a previously opened drink just to progress the itinerary.
    const tasted = (g.tasted ??= new Set())
    const dish = served(seat, pack).find(
      (row) =>
        !tasted.has(row.item) &&
        pack.servings?.[row.item]?.[0]?.serial === row.serial,
    )
    if (dish) {
      tasted.add(dish.item)
      store.use(dish.item)
      return
    }
    assistWalk()
    // Patio guests can reach the car without ever entering the café. Route
    // through its counter before a through drive while the WC is available.
    if (
      trip.destination &&
      trip.destination.id !== area.id &&
      trip.comfort < 65 &&
      v.choices.some((a) => a.type === 'restroom')
    ) {
      footPilot.stops = [{ ...placed(v, 5.9, 0), restroom: v }]
      trip.footAssist = 'Walking to the restroom'
    }
    toast(
      'Leftovers packed · Heading to ' +
        (trip.destination?.name ?? journeyEnd.name),
    )
  }
  function startVisit(s, explicit = false, taste = false) {
    // Keep the through destination pinned. Boarding will engage that
    // destination again after the walking route completes.
    const g = visitsOnRoad.route(s, model, explicit, taste)
    if (!g.stops.length) return
    if (!parked) exit()
    if (!parked) return
    footPilot = { ...g, visit: true, path: [], wait: 0, retries: 0 }
    trip.footAssist = g.stops[0].label
    toast((g.lodge?.name || brand(s)[0]) + ' · G to take over')
  }
  function footClear(x, z) {
    if (!valid(x, z, 0.27) || occupied(x, z, traffic, 0.34)) return false
    const a = parked.angle,
      u = x - parked.x,
      v = z - parked.z
    return (
      Math.abs(u * Math.cos(a) - v * Math.sin(a)) > 1.25 ||
      Math.abs(u * Math.sin(a) + v * Math.cos(a)) > 2.76
    )
  }
  function guide(dt) {
    const g = footPilot
    g.moving = false
    if (g.meal && seat) {
      breakfast(g)
      return
    }
    if (seat || spring.state !== 'ready' || store.action) return
    const spot = area.plan?.locate(p.x, p.z)
    const restroom = g.stops?.[0]?.restroom
    if (
      !g.hotel &&
      spot?.inside &&
      (restroom ? spot.venue === restroom && spot.counter : trip.comfort < 22) &&
      spot.venue.choices.some((a) => a.type === 'restroom')
    ) {
      if (restroom) {
        g.stops.shift()
        g.path = []
        trip.footAssist = 'Walking to the car'
      }
      store.start('Restroom break', 'rest', 3.4, () =>
        service(trip, model, 'comfort'),
      )
      return
    }
    if (
      !g.hotel &&
      spot?.inside &&
      spot.venue.kind === 'hotel' &&
      trip.energy < 22
    ) {
      hotelSleep(spot.venue, 8)
      return
    }
    const goal =
      g.stops?.[0] ??
      (g.meal
        ? g.goal
        : g.hotel
          ? placed(g.hotel, 5.9, 0)
          : worldAt(parked, ...landing))
    const distance = (q) => Math.hypot(q.x - p.x, q.z - p.z)
    if (g.trail) outing.ride = goal.bike ? 'bike' : null
    if (g.visit) trip.footAssist = goal.label || 'Walking back to the car'
    const finalSeat = g.terrace && g.stops.length === 1
    if (
      g.hotel
        ? spot?.venue === g.hotel && spot.counter
        : distance(goal) < 0.41 && (!finalSeat || chair()?.table)
    ) {
      if (g.stops?.length) {
        if (g.visit) {
          if (goal.task) facing = p.angle = g.frame.angle - Math.PI / 2
          const result = visitsOnRoad.arrive(g, goal, parked, model)
          if (result === 'wait') return
          if (result === 'manual' || result === 'desk') {
            disengage()
            if (result === 'desk') visitsOnRoad.reception(g.lodge)
            else toast('Take over here · E to interact · G to return')
            return
          }
          if (g.explicit && g.stops.length === 1) {
            disengage()
            toast('On foot · G to return to your car')
            return
          }
          g.retries = 0
        }
        g.stops.shift()
        g.path = []
        g.stalled = 0
        if (g.byway && !g.stops.length && !g.back) {
          disengage()
          facing = p.angle = g.byway.angle
          pitch = g.byway.pitch ?? -0.09
          visits[g.byway.siteId + '-' + g.byway.id] = true
          pendingSave = true
          toast(
            g.byway.name +
              (area.boardwalk
                ? ' · L for local walks'
                : ' · 7 for a photo · G to return to the car'),
            5500,
          )
          return
        }
        if (g.wharf && g.goalName && !g.stops.length && !g.back) {
          disengage()
          if (g.venue) {
            facing = p.angle = g.venue.angle
            if (g.goalName === 'bed') facing = p.angle += Math.PI / 2
            toast(g.venue.name + ' · E to interact · L for local walks')
          } else if (g.ride) {
            facing = p.angle = g.ride.angle
            toast('E to board ' + g.ride.name)
          } else if (g.goalName === 'beach') {
            facing = p.angle = g.wharf.street.angle + Math.PI
            toast('By the surf · L for local walks · G to return')
          } else {
            facing = p.angle = g.wharf.deck.angle + Math.PI
            visits[g.wharf.id + '-tip'] = true
            toast('End of the pier · 7 for a photo · G back to the car')
          }
          pitch = -0.075
          visits[g.wharf.id + '-' + g.goalName] = true
          pendingSave = true
          return
        }
        if (g.wharf && !g.stops.length) {
          if (!g.back) {
            disengage()
            facing = p.angle = g.wharf.deck.angle + Math.PI
            pitch = -0.075
            visits[g.wharf.id + '-tip'] = true
            toast('End of the pier · 7 for a photo · G back to the car')
          }
          return
        }
        if (g.trail && !g.stops.length) {
          stow()
          if (!g.back) {
            const r = g.trail
            disengage()
            facing = p.angle = vistaPose(r).angle
            pitch = vistaPose(r).pitch
            remember(pack, r.id, 'seen', trip)
            toast(
              r.lodging
                ? 'E to check in for the night'
                : '6 for camera · 7 for a photo · G to return',
            )
          } else {
            disengage()
            if (
              trip.destination &&
              trip.destination.vista !== trailAt(parked.s)?.id
            ) {
              exit()
              if (transfer) transfer.engage = true
              else if (!parked) pilot()
            } else toast('Back at the car · F to board · T for the next stop')
          }
          return
        }
        if (g.stops.length || !g.terrace) return
        disengage()
        if (chair()?.table) interact()
        toast(
          seat
            ? 'Q to order · C for table view · G to return to the car'
            : 'E to sit · Q for the menu',
        )
        return
      }
      if (g.meal) {
        if (!chair()) {
          g.path = []
          if (distance(g.goal) < 0.25) {
            disengage()
            toast('E to sit · Q to order')
          }
          return
        }
        interact()
        return
      }
      disengage()
      if (g.hotel) {
        trip.destination = trip.nav = null
        visits[g.hotel.uid] = true
        if (trip.energy < 55 || trip.hour >= 21 || trip.hour < 6)
          hotelSleep(g.hotel, sleepLength(trip))
        else toast('At reception · E to check in')
      } else {
        exit()
        if (transfer) transfer.engage = true
        else if (!parked) pilot()
      }
      return
    }
    if ((g.wait -= dt) > 0) return
    while (g.path.length && distance(g.path[0]) < 0.27) g.path.shift()
    if (!g.path.length || g.stalled > 0.86) {
      if (!g.anchor || distance(g.anchor) > 0.55) {
        g.retries = 0
        g.anchor = { x: p.x, z: p.z }
      }
      if (++g.retries > 5) {
        disengage()
        toast('Path blocked · move to clear ground and press G')
        return
      }
      g.path =
        g.trail && distance(goal) < 17 && g.stops.length > 1 && g.stops[0].bike
          ? [goal]
          : walkPath(p, goal, footClear)
      g.stalled = 0
      g.last = Infinity
      if (!g.path.length) {
        g.wait = 0.65
        return
      }
    }
    const q = g.path[0],
      d = distance(q)
    g.stalled = d >= g.last - 0.003 ? g.stalled + dt : 0
    g.last = d
    const turn = Math.atan2(p.x - q.x, p.z - q.z) - p.angle
    const delta = Math.atan2(Math.sin(turn), Math.cos(turn))
    p.angle += clamp(delta, -dt * 4.5, dt * 4.5)
    g.moving = Math.abs(delta) < 0.36
  }
  function walkBluff(id) {
    close()
    disengage()
    if (seat) stand()
    const g = cliffWalk(p, parked, id)
    if (!g) return
    footPilot = g
    trip.footAssist = 'Walking to ' + g.wharf.name
    keys.clear()
  }
  function walkPort(site, goal) {
    if (!parked || transfer || store.action || activeRide || spring.air) return
    close()
    stow()
    disengage()
    if (seat) stand()
    keys.clear()
    const g = promenadePlan(site, p, parked, (x, z) => valid(x, z, 0.28), goal)
    if (!g.stops.length) return toast('You’re here · L for more walks')
    footPilot = g
    trip.footAssist = g.back
      ? 'Returning to the car'
      : 'Walking to ' +
        (g.ride?.name ||
          g.venue?.name ||
          (goal === 'beach' ? 'the beach' : site.name))
    toast(trip.footAssist + ' · G for manual control')
  }
  function localGuide(site) {
    if (transfer || store.action || spring.state !== 'ready') return
    disengage()
    open('shop')
    shoreMenu(el('window'), site, p, parked, pack, close, (goal) =>
      walkPort(site, goal),
    )
  }
  function shopHere() {
    const hit = atPort(),
      v = hit?.shop
    if (v?.inventory && Math.min(gap(v.desk, p), gap(v.shop, p)) < 1.67)
      return v
  }
  function souvenirs(v) {
    const site = atPort().site
    open('shop')
    surfMenu(el('window'), site, v, pack, close, (row) => {
      if (shopHere() !== v || store.action || !row) return
      close()
      store.start('Wrapping ' + row.name, 'pay', 1.6, () => {
        const receipt = collect(site, v, row, pack)
        if (receipt) {
          pendingSave = true
          cue('bell')
          toast(receipt + ' · L to see collection')
        }
      })
    })
  }
  function leaveRide(completed = false) {
    if (!activeRide) return
    const { id, site } = activeRide
    if (completed) {
      visits[site.id + '-ride-' + id] = true
      pendingSave = true
    }
    site.park?.finish?.(id, activeRide.age)
    activeRide = null
    pitch = -0.045
    keys.clear()
    if (site === area.boardwalk) p.angle = facing
    toast('Back on foot · L for local walks')
  }
  function promenadeHere() {
    if (!parked || area.id !== 'route') return
    const sand = strandAt(p)
    if (sand) return { site: sand.site, back: true }
    const q = waterfrontAt(p.x, p.z)
    if (q)
      return {
        site: q.site,
        back: !!(q.wood || q.shop || (q.site.park && q.u > 90)),
      }
    const dock = waterfronts.find((s) => s.id === parked.promenade?.id)
    if (dock && gap(p, parked) < Math.max(gap(dock.walk[0], parked) + 20, 90))
      return { site: dock, back: false }
    for (const site of waterfronts) {
      const [u, v] = localAt(site.street, p)
      if (
        Math.abs(u) < site.alley / 2 - 0.35 &&
        v >= -site.approach.a.length &&
        v <= 2 &&
        (!trip.destination || v >= -12)
      )
        return { site, back: false }
    }
  }
  function pilot() {
    if (air.airborne && !trip.auto) {
      resumeOnLanding = !resumeOnLanding
      return toast(resumeOnLanding ? 'Autopilot on landing' : 'Manual control')
    }
    if (activeRide) return leaveRide()
    if (parked && (spring.perch || spring.air))
      return toast('Land on the ground first · Space to jump off')
    stow()
    if (trip.awaitPower || footPilot || trip.auto) {
      disengage()
      toast('Manual control')
      return
    }
    if (transfer?.enter) {
      transfer.engage = !transfer.engage
      toast(
        transfer.engage ? 'Assist will start once seated' : 'Manual control',
      )
      return
    }
    if (
      parked &&
      trip.destination?.onward &&
      seat?.table?.uid === trip.destination.venue
    ) {
      const v = area.plan?.venues.find((q) => q.uid === seat.table.uid)
      if (v) {
        assistMeal(v)
        return
      }
    }
    if ((store.action && !consumable(store.action.kind)) || transfer) return
    if (trip.charging) {
      trip.awaitPower = true
      trip.footAssist = 'Leaving after charging'
      toast('Autopilot will resume when charged · G to cancel')
      return
    }
    if (parked) {
      const hike = hiking()
      if (
        hike &&
        !seat &&
        (hike.back ||
          !trip.destination ||
          trip.destination.vista === hike.stop.id)
      ) {
        const { r, back, stop } = hike
        keys.clear()
        const stops = trailPlan(r, p, along, back)
        if (back) stops.push(worldAt(parked, ...landing))
        footPilot = { trail: r, back, stops, path: [], retries: 0, wait: 0 }
        trip.footAssist = back
          ? 'Returning to the car'
          : stop.name + ' · ' + r.length + ' m'
        toast(trip.footAssist + ' · G for manual control')
        return
      }
      if (area.id === 'route' && !seat && visitsOnRoad.resume()) {
        keys.clear()
        return startVisit(nearestLodge(p.s).s)
      }
      if (cliffAt(p.x, p.z) && cliffAt(parked.x, parked.z))
        return walkBluff('car')
      const coast = promenadeHere()
      if (coast) {
        const here = atPort()?.shop
        const hasKey = here?.bed && here.uid === pack.roomKey?.uid
        return walkPort(
          coast.site,
          trip.destination
            ? 'car'
            : hasKey
              ? 'bed'
              : coast.back
                ? 'car'
                : 'pier',
        )
      }
      if (offerWalk()) {
        keys.clear()
        footPilot = {
          path: [],
          wait: 0,
          retries: 0,
          terrace: true,
          stops: promenade.slice(),
        }
        trip.footAssist = 'Walking to ' + region.terrace.name
        toast(trip.footAssist + ' · G to take over')
        return
      }
      const eat =
        trip.destination?.onward &&
        area.plan?.venues.find(
          (v) =>
            v.uid === trip.destination.venue &&
            Math.hypot(v.x - p.x, v.z - p.z) < 38,
        )
      if (eat) return assistMeal(eat)
      const hotel = area.plan?.venues.find(
        (v) =>
          v.kind === 'hotel' &&
          v.uid === trip.destination?.venue &&
          Math.hypot(v.x - p.x, v.z - p.z) < 50,
      )
      const returning =
        seat?.table?.uid === region.terrace.uid &&
        Math.abs(parked.s - pierStation) < 25
      assistWalk(hotel)
      if (
        !hotel &&
        nearCityPier() &&
        area.boardwalk.near(parked.x, parked.z, 90)
      )
        footPilot.stops = area.boardwalk
          .route(p, worldAt(parked, ...landing), footClear)
          .slice(0, -1)
      if (returning) footPilot.stops = promenade.slice(0, -1).reverse()
      return
    }
    if (trip.tanks[model] <= 0) {
      store.start('Roadside assistance', 'rest', 3.5, () => {
        service(trip, model, 'rescue')
        pilot()
      })
      return
    }
    if (area.id !== 'route') {
      if (trip.destination?.dropoff) trip.destination = null
      return townPilot()
    }
    const coastHit = cliffAt(p.x, p.z)
    if (coastHit || (trip.destination?.byway && onByway(p))) {
      engage(trip, p)
      const back = trip.destination
        ? trip.destination.byway !== (coastHit?.site.id ?? byways[0].site.id)
        : coastHit && Math.cos(p.angle - coastHit.angle) < 0
      detour = launchByway(p, back)
      const ctx = bywayFor(detour.id)
      if (detour.dir < 0) {
        if (!trip.destination || trip.destination.byway === detour.id)
          trip.destination = journeyEnd
        trip.dir = Math.sign(trip.destination.s - ctx.gate.approach.n.s) || 1
      } else trip.destination = driveGoal(ctx)
      toast(
        'Autopilot · ' +
          (detour.dir < 0
            ? 'Return to Highway 1'
            : (ctx.site.tour.roadLabel ?? ctx.site.name)) +
          ' · G to take over',
      )
      return
    }
    const road = along(p.s)
    const alignment = Math.cos(p.angle - road.angle)
    const offset =
      ((p.x - road.x) * Math.cos(road.angle) -
        (p.z - road.z) * Math.sin(road.angle)) *
      Math.sign(alignment)
    const atBay = Math.abs(nearestPad(p.s) - p.s) < 23
    engage(trip, p)
    if (
      p.speed < -0.08 ||
      alignment * trip.dir < 0.87 ||
      offset < 0.65 ||
      offset > (atBay ? 8.65 : 5.57) ||
      Math.abs(Math.sin(p.angle - road.angle) * p.speed) > 3.8 ||
      (p.speed < 3 && [2, 4, 6].some((d) => blockedByCar(arc(p, 0, d))))
    ) {
      recover('engagement')
      toast('Finding a clear lane · G to cancel')
      return
    }
    trip.thrust = clamp(manualThrust, -5, 4)
    const wheel = steer * wheelLimit(models[model], p.speed, trip.handling)
    trip.yawRate = p.speed * Math.tan(wheel) / models[model].axle
    steer = wheel / 0.415
    heading = p.angle
    toast('Hands-free · G to disengage')
  }
  function byVehicle() {
    return (
      !transfer &&
      !trip.auto &&
      !footPilot &&
      !store.action &&
      (parked
        ? Math.hypot(parked.x - p.x, parked.z - p.z) < 4.7
        : Math.abs(p.speed) < 0.12)
    )
  }
  function supplies() {
    if (store.action) return
    const at = area.id === 'route' && stationDistance(p) < 15
    const dir =
      area.id === 'route'
        ? Math.sign(Math.cos(p.angle - along(p.s).angle)) || 1
        : area.plan.station === length
          ? -1
          : 1
    const next = nextInn(p.s, dir) || nearestLodge(p.s)
    const inn = places.find(
      (v) => v.lodge && v.uid === (pack.roomKey?.uid || next.uid),
    )
    store.bag(
      model,
      at,
      () =>
        choose(
          area.id === 'route'
            ? serviceTarget(p)
            : {
                name: 'Service stop',
                s: nearestStop(p.s),
                id: 'route',
                service: true,
              },
          false,
        ),
      () => choose(pack.job.destination, false),
      !trip.auto &&
        !parked &&
        !at &&
        !trip.charging &&
        trip.energy < 30 &&
        Math.abs(p.speed) < 0.1
        ? () => carRest(false)
        : null,
      inn,
      () => choose(inn, false),
    )
    if (!byVehicle()) return
    const section = el('window').querySelector('section'),
      car = parked || p,
      vehicle = models[model].name
    const add = (label, handler, disabled = false) => {
      const b = document.createElement('button')
      b.textContent = label
      b.disabled = disabled
      b.onclick = () => {
        if (
          modal !== 'market' ||
          !byVehicle() ||
          vehicle !== models[model].name
        )
          return close()
        handler()
      }
      section.append(b)
    }
    const zone = area.plan?.parking
    if (curb(zone, car)) {
      const left = timeLeft(pack, trip.hour, area.id, vehicle, car)
      add(
        zone.name +
          (left
            ? ' · Paid · ' + left + ' min left'
            : ' · Park 1 hour · ' + money(zone.rate)),
        () => {
          if (payMeter(pack, trip.hour, area.plan, vehicle, car)) cue('plug')
          supplies()
        },
        !!left || pack.cash < zone.rate,
      )
    }
    add(vehicle + ' · Open trunk', () => {
      cue('door')
      pack.trunks ??= {}
      const trunk = (pack.trunks[vehicle] ??= {})
      function render() {
        section.innerHTML =
          '<button class="close" aria-label="Close">×</button><small>Vehicle storage</small><h1>Trunk</h1><p>Move a stack between your bag and this vehicle.</p>'
        section.querySelector('.close').onclick = close
        for (const k of Object.keys(goods)) {
          for (const [a, b, label] of [
            [pack, trunk, 'Store'],
            [trunk, pack, 'Take'],
          ]) {
            if (a[k])
              add(
                label +
                  ' ' +
                  (a.servings?.[k]?.[0]?.name || goods[k][0]) +
                  ' × ' +
                  a[k],
                () => {
                  if (!moveStack(a, b, k))
                    return toast('Finish your open portion first')
                  cue('rustle')
                  render()
                },
              )
          }
        }
        add('Back to bag', supplies)
      }
      render()
    })
  }
  function chair() {
    if (!parked) return null
    const pierSeatHere = area.boardwalk?.seatAt(p)
    if (pierSeatHere) return pierSeatHere
    if (area.plan) {
      const chair = area.plan.chair(p.x, p.z)
      return regularAt(area.plan, chair, trip.hour) ? null : chair
    }
    if (strandAt(p)) return null
    const pier = waterfrontAt(p.x, p.z)
    if (pier) {
      const q = pier.seat()
      return q ? { ...q } : null
    }
    const shop = coffeeAt(p.x, p.z)?.shop
    if (shop) {
      const spot = shop.chair(p.x, p.z)
      return spot && residentChair(shop, trip.hour)?.table !== spot.table
        ? spot
        : null
    }
    const bench =
      cliffSeat(p) ||
      restSeat(p, along) ||
      pierSeat(p.x, p.z) ||
      sandSeat(p, along)
    if (bench) return bench
    if (stationDistance(p) > 12) return null
    const a = along(nearestStop(p.s))
    const c = Math.cos(a.angle),
      s = Math.sin(a.angle)
    const u = (p.x - a.x) * c - (p.z - a.z) * s,
      v = (p.x - a.x) * s + (p.z - a.z) * c
    if (u < 15 || u > 16.62 || Math.abs(v) > 6.59) return null
    for (const table of [-5.5, -2.8, 2.8, 5.5]) {
      const sign = Math.sign(v - table),
        z = table + 0.87 * sign
      if (
        table === 2.8 &&
        sign > 0 &&
        brand(nearestStop(p.s))[0] === 'Moonbucks'
      )
        continue
      if (Math.hypot(u - 16, v - z) < 1.12) {
        return {
          x: a.x + c * 16 + s * z,
          z: a.z + c * z - s * 16,
          angle: a.angle + (sign > 0 ? 0 : Math.PI),
          cam: a.angle + Math.PI / 2,
        }
      }
    }
    return null
  }
  function notes(talk = false, local = false) {
    if (store.action || transfer || trip.charging) return
    const info = area.id === 'route' ? around(p, along) : null
    open('journal')
    if (!info?.here && !talk && !local)
      return roadbook(el('window'), {
        trip,
        p,
        pack,
        parked,
        choose,
        close,
        local: () => notes(false, true),
        openAlbum,
      })
    fieldNotes(el('window'), {
      current: info?.here ? info.spot : null,
      pack,
      trip: { hour: trip.hour, position: p.s },
      choose,
      close,
      parked,
      talk,
      photo() {
        lens = true
        lensAngle = 48
        toast('Drag to frame · Scroll to zoom · 7 for photo · 6 to lower', 3900)
      },
      wait(v) {
        const hour = trip.hour < 17.3 ? 17.51 : 6.28
        const start = trip.hour,
          elapsed = (hour - start + 24) % 24
        store.start('Watching the light change', 'rest', 3.6, () => {
          trip.hour = hour
          trip.food = Math.max(0, trip.food - Math.min(16, elapsed * 1.4))
          trip.water = Math.max(0, trip.water - Math.min(18, elapsed * 1.6))
          remember(pack, v.id, 'rest', trip)
          toast(v.name + ' · ' + (hour > 12 ? 'Last light' : 'Morning light'))
        })
      },
    })
  }
  function regular() {
    if (!parked || seat || area.id !== 'route' || stationDistance(p) > 10)
      return null
    const s = nearestStop(p.s)
    if (brand(s)[0] !== 'Moonbucks') return null
    const at = worldAt(along(s), 16, 3.67)
    if (Math.hypot(p.x - at.x, p.z - at.z) > 1.48) return null
    return at
  }
  function afterHours(v) {
    if (openNow(v, trip.hour)) return false
    open('shop')
    const panel = el('window')
    panel.innerHTML = `<section><button class="close" aria-label="Close">×</button><small>KITCHEN CLOSED</small><h1>${v.name}</h1><p>Daily · ${hoursLabel(v)}</p><p>Stay a while or come back when ${v.staff} opens up.</p><button id="waitCafe">Wait until opening</button></section>`
    panel.querySelector('.close').onclick = close
    el('waitCafe').onclick = () => {
      const hours = (v.hours[0] / 60 - trip.hour + 24) % 24
      sleep(trip, hours)
      trip.hour = v.hours[0] / 60
      close()
      toast(v.staff + ' · Good morning! We’re open.')
    }
    return true
  }
  function neighborHere(shop) {
    const spot = residentChair(shop, trip.hour)
    if (spot && Math.hypot(spot.x - p.x, spot.z - p.z) < 1.66) return spot
  }
  function counterHere() {
    if (parked && area.boardwalk) return area.boardwalk.vendor(p)
    if (!parked || area.id !== 'route') return
    const pier = atPort()
    if (pier?.shop?.menu && gap(pier.shop.desk, p) < 1.68) return pier.shop
    const kiosk = pier?.vendor()
    if (kiosk) return kiosk
    const entry = coffeeAt(p.x, p.z)
    if (
      entry &&
      entry.v < entry.shop.room.counter[3] + 1.21 &&
      Math.abs(entry.u + 0.6) < 1.55
    )
      return entry.shop
  }
  function counterMenu(v) {
    if (afterHours(v)) return
    open('shop')
    const panel = el('window')
    panel.innerHTML =
      '<section><button class="close" aria-label="Close">×</button><p>' +
      v.staff +
      (v.kiosk
        ? ' · Pick up at the window. Take your order to a bench.</p></section>'
        : ' · Order to go, or take a seat for table service.</p></section>')
    panel.querySelector('.close').onclick = close
    cafeMenu(panel.querySelector('section'), v, pack, (rows, tip) => {
      if (modal !== 'shop' || counterHere() !== v) return
      close()
      visits[v.uid] = true
      store.serve(rows, tip, v)
    })
  }
  function tableMenu() {
    const v =
      seat?.table?.uid === region.terrace.uid
        ? region.terrace
        : (coffeeByUid.get(seat?.table?.uid) ??
          area.plan?.venues.find((v) => v.uid === seat?.table?.uid))
    if (!v?.menu || seat.rising || store.action || afterHours(v)) return
    open('shop')
    const panel = el('window')
    panel.innerHTML =
      '<section><button class="close" aria-label="Close">×</button><p>We’ll bring your order here. Take any leftovers with you when you stand.</p></section>'
    panel.querySelector('.close').onclick = close
    cafeMenu(
      panel.querySelector('section'),
      v,
      pack,
      (rows, tip) => {
        if (modal !== 'shop' || seat?.table?.uid !== v.uid) return
        close()
        visits[v.uid] = true
        store.dine(rows, tip, v, seat)
      },
      seat.patio ? 'Terrace service' : 'Table service',
    )
  }
  function stand() {
    if (store.action?.delivery) return
    if (seat) {
      if (
        pack.coffee &&
        seat.order?.some((r) => r.item === 'coffee') &&
        !pack.held
      )
        pack.held = 'coffee'
      seat.rising = true
    }
  }
  function parkingOffer() {
    return (
      !parked &&
      !trip.auto &&
      Math.abs(p.speed) < 3.7 &&
      area.plan?.venues.find(
        (v) =>
          (v.court?.guestBay != null || v.terrace) &&
          Math.hypot(p.x - v.x, p.z - v.z) < 24 &&
          parkingPath(v, p),
      )
    )
  }
  function outfitter() {
    const shop = region.outfitter
    open('shop')
    const panel = el('window')
    panel.innerHTML =
      '<section id="tackle"><button class="close" aria-label="Close">×</button><small>PIER SUPPLY　 /　 ' +
      money(pack.cash) +
      '</small><h1>' +
      shop.name +
      '</h1><p>J to fish along the middle span or borrow a board at the beach. Your gear stays with you.</p>' +
      shop.stock
        .map(
          (row, i) =>
            '<button class="equipment" data-kit="' +
            i +
            '" ' +
            (pack.gear?.[row.id] || pack.cash < row.price ? 'disabled' : '') +
            '><span>' +
            row.name +
            '<small>' +
            row.detail +
            '</small></span><b>' +
            (pack.gear?.[row.id] ? 'Fitted' : money(row.price)) +
            '</b></button>',
        )
        .join('') +
      '</section>'
    panel.querySelector('.close').onclick = close
    for (const b of panel.querySelectorAll('[data-kit]'))
      b.onclick = () => {
        const item = shop.stock[b.dataset.kit]
        if (modal !== 'shop' || !byStand(p) || !buyKit(pack, item)) return
        cue('arrive')
        close()
        toast(item.name + ' fitted · ' + money(pack.cash) + ' left')
      }
  }
  function interact() {
    if (spring.state !== 'ready') return
    if (store.action) return
    if (!parked) {
      if (stationDistance(p) < 15)
        toast('Park and press F to get out at the station')
      return
    }
    if (seat) return stand()
    if (activeRide) return leaveRide()
    const port = atPort()?.site ?? area.boardwalk
    const boarding = port?.park?.rideAt(p)
    if (boarding) {
      disengage()
      keys.clear()
      stow()
      gait.stop()
      if (port === area.boardwalk) {
        p.angle = boarding.yaw ?? 1.59
        pitch = boarding.pitch ?? -0.125
      }
      activeRide = { ...boarding, age: 0, site: port }
      toast(boarding.name + ' · E to step off')
      return
    }
    const souvenir = shopHere()
    if (souvenir) return souvenirs(souvenir)
    const cafe = coffeeAt(p.x, p.z)?.shop
    const patron = cafe && neighborHere(cafe)
    if (patron && !chair() && !counterHere()) {
      const guest = cafe.locals[0]
      facing = Math.atan2(p.x - patron.x, p.z - patron.z)
      toast(
        guest.name + ' · ' + (visits[guest.id] ? guest.again : guest.line),
        4800,
      )
      visits[guest.id] = true
      return
    }
    const counter = counterHere()
    if (counter) return counterMenu(counter)
    if (area.id === 'route' && visitsOnRoad.interact()) return
    const hike = hiking()
    if (hike?.end) {
      if (hike.stop.trail === 'inn') {
        remember(pack, hike.stop.id, 'rest', trip)
        hotelSleep(hike.r.lodging, 8)
      } else notes(false, true)
      return
    }
    if (area.id === 'route' && byStand(p)) return outfitter()
    if (area.id === 'route' && byCafe(p)) {
      facing = pierPoint(0, 0).angle - Math.PI / 2
      store.daybreak()
      return
    }
    const stool = chair()
    if (stool) {
      seat = stool
      gait.stop()
      seat.from = facing
      facing = seat.angle
      p.angle = seat.cam
      pitch = -0.042
      return
    }
    if (area.id === 'route' && around(p, along)?.guide) return notes(true)
    const guest = regular()
    if (guest) {
      facing = Math.atan2(p.x - guest.x, p.z - guest.z)
      const id = 'coffee-' + nearestStop(p.s)
      const text = visits[id]
        ? 'I promised myself one chapter before I get back on the road.'
        : pack.sips
          ? 'Cold brew too? Best thing on the menu.'
          : trip.rain > 0.4
            ? 'You can usually see the sailboats from here.'
            : 'The beach entrance is just past the bikes. I saw dolphins there this morning.'
      toast('Rae · ' + text, 3900)
      visits[id] = true
      return
    }
    if (pedestrian?.community) {
      const { line } = pedestrian.talk(pack, customize.snapshot().characterName)
      facing = pedestrian.face
      pendingSave = true
      toast(pedestrian.name + ' · ' + line, 6100)
      return
    }
    if (pedestrian?.talk) {
      pedestrian.talk()
      facing = pedestrian.face
      const id = pedestrian.id || 'pier-' + pedestrian.name
      const line = visits[id]
        ? pedestrian.again || 'Still here? Me too. One more lap.'
        : trip.rain > 0.45
          ? 'We picked a wet day for a walk!'
          : pedestrian.reply ||
            (pack.sips
              ? 'Good call on the coffee. It gets windy out here.'
              : trip.hour >= 17 && trip.hour < 19
                ? 'Stay for the last light over the water.'
                : trip.hour < 8
                  ? 'Early start? The pier is quiet this morning.'
                  : 'Try the benches halfway down. Great spot for boats.')
      toast(pedestrian.name + ' · ' + line, 3700)
      visits[id] = true
      return
    }
    const target = store.at(parked, model)
    if (target?.run) {
      facing = target.face
      target.run()
      return
    }
    if (parkedDistance() < 4.5) exit()
  }
  dashboard(pilot, supplies)
  const media = consoleUI(
    trip,
    travel,
    () => maxCruise(models[model]),
    renderer,
    scene,
    pilot,
    change,
  )
  const cabin = cabinMenu(
    trip,
    cabinControl,
    (n, mirror) => {
      if (n === 6 || n === -1) rig.reset()
      if (n >= 0) {
        view = n
        trip.lean = trip.roof = false
      }
      pitchView = orbit = 0
      if (mirror) {
        const [x, y, z] = mirror.center
        const [eyeX, eyeY, eyeZ] = driverSeat.eye
        orbit = Math.atan2(eyeX - x, eyeZ - z)
        pitchView =
          0.168 +
          Math.atan2(
            y - eyeY - trip.eyeHeight,
            Math.hypot(x - eyeX, z - eyeZ),
          )
      }
    },
    selectGear,
    accountKey('wanderlust.mirrors.v1'),
  )
  function selectGear(gear) {
    if (parked || transfer || trip.charging || Math.abs(p.speed) > 0.05) {
      toast('Stop and unplug before shifting')
      return
    }
    if (trip.auto) disengage()
    trip.driveGear = gear
    p.speed = 0
    cue('tick')
    if (gear === 'R') {
      trip.lean = trip.roof = false
      view = 3
      pitchView = orbit = 0
      toast('Reverse · S to back up · W to drive')
    }
    cabin.hide()
  }
  function cabinControl(n) {
    if (n === 4) {
      if (trip.smoking) {
        endSmoke(trip)
        cue('tab')
        toast('Cigarette out')
      } else {
        startSmoke(trip)
        if (!parked) {
          trip.arm = trip.roof = trip.lean = false
          view = 3
          orbit = 0
          pitchView = -0.135
        }
        toast('Lighting cigarette · Z to put out')
      }
      return
    }
    if (parked) {
      toast('Get in the car first')
      return
    }
    if (n === 9) {
      trip.lamps = (trip.lamps + 1) % 3
      toast('Headlights · ' + modes[trip.lamps])
      return
    }
    if (n === 8) return cycleWipers()
    if (n === 3 && model !== 1) {
      toast('Opening roof · Sierra 4×4 only')
      return
    }
    if (n >= 5) {
      const key = ['dome', 'visor', 'rightVisor'][n - 5]
      trip[key] = !trip[key]
      cue('tick')
      return
    }
    const name = ['windowOpen', 'arm', 'lean', 'roof', 'smoking'][n]
    const on = (trip[name] = !trip[name])
    if (n === 3 || n === 2 || (view < 3 && on && [1, 4].includes(n)))
      orbit = pitchView = 0
    if (n === 0 && !on) {
      trip.lean = trip.arm = false
    }
    if ((n === 1 && on) || (n === 2 && on)) {
      trip.windowOpen = true
      trip.roof = false
    }
    if (n === 2 && on) trip.arm = true
    if (n === 3 && on) {
      trip.arm = trip.lean = false
      endSmoke(trip)
    }
    if (on && n === 1 && !trip.lean) view = 3
    if (
      n === 0 ||
      n === 3 ||
      (on && (n === 1 || n === 2) && trip.aperture < 0.95)
    )
      cue('glass')
    if (n === 2 || n === 3) view = on ? (n === 2 ? 4 : 5) : 3
    if (view === 4 && !trip.lean) view = 3
    if (view === 5 && !trip.roof) view = 3
    toast(
      [
        'Window ' + (on ? 'opening' : 'closing'),
        on ? 'Arm on sill' : 'Arm in',
        on ? 'Looking outside · Drag to look' : 'Driver seat',
        on ? 'Through the roof · Drag to look' : 'Driver seat',
        on ? 'Cigarette lit · Z to put out' : 'Cigarette out',
      ][n],
    )
  }

  let refreshPlanner
  function travel() {
    if (store.action) return
    if (modal === 'travel') {
      close()
      return
    }
    open('travel')
    refreshPlanner = planner(
      area,
      p,
      trip,
      choose,
      jump,
      close,
      checkpoints,
      explore,
      () => camera.getWorldDirection(shadowForward),
      renderView,
    )
  }
  function help() {
    if (modal === 'keys') return close()
    open('keys')
    keyGuide(el('window'), !!parked, close, pause)
  }
  el('pauseKeys').onclick = help
  el('hints').onclick = help
  function pause() {
    el('saveTrip').textContent = 'Save trip'
    el('hud').classList.remove('cinema')
    if (modal === 'pause') close()
    else open('pause')
  }
  function orient() {
    panorama = 0
    lens = false
    finishTransfer()
    cancelReturn()
    spring.reset()
    touchdown = false
    seat = null
    seated = 0
    gait.stop()
    lastPace = effort = turnLean = stride = running = 0
    trip.lean = trip.arm = trip.roof = false
    trip.aperture = trip.windowOpen ? 1 : 0
    chassis.reset()
    flight.reset()
    slidePower = impactYaw = 0
    resumeOnLanding = false
    slipping = false
    scrub = 0
    trip.gravel = false
    bump =
      pitchVelocity =
      rollVelocity =
      lastSpeed =
      pitchLoad =
      rollLoad =
      pitchView =
        0
    prevAngle = p.angle

    coastRelease = manualThrust = assistBlend = 0
    heading = yaw = p.angle
    pitch = steer = orbit = p.speed = 0
    trip.driveGear = 'P'
    parked = null
    view = 0
    hints(false)
    ride.root.visible = true
    ride.body.rotation.z = ride.body.rotation.x = 0
    refresh = -1
    el('prompt').textContent = ''
  }
  function go(id, s = 0, reverse = false, pier = false) {
    stow()
    activeRide = null
    dockDrive = detour = null
    delete p.strand
    delete p.promenade
    removeNeighbor()
    footPilot = null
    trip.footAssist = ''
    town = null
    lastView = null
    store.clear()
    close()
    if (area) scene.remove(area.group)
    // A place first built on Light graphics keeps the cheap atlas plates.
    treeDetail(trip.graphics !== 2)
    area = areas[id] ??=
      id === 'route'
        ? highwayWorld()
        : district(
            id,
            scene.userData.water,
            approachLine(
              links.find((l) => l.plan.id === id),
              along,
            ),
          )
    scene.add(area.group)
    if (id === 'route') {
      const a = along(clamp(s, 9, length - 9))
      const angle = a.angle + (reverse ? Math.PI : 0)
      Object.assign(p, {
        s: a.s,
        x: a.x + ridge.centre(a.s, mainLane) * Math.cos(angle),
        z: a.z - ridge.centre(a.s, mainLane) * Math.sin(angle),
        angle,
      })
      toast(
        reverse ? 'Southbound · Santa Monica' : 'Northbound · San Francisco',
      )
    } else {
      Object.assign(p, {
        x: area.plan.spawn[0],
        z: area.plan.spawn[1],
        angle: area.plan.court ? -Math.PI/2 : 0,
        s: area.plan.station,
      })
      if (pier && area.plan.pierSpawn) {
        const [x, z, angle] = area.plan.pierSpawn
        Object.assign(p, { x, z, angle })
      }
      toast(area.plan.name)
    }
    orient()
    area.update(p, trip.graphics === 2 || (trip.graphics === 0 && economyMode))
    driver.following = false
    trip.signal = 0
    area.avenues?.clear()
    traffic.forEach((t, i) => {
      t.local = null
      t.pushed = null
      t.enabled = false
      t.root.visible = false
    })
    previous = performance.now()
    if (id === 'route' && p.s === origin) el('toast').style.opacity = 0
  }
  // A new trip opens level with a verified gap in the rail. The route
  // and saved trip stations stay in the original survey coordinates.
  const trail = sites.find((o) => o.start === origin)
  const trailhead = origin + (trail?.access ?? 0)
  go('route', trailhead)
  el('toast').style.opacity = 0
  function parkedDistance() {
    return parked ? Math.hypot(parked.x - p.x, parked.z - p.z) : Infinity
  }
  // Shared by driving, low obstacle queries and normal pedestrian collision.
  // Bridge edges beyond the beam remain a hard map boundary.
  function railAt(q, r) {
    const edge = portalEdge(q, r)
    if(edge !== null)return edge
    if (ridge.active(q.s)) {
      const edge = ridge.width(q.s) + 0.2
      if (Math.abs(q.d - edge) < r + 0.13 && ridge.guard(q.s, q.side))
        return edge
    } else if (
      q.side < 0 &&
      Math.abs(q.d - 6.58) < r + 0.11 &&
      railSpan(q.s) &&
      !throughGate(q.s, r)
    )
      return 6.58
    return null
  }
  function valid(x, z, r, support) {
    if (area.id === 'route') {
      const byway = cliffAt(x, z)
      if (byway) return cliffClear(byway, r)
      if (r <= 0.5) {
        const strand = parked && strandAt(p, x, z)
        if (strand) return strand.pass(r)
        const shore = waterfrontAt(x, z)
        if (shore)
          return r <= 0.13
            ? shore.site.shops.every((v) => v.pass({ x, z }, r))
            : shore.pass(r)
        const spot = coffeeAt(x, z, 13)
        if (spot) {
          const { shop, u, v } = spot
          const pass = shop.contact(u, v, r, r <= 0.13)
          if (pass !== undefined) return pass
          if (v > 0 && v <= shop.depthAt(u) + 0.75 && Math.abs(u) < 3.94 - r) {
            if (Math.hypot(Math.abs(u) - 3.52, v - 0.68) < 0.25 + r)
              return false
            return !area.parkedBlocked(x, z, r, support?.bay)
          }
        }
      }
      const q = project(x, z, p.s)
      if (Math.abs(q.s - 17698) < 320) {
        const deck = onPier(x, z, r)
        if (deck !== null) return deck
      }
      const at = { x, z, s: q.s }
      if (r < 0.6 && parked && (q.side < 0 || q.d > 64) && q.d > 16.4) {
        const trail = trailAt(parked.s)
        if (trail) {
          if (parkBlocked(trail, x, z, r)) return false
          const a = around({ x, z, s: trail.station }, along)
          if (
            a.x < -17 &&
            a.x > -18 &&
            Math.abs(a.z) < 9.4 &&
            Math.abs(a.z) > 1.52
          )
            return false
          const patch = terrainSample(x, z)
          if (
            patch?.r === trail &&
            patch.shore > 2 &&
            (patch.path < 10 || (patch.path < 32 && patch.shore > 4))
          )
            return true
        }
      }
      if (vistaBlock(at, r, along)) return false
      if (r < 0.6 && onWalk(around(at, along))) return true
      if (districtBlocked(q, r) || portalEdge(q, r) !== null) return false
      if (!support?.rail && railAt(q, r)) return false
      if (ridge.active(q.s)) {
        const edge = ridge.width(q.s) + 0.2
        if (
          !ridge.bay(q.s, q.side) &&
          q.d > edge - r &&
          (r > 0.5 || ridge.bridge(q.s))
        )
          return false
      }
      if (
        q.d > 6 &&
        (facadeBlocked(x, z, r, q.s) ||
          area.sidewalkBlocked(x, z, r, q.s) ||
          area.parkedBlocked(x, z, r, support?.bay))
      )
        return false
      const inland = q.side > 0
      const width = inland
        ? r > 0.5
          ? 22.5
          : 24
        : Math.min(r > 0.5 ? 34 : 51, Math.max(24, q.coast - 10))
      const localStreet =
        q.d > 12 && blockAt(x, z, r > 0.5 ? -r + 0.12 : 3.6 - r)
      if (localStreet) return true
      if (!inland && r <= 0.5 && beachReach(q.s)) {
        if (q.d > 192 || surf(x, z) > (r < 0.2 ? 52 : 46)) return false
      } else if (q.d > width - r) {
        const lane = branchAt(q.s, x, z, r > 0.5 ? -r : 2.25 - r)
        if (!lane) return false
        // Through streets share a continuous deck. Keep the turning
        // buffer at the end of a cul-de-sac only.
        if (!lane.a.connected && lane.d > lane.a.length - (r > 0.5 ? 3 : 0.4))
          return false
      }
      const pierStart = Math.floor(q.s / 288) * 288
      if (
        hasStand(pierStart, along) &&
        q.side < 0 &&
        Math.abs(q.s - pierStart - 113) < 2.22 + r &&
        Math.abs(q.d - 17.9) < 2.35 + r
      )
        return false
      const f = nearestStop(q.s)
      if (blockedLodge(x, z, q.s, r, along)) return false
      if (Math.abs(q.s - f) < 22 && kiosk(x, z, along(f), r)) return false
      return true
    }
    if (area.blocked(x, z, r, support?.bay)) return false
    if (area.avenues?.blocks(x, z, r, p)) return false
    const walker = area.crossing
    if (!walker?.obstructs(x, z, r)) return true
    // Allow motion out of an existing overlap, including reverse.
    return (
      Math.hypot(x - walker.x, z - walker.z) >
      Math.hypot(p.x - walker.x, p.z - walker.z) + 1e-7
    )
  }
  function canBoard() {
    if (!parked) return false
    if (ride.doors) return true
    for (let k = 0.12; k < 0.98; k += 0.12)
      if (!valid(p.x + (parked.x - p.x) * k, p.z + (parked.z - p.z) * k, 0.14))
        return false
    return true
  }
  function finishTransfer() {
    if (!transfer) return
    transfer.car.doors()
    transfer = null
  }
  function boardMotion(enter, foot, car, path) {
    if (!ride.doors) return cue('door')
    const initial = foot.facing ?? foot.angle
    const approach =
      enter && path?.lengthM > 0.24
        ? walkIn(path, initial - car.angle, Infinity)
        : null
    transfer = {
      enter,
      elapsed: 0,
      car: ride,
      path,
      start: initial - car.angle,
      approach,
      angle: approach?.yaw ?? initial - car.angle,
      startEye: camera.position.clone().sub(new T.Vector3(foot.x, 0, foot.z)),
      from: camera.position.clone(),
      rot: camera.quaternion.clone(),
      fov: camera.fov,
    }
    keys.clear()
  }
  function animateDoor(dt, a) {
    const t = transfer
    if (t.car !== ride) return finishTransfer()
    const sm = T.MathUtils.smoothstep
    const pre = t.approach?.span || 0,
      duration = 2.48
    const elapsed = (t.elapsed += dt),
      step = clamp((elapsed - pre) / duration, 0, 1)
    if (step >= 1) {
      finishTransfer()
      if (t.engage && !keys.size) pilot()
      return
    }
    if (step > 0.938 && !t.latched) {
      cue('door')
      t.latched = true
    }
    if (step > 0.032 && !t.latch) {
      cue('latch')
      t.latch = true
    }
    const u = t.enter ? 1 - step : step
    const pose = doorPose(u, t.angle)
    const walk = elapsed < pre ? walkIn(t.path, t.start, elapsed) : null
    const { x, z, yaw } = walk || pose
    const handle = t.car.doors(t.car.spec?.driverSide ?? -1, pose.open, u)
    inside.root.visible = false
    deliveryBag.visible = false
    avatar.root.visible = ride.root.visible = true
    const point = worldAt(a, x, z)
    const base = ride.root.position.y - 0.004
    const onSand =
      area.id === 'route' &&
      beachReach(a.s) &&
      project(a.x, a.z, a.s).side < 0 &&
      project(a.x, a.z, a.s).d > 7
    // The seat follows the sprung body, including pitch and bank. Blend
    // back to the ground and an upright stance as the driver stands up.
    const ground = onSand || area.plan?.grade
      ? area.height(point.x, point.z) + 0.019
      : area.id === 'route' ? 0.019 : 0.09
    const upright = new T.Quaternion().setFromAxisAngle(new T.Vector3(0, 1, 0), a.angle)
    ride.body
      .localToWorld(avatar.root.position.set(x, 0, z))
      .lerp(new T.Vector3(point.x, ground, point.z), pose.stand)
    ride.body.getWorldQuaternion(avatar.root.quaternion).slerp(upright, pose.stand)
    avatar.root.rotateY(Math.PI + yaw)
    avatar.pose(
      time,
      walk ? walk.travel * 4.66 + 1.55 : 1.55,
      walk?.stride || 0,
      0,
      null,
      null,
      false,
      0,
      0,
      0,
      dt,
      null,
      0,
      -pose.brace,
      handle,
      0,
      null,
      walk ? null : { ...pose, rising: !t.enter },
    )
    const cam = a.angle - 1.15
    const toCam = camera.position.clone(),
      toRot = camera.quaternion.clone(),
      toFov = camera.fov
    const follow = new T.Vector3(
      a.x + Math.sin(cam) * 4.54,
      1.62 + base,
      a.z + Math.cos(cam) * 4.54,
    )
    const aim = new T.Vector3(
      a.x - 0.92 * Math.cos(a.angle),
      0.938 + base,
      a.z + 0.92 * Math.sin(a.angle),
    )
    if (walk) {
      const weight = 1 - sm(elapsed / pre, 0.56, 1)
      aim.lerp(
        avatar.root.position.clone().add(new T.Vector3(0, 0.97, 0)),
        weight,
      )
      follow.lerp(avatar.root.position.clone().add(t.startEye), weight)
    }
    camera.position.copy(follow)
    camera.lookAt(aim)
    const start = 1 - sm(elapsed, 0, 0.64),
      end = sm(step, 0.72, 1)
    camera.position.lerp(t.from, start).lerp(toCam, end)
    camera.quaternion.slerp(t.rot, start).slerp(toRot, end)
    // Keep the approach camera above the roof if its path crosses the car.
    if (walk) {
      const [side, fore] = localAt(a, camera.position)
      const across =
        1 - sm(Math.max(Math.abs(side) - 1, Math.abs(fore) - 2.42), 0, 1.06)
      if (across > 0) {
        camera.position.y += across * Math.max(0, 2.27 - camera.position.y)
        const prev = camera.quaternion.clone()
        camera.lookAt(aim)
        camera.quaternion.slerp(prev, 1 - across)
      }
    }
    camera.fov = T.MathUtils.lerp(
      T.MathUtils.lerp(
        walk ? 47 + 15 * (1 - sm(elapsed / pre, 0.56, 1)) : 47,
        t.fov,
        start,
      ),
      toFov,
      end,
    )
  }
  function exit() {
    if (air.airborne) return
    if (spring.perch) return toast('Step down to board · Space to jump off')
    if (spring.state !== 'ready') return
    finishTransfer()
    if (seat) return stand()
    disengage()
    if (parked) {
      if (parkedDistance() > 4.5 || !canBoard()) {
        toast('Walk closer to the car or press R')
        return
      }
      const foot = { ...p, facing }
      const path =
        ride.doors &&
        approachPath(
          parked,
          foot,
          ({ x, z }) => valid(x, z, 0.266) && !occupied(x, z, traffic, 0.42),
        )
      if (ride.doors && !path) return toast('Walk around to the driver’s door')
      Object.assign(p, parked)
      delete p.promenade
      delete p.strand
      orient()
      boardMotion(true, foot, p, path)
      return
    }
    if (Math.abs(p.speed) > 1.4) {
      toast('Stop the car to get out')
      return
    }
    const access =
      area.id === 'route' &&
      sites.find(
        (o) => o.access != null && Math.abs(p.s - o.start - o.access) < 12,
      )
    const { x, z } = worldAt(p, ...landing)
    const room = [landing, [-1.4, -0.16], [-1.83, -0.56], [-1.39, -0.78]].every(
      ([u, v]) => {
        const q = worldAt(p, u, v)
        return valid(q.x, q.z, 0.245) && !occupied(q.x, q.z, traffic, 0.43)
      },
    )
    if (room) {
      gait.stop()
      lastPace = effort = turnLean = running = 0
      phase = bob = Math.PI * 0.51
      view = 0
      trip.arm = trip.lean = trip.roof = false
      p.speed = 0
      parked = { ...p }
      Object.assign(p, { x, z })
      const inBay = area.id === 'route' && stationDistance(parked) < 12
      if (inBay) {
        const axis = along(nearestStop(p.s)).angle
        p.angle = axis + (Math.cos(parked.angle - axis) < 0 ? Math.PI : 0)
      }
      // Face the actual opening after stepping out, even if the driver
      // pulled up a few metres early. Leave shop and city exits alone.
      const beachPath =
        access &&
        project(x, z, p.s).d < 6.4 &&
        Math.cos(parked.angle - along(p.s).angle) > 0.85
      if (beachPath) {
        const gate = along(access.start + access.access)
        p.angle = Math.atan2(
          x - gate.x + 6.61 * Math.cos(gate.angle),
          z - gate.z - 6.61 * Math.sin(gate.angle),
        )
      }
      pitch = -0.134
      facing = p.angle
      stride = 0
      drag = false
      hints(true)
      ride.root.visible = true
      boardMotion(false, p, parked)
      toast(
        beachPath
          ? 'W to the beach · Shift to run · Arrows to look'
          : inBay
            ? 'Walk around the car to reach the chargers and shop'
            : 'On foot · drag or use arrows to look around',
      )
      return
    }
    toast('Driver’s door blocked · leave more space on the left')
  }
  function reset() {
    if (trip.charging && !parked) {
      toast('Charging · B to unplug')
      return
    }
    disengage()
    if (parked) {
      Object.assign(p, parked)
      cue('door')
      orient()
      return
    }
    if (area.id === 'route') {
      go('route', p.s, Math.cos(p.angle - along(p.s).angle) < 0)
      return
    }
    const snap = closest(
      p.x,
      p.z,
      area.data.roads.filter(([w]) => w >= 8),
    )
    if (!valid(snap.x, snap.z, 1.1)) {
      go(area.id)
      return
    }
    p.x = snap.x
    p.z = snap.z
    p.angle = snap.angle
    orient()
  }
  function shop() {
    const spot = area.plan?.locate(p.x, p.z)
    if (!spot?.counter && !spot?.board) return
    const v = spot.venue
    if (afterHours(v)) return
    const text =
      (visits[v.uid] || (v.legacyVisit && visits[v.legacyVisit])
        ? 'Good to see you again. '
        : '') + v.welcome
    if (v.kind === 'hotel') cue('bell')
    open('shop')
    const panel = el('window')
    panel.innerHTML = `<section><button class="close" aria-label="Close">×</button><small>${v.banner}</small><h1>${v.staff}</h1>
   <p>${text}</p>${v.choices.map((a, i) => (v.menu && a.type === 'order' ? '' : '<button data-choice="' + i + '">' + (a.type === 'order' ? orderLabel(a.item) : a.label) + '</button>')).join('')}</section>`
    panel.querySelector('.close').onclick = close
    const section = panel.querySelector('section')
    if (v.menu)
      cafeMenu(section, v, pack, (rows, tip) => {
        if (modal !== 'shop' || area.plan.locate(p.x, p.z)?.venue !== v) return
        close()
        visits[v.uid] = true
        store.serve(rows, tip, v)
      })
    function option(text, action, key) {
      const b = document.createElement('button')
      b.textContent = text
      b.dataset.action = key
      b.onclick = () => {
        if (modal !== 'shop' || area.plan?.locate(p.x, p.z)?.venue !== v) return
        visits[v.uid] = true
        close()
        action()
      }
      section.append(b)
    }
    if (v.kind === 'hotel') {
      option('Check in · Sleep 8 hours', () => hotelSleep(v, 8), 'sleep')
      option('Check in · Nap 2 hours', () => hotelSleep(v, 2), 'nap')
      option(
        'Shower · 10 minutes',
        () => {
          store.start('Taking a shower', 'rest', 3.5, () => {
            trip.hour = (trip.hour + 1 / 6) % 24
            trip.energy = Math.min(100, trip.energy + 5)
            toast('Freshened up · ' + Math.round(trip.energy) + '% energy')
          })
          cue('shower')
        },
        'shower',
      )
      option('Change clothes', () => editing(), 'wardrobe')
    }
    if (v.retail) {
      const prices = Object.values(v.rates).filter(Number.isInteger)
      option(
        (v.kind === 'barber' ? 'Cut & color' : 'Try on clothes') +
          ' · from ' +
          money(Math.min(...prices)),
        () => editing(v),
        'fitting',
      )
    }
    const job = offer(area.plan, v, pack)
    if (pack.job?.to === v.uid) {
      option(
        'Deliver ' + pack.job.parcel + ' · +' + money(pack.job.pay),
        () => {
          const payout = handOff(pack, v.uid)
          if (!payout) return
          if (trip.destination?.venue === v.uid)
            trip.destination = trip.nav = null
          pack.receipt = 'Delivered to ' + v.name + ' · +' + money(payout)
          cue('bell')
          toast(pack.receipt + ' · Balance ' + money(pack.cash))
        },
        'deliver',
      )
    } else if (job) {
      option(
        'Delivery to ' + job.destination.name + ' · +' + money(job.pay),
        () => {
          if (pack.job) return
          pack.job = job
          choose(job.destination, false)
          toast(
            job.parcel + ' → ' + job.destination.name + ' · E at the counter',
            4300,
          )
        },
        'collect',
      )
    }
    if (job || v.retail || pack.job?.to === v.uid) {
      const note = document.createElement('p')
      note.textContent =
        (area.plan.mall?.name || '') + '   ·   Wallet ' + money(pack.cash)
      section.append(note)
    }
    panel.querySelectorAll('[data-choice]').forEach(
      (b, i) =>
        (b.onclick = () => {
          const a = v.choices[+b.dataset.choice]
          close()
          visits[v.uid] = true
          switch (a.type) {
            case 'order':
              return store.counter(a.item, v.name, v.uid)
            case 'tip':
              return toast(v.staff + ' · ' + v.tip)
            case 'restroom':
              return store.start('Restroom break', 'rest', 3.4, () =>
                service(trip, model, 'comfort'),
              )
            case 'wrap':
              return store.start('Fitting vinyl wrap', 'wrap', 3.4, () => {
                ride.coat.color.set(a.color ?? models[model].color)
                toast(v.staff + ' · Your car is ready')
              })
            case 'rest':
              return store.start('Resting at ' + v.name, 'rest', 3.5, () => {
                morning = a.hour === 8
                sleep(trip, (a.hour - trip.hour + 24) % 24 || 24, {
                  hotel: true,
                  breakfast: v.breakfast,
                })
                trip.hour = a.hour
                toast(
                  morning
                    ? 'Good morning · 8 AM'
                    : a.hour < 19
                      ? 'Golden hour'
                      : 'After dark · 10 PM',
                )
              })
          }
        }),
    )
  }
  function carRest(exhausted) {
    p.speed = 0
    const resume = trip.auto || !!footPilot
    disengage()
    endSmoke(trip)
    keys.clear()
    store.start(
      exhausted
        ? 'Exhausted · Passed out for two hours'
        : 'Resting in the car · Two hours',
      'rest',
      4.7,
      () => {
        sleep(trip, 2)
        toast('Two hours later · ' + Math.round(trip.energy) + '% energy')
        if (resume && !parked) pilot()
      },
    )
  }
  function hotelSleep(v, hours) {
    endSmoke(trip)
    store.start(
      (hours === 2 ? 'Napping · ' : 'Sleeping · ') + hours + ' h · ' + v.name,
      'rest',
      v.lodge || v.pillow ? 5 : 3.5,
      () => {
        const breakfast = sleep(trip, hours, {
          hotel: true,
          breakfast: v.breakfast,
        })
        morning = trip.hour >= 6 && trip.hour < 11
        toast(
          (breakfast ? 'Breakfast included · ' : 'Rested · ') +
            Math.round(trip.energy) +
            '% energy',
        )
      },
    )
    if (v.lodge || v.pillow) store.action.room = v
  }
  function change() {
    if (modal || store.action) return
    if (parked && area.id === 'route' && stationDistance(p) < 17) {
      const target = store.at(parked, model)
      if (target?.rental) return interact()
      toast('Swell Rentals · Blue storefront to the left of the café')
      return
    }
    if (el('deck').classList.contains('big')) media.handle('KeyX')
    travel()
    el('search').value = 'Swell'
    el('search').dispatchEvent(new Event('input'))
  }
  function handover(next) {
    const a = along(nearestStop(p.s))
    scene.remove(ride.root)
    model = next
    ride = cars[model]
    scene.add(ride.root)
    // Leave the customer at the counter. Only the vehicle moves.
    Object.assign(parked, {
      x: a.x + 10.85 * Math.cos(a.angle) - 10.36 * Math.sin(a.angle),
      z: a.z - 10.85 * Math.sin(a.angle) - 10.36 * Math.cos(a.angle),
      angle: a.angle + Math.PI,
      s: a.s + 10.36,
      speed: 0,
    })
    parked.s = project(parked.x, parked.z, a.s).s
    trip.limit = Math.min(trip.limit, maxCruise(models[model]))
    trip.windowOpen = trip.arm = trip.lean = trip.roof = false
    trip.aperture = 0
    trip.destination = trip.nav = null
    view = 0
    refresh = -1
  }
  function cycleWipers() {
    trip.wipers = ((trip.wipers || 0) + 1) % wiperModes.length
    toast('Wipers · ' + wiperModes[trip.wipers])
  }
  function cameraMode() {
    if (parked && seat?.table && !seat.rising) {
      if (tableView) {
        p.angle = tableView.yaw
        pitch = tableView.pitch
        tableView = null
      } else {
        tableView = { seat, yaw: p.angle, pitch }
        p.angle = seat.angle
        pitch = seat.pier ? -0.435 : -0.62
      }
      return
    }
    if (parked) {
      pitch = -0.04
      toast('Drag to look around')
      return
    }
    view = view >= 3 ? 0 : view + 1
    trip.lean = trip.roof = false
    pitchView = 0
    orbit = 0
    toast(['Chase view', 'Wide view', 'Hood view', 'Driver seat'][view])
  }
  const customize = studio(
    renderer,
    cars,
    () => model,
    (save, persisted) => {
      close()
      if (creating) {
        creating = false
        autosave()
        startFilm?.()
        return
      }
      if (save) autosave()
      if (save)
        toast(
          persisted
            ? 'Your changes are saved'
            : 'Applied for this session · Storage unavailable',
        )
    },
    pack,
  )
  function editing(v = null) {
    if (store.action) return
    finishTransfer()
    close()
    modal = 'studio'
    customize(v)
  }
  el('personalize').onclick = () => editing()
  const record = reel(renderer.domElement, captureAudio, toast)
  el('recordTrip').onclick = () => {
    close()
    record()
  }
  el('resume').onclick = close
  el('pause').onclick = pause
  el('camera').onclick = cameraMode
  el('audio').onclick = toggle
  el('trip').onclick = travel
  const roadsideStories = travelGuide(el('hud'), places, {
    notes: () => notes(),
    navigate: (dest) => choose(dest, false),
    // On a phone an open story covers the road.
    quiet: fingers,
  })
  addEventListener('keydown', (e) => {
    if (modal === 'studio') return
    if (
      !['INPUT', 'SELECT', 'TEXTAREA'].includes(e.target.tagName) &&
      (e.code === 'F1' || (e.code === 'Slash' && e.shiftKey))
    ) {
      e.preventDefault()
      if (!e.repeat) help()
      return
    }
    if (
      !e.repeat &&
      e.code === 'Digit8' &&
      (!modal || modal === 'pause') &&
      !['INPUT', 'SELECT'].includes(e.target.tagName)
    )
      return editing()
    if (['INPUT', 'SELECT'].includes(e.target.tagName) && e.code !== 'Escape')
      return
    if (
      !modal &&
      e.code === 'Tab' &&
      !parked &&
      (el('deck').hidden || !el('deck').classList.contains('big'))
    ) {
      e.preventDefault()
      if (!e.repeat) cabin.toggle()
      return
    }
    if (cabin.open && ['Escape', 'KeyU', 'KeyX', 'KeyI'].includes(e.code)) {
      cabin.hide()
      if (e.code === 'Escape') return
    }
    if (!modal && e.shiftKey && e.code === 'KeyR') {
      if (!e.repeat) record()
      return
    }
    if (
      activeRide &&
      !(activeRide.site === area.boardwalk && e.code.startsWith('Arrow')) &&
      !modal &&
      !['Escape', 'KeyP', 'Digit7', 'KeyM'].includes(e.code)
    ) {
      if (!e.repeat && ['KeyG', 'KeyF', 'KeyE'].includes(e.code)) leaveRide()
      return
    }
    if (parked && !modal && !e.repeat && e.code === 'KeyL') {
      if (nearCityPier() && !store.action && !transfer && !spring.air) {
        const site = area.boardwalk
        stow()
        disengage()
        open('shop')
        const inland = site.extra && !site.deckNear(p.x, p.z, 28)
        const rows = [...site.walks]
          .sort((a, b) =>
            inland
              ? Number(site.deckNear(a.x, a.z)) -
                Number(site.deckNear(b.x, b.z))
              : 0,
          )
          .map((q) => [
            q.id,
            q.name,
            visits[site.id + '-' + q.id] ? 'Visited' : 'Walk here',
            Math.round(gap(q, p)) + ' m',
          ])
        if (site.extra)
          rows.unshift([
            'drive',
            'Drive to Fort Point',
            'Return to your car via the waterfront',
            'Auto',
          ])
        rows.push([
          'car',
          'Parked car',
          'Return to your vehicle',
          Math.round(gap(parked, p)) + ' m',
        ])
        return pierMenu(
          el('window'),
          inland ? site.extra : site,
          site.extra ? 'Waterfront walks' : 'Pier walks',
          'Choose a destination. Press G or walk to take over.',
          rows,
          close,
          (key) => {
            close()
            if (key === 'drive')
              return choose({ ...journeyEnd, scenic: site.extra.scenic }, true)
            if (key === 'car') return pilot()
            if (seat) stand()
            const goal = site.walks.find((q) => q.id === key)
            footPilot = {
              path: [],
              wait: 0,
              retries: 0,
              byway: goal,
              stops: site.route(p, goal, footClear),
            }
            trip.footAssist = 'Walking to ' + goal.name
            keys.clear()
          },
        )
      }
      if (area.byway && cliffAt(p.x, p.z) && cliffAt(parked.x, parked.z)) {
        disengage()
        open('shop')
        return walkChoices(el('window'), p, parked, close, walkBluff)
      }
      const coast = promenadeHere()
      if (coast) return localGuide(coast.site)
    }
    if (!modal && !e.repeat && media.handle(e.code)) return
    if (
      ['ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight', 'Space'].includes(
        e.code,
      )
    )
      e.preventDefault()
    if (e.repeat) return
    if (transfer && !modal && !['Escape', 'KeyP'].includes(e.code)) {
      if (e.code === 'KeyG') return pilot()
      if (['KeyW', 'KeyA', 'KeyS', 'KeyD', 'Space'].includes(e.code))
        keys.add(e.code)
      return
    }
    if (!modal && e.code.startsWith('Arrow')) {
      keys.add(e.code)
      return
    }
    if (e.code === 'Escape' && modal) {
      close()
      return
    }
    if (['KeyP', 'Escape'].includes(e.code)) {
      pause()
      return
    }
    if (e.code === 'KeyT') {
      travel()
      return
    }
    if (modal) return
    if (
      (footPilot || trip.awaitPower) &&
      [
        'KeyW',
        'KeyA',
        'KeyS',
        'KeyD',
        'KeyF',
        'KeyE',
        'Space',
        'KeyR',
      ].includes(e.code)
    )
      disengage()
    if (e.code === 'KeyG') return pilot()
    if (
      store.action &&
      ((parked && !consumable(store.action.kind)) ||
        !['KeyW', 'KeyS', 'KeyA', 'KeyD', 'Space'].includes(e.code))
    )
      return
    if (
      !parked &&
      !trip.auto &&
      ['BracketLeft', 'BracketRight', 'Backslash'].includes(e.code)
    ) {
      const side =
        e.code === 'BracketLeft' ? -1 : e.code === 'BracketRight' ? 1 : 2
      trip.signal = trip.signal === side ? 0 : side
      signalUntil = time + (side === 2 ? 86400 : 7)
      return
    }
    if (e.code === 'Semicolon' && !e.repeat) return roadsideStories.toggle()
    if (e.code === 'Digit0') return notes()
    if (e.code === 'Digit9') {
      meter.toggle()
      return
    }
    if (e.code === 'Digit7') {
      captureNext = true
      return
    }
    if (e.code === 'Digit6' && parked) {
      lens = !lens
      if (lens)
        toast(
          'Camera · Drag to aim · Scroll to zoom · 7 to save · 6 to lower',
          3900,
        )
      return
    }
    if (e.code === 'Digit6' && !parked) {
      cabin.hide()
      view = view === 6 && (!e.shiftKey || rig.cinema) ? 0 : 6
      trip.lean = trip.roof = false
      orbit = pitchView = intro = 0
      rig.reset(view === 6 && e.shiftKey)
      toast(
        rig.cinema
          ? 'Director · Drag for manual control'
          : view === 6
            ? 'Tracking · Drag to orbit · Scroll to zoom · 7 to save'
            : 'Chase view',
      )
      return
    }
    if (e.code === 'Home') {
      finishTransfer()
      intro = 0
      if (parked) {
        p.angle = facing
        pitch = -0.134
      }
      rig.reset()
      orbit = pitchView = 0
      return
    }
    if (parked && ['KeyJ', 'KeyK'].includes(e.code)) return activity(e.code)
    if (parked && ['KeyE', 'KeyF', 'KeyR', 'Space'].includes(e.code)) stow()
    const cabinKey = ['KeyJ', 'KeyK', 'KeyL', 'KeyY', 'KeyZ'].indexOf(e.code)
    if (cabinKey !== -1) {
      cabinControl(cabinKey)
      return
    }
    if (e.code === 'KeyQ') {
      if (seat?.table) return tableMenu()
      store.undo()
      return
    }
    if (parked && e.code === 'Space') {
      if (seat) {
        stand()
        return
      }
      if (shoreFoot?.swim) return
      if (!store.action) spring.press()
      return
    }
    if (
      parked &&
      spring.state !== 'ready' &&
      [
        'KeyE',
        'KeyF',
        'KeyZ',
        'KeyV',
        'KeyB',
        'Digit1',
        'Digit2',
        'Digit3',
        'Digit4',
      ].includes(e.code)
    )
      return
    if (/^Digit[1-4]$/.test(e.code)) {
      store.use(['food', 'water', 'meal', 'coffee'][Number(e.code.at(-1)) - 1])
      return
    }
    if (['Equal', 'Minus', 'NumpadAdd', 'NumpadSubtract'].includes(e.code)) {
      trip.limit = clamp(
        trip.limit + (['Equal', 'NumpadAdd'].includes(e.code) ? 5 : -5),
        20,
        maxCruise(models[model]),
      )
      toast('Cruise set to ' + trip.limit + ' mph')
      return
    }
    if (['KeyW', 'KeyS', 'KeyA', 'KeyD', 'Space'].includes(e.code) && trip.auto)
      disengage()
    keys.add(e.code)
    if (e.code === 'Slash' && !parked) cycleWipers()
    if (e.code === 'Digit5' && !parked) cabinControl(9)
    if (e.code === 'KeyB') supplies()

    if (e.code === 'KeyF') exit()
    if (e.code === 'KeyR') reset()
    if (e.code === 'KeyC') cameraMode()
    if (e.code === 'KeyV') change()
    if (e.code === 'KeyM') toggle()
    if (e.code === 'KeyE') {
      if(courtBay() && !store.action) {
        if(trip.charging) {
          trip.awaitPower=false
          store.start('Returning cable','reach',1.2,()=>{trip.charging=null})
        } else if(trip.tanks[model]<99.99) {
          store.start('Connecting cable','reach',1.45,()=>service(trip,model,'fuel'))
        } else toast('Fully charged')
        return
      }
      const space = parkingOffer()
      if (space && startParking(space, false, true)) return
      if (area.id === 'route' || seat || chair() || (parked && nearCityPier()))
        interact()
      else if (parked && current) shop()
      else if (parked && pedestrian) {
        if (pedestrian.local) {
          toast(
            pedestrian.name +
              ' · ' +
              greetLocal(visits, area.plan, pedestrian.local, trip.hour),
            4700,
          )
          pendingSave = true
          return
        }
        const name = pedestrian.name
        const hello = visits[name]
          ? 'Hey, good to see you again!'
          : area.plan.tip
        toast(name + ' · ' + hello)
        visits[name] = true
      } else if (
        !parked &&
        area.id !== 'route' &&
        !area.plan?.junction &&
        !area.plan?.gateway &&
        nearEntry()
      )
        go(
          'route',
          excursionExit(area.plan,trip.destination),
          trip.destination
            ? trip.destination.s < p.s
            : area.plan.station === length,
        )
      else if (parkedDistance() < 4.5) exit()
    }
  })
  addEventListener('keyup', (e) => keys.delete(e.code))
  addEventListener('blur', () => {
    keys.clear()
    drag = false
  })
  background(() => previous, frame)
  touchControls()
  const canvas = renderer.domElement,
    raycaster = new T.Raycaster()
  const label = document.createElement('div')
  label.id = 'partLabel'
  document.body.append(label)
  let tap = null,
    honk = false,
    finger = null,
    was = [0, 0]
  function clearPart() {
    label.hidden = true
    canvas.style.cursor = ''
  }
  function pick(e) {
    if (view !== 3 || parked || modal || e.target !== canvas) return
    raycaster.setFromCamera(
      {
        x: (e.clientX / innerWidth) * 2 - 1,
        y: 1 - (e.clientY / innerHeight) * 2,
      },
      camera,
    )
    return raycaster.intersectObjects(inside.interactive, false)[0]
  }
  canvas.onpointerdown = (e) => {
    finger = e.pointerId
    was = [e.clientX, e.clientY]
    tap = pick(e)
    honk = tap?.object.userData.control.id === 'horn'
    drag = true
    canvas.setPointerCapture(e.pointerId)
    clearPart()
  }
  canvas.addEventListener('wheel', (e) => {
    if (!modal && parked && lens) {
      e.preventDefault()
      lensAngle = clamp(
        lensAngle * Math.exp(e.deltaY * (e.deltaMode === 1 ? 0.023 : 0.0014)),
        9,
        74,
      )
      return
    }
    if (!modal && !parked && view === 6) {
      e.preventDefault()
      rig.zoom(e.deltaY * (e.deltaMode === 1 ? 16 : 1))
      return
    }
    const selected = pick(e)?.object.userData.control.id
    if (selected === 'audio') {
      const volume = el('volume')
      volume.value = clamp(+volume.value - Math.sign(e.deltaY) * 5, 0, 100)
      volume.dispatchEvent(new Event('input'))
      toast('Music volume · ' + volume.value + '%')
    }
    if (selected === 'pilot') {
      el(e.deltaY < 0 ? 'more' : 'less').click()
      toast('Cruise · ' + trip.limit + ' mph')
    }
  })
  canvas.onpointerleave = clearPart
  canvas.onpointercancel = () => {
    drag = honk = false
    tap = null
  }
  addEventListener('pointerup', (e) => {
    if (tap && drag && !modal && e.target === canvas) {
      const { id } = tap.object.userData.control
      if (id === 'display' && tap.uv.y > 0.88 && tap.uv.x < 0.17) {
        const gear = ['P', 'R', null, 'D'][
          clamp(Math.floor((tap.uv.x * 768 - 10) / 25), 0, 3)
        ]
        if (gear) selectGear(gear)
      } else if (id === 'display') media.dashboard(tap.uv)
      else if (typeof id === 'string' && id.startsWith('mirror:'))
        cabin.adjust(id.slice(7))
      else if (id === 'audio') el('playTrack').click()
      else if (id === 'wipers') cycleWipers()
      else if (id === 'pilot') pilot()
      else if (id !== 'horn') cabinControl(id)
    }
    tap = null
    drag = honk = false
  })
  addEventListener('pointermove', (e) => {
    if (!drag) {
      const part = pick(e)?.object.userData.control
      if (part && !el('hud').classList.contains('cinema')) {
        label.hidden = false
        label.textContent = part.label
        label.style.left = Math.min(innerWidth - 138, e.clientX + 15) + 'px'
        label.style.top = Math.max(0, e.clientY - 36) + 'px'
        canvas.style.cursor = 'pointer'
      } else clearPart()
    }
    if (drag && e.pointerId !== finger) return
    // Safari does not tell how far a finger moved.
    const [x, y] =
      e.pointerType === 'touch'
        ? [e.clientX - was[0], e.clientY - was[1]]
        : [e.movementX, e.movementY]
    was = [e.clientX, e.clientY]
    if (drag && (e.pointerType === 'touch' ? Math.hypot(x, y) > 2 : x || y)) tap = null
    if (!drag || modal) return
    aim(-x * (parked || view === 6 ? 0.005 : 0.007), -y * 0.004)
  })
  function aim(horizontal, vertical) {
    if (transfer) return
    if (parked) {
      const sensitivity = lens ? lensAngle / 69 : 1
      p.angle += horizontal * sensitivity
      pitch = clamp(pitch + vertical * sensitivity, -1.51, 1.62)
    } else if (view === 6) rig.rotate(-horizontal / 0.005, -vertical / 0.004)
    else {
      orbit += horizontal
      pitchView = clamp(pitchView + vertical, -1.55, 1.83)
    }
  }
  const key = (k) => Number(keys.has(k))
  // The rig origin is above the sole. Include the room slab exactly once,
  // even when one foot is on the pavement and the other is inside.
  function districtSole(x,z,ground) {
    return ground + (area.plan.locate(x,z)?.inside ? area.plan.shell.floor : 0) + .025
  }
  function walkingSurface(beach) {
    if (
      area.id === 'route' &&
      !strandAt(p)?.sand &&
      (cliffAt(p.x, p.z) ||
        waterfrontAt(p.x, p.z) ||
        strandAt(p) ||
        coffeeFloor(p.x, p.z) != null)
    ) {
      const gradeHeight = area.height(p.x, p.z)
      return { floor: gradeHeight + 0.016, gradeHeight, contact: true }
    }
    let floor = area.plan?.locate(p.x, p.z)?.inside
      ? area.plan.shell.floor
      : 0.019 + (area.plan?.street?.ground(p.x, p.z) || 0)
    if (area.id === 'route' && stationDistance(p) < 16) {
      const q = along(nearestStop(p.s))
      if (
        (p.x - q.x) * Math.cos(q.angle) - (p.z - q.z) * Math.sin(q.angle) >
        14.7
      )
        floor = 0.066
    }
    if (area.id === 'route' && p.s > 15480 && p.s < 18030) {
      const q = project(p.x, p.z, p.s)
      if (q.d > 6.45 && q.d < 9 && !(q.side < 0 && approach(p.s))) floor = 0.071
    }
    if (area.id === 'route' && onPier(p.x, p.z, 0) === true)
      return { floor: 0.019, gradeHeight: 0, contact: false }
    if (area.id === 'route') {
      const at = around(p, along)
      if (
        at &&
        (onWalk(at) || (at.x < -12.48 && at.x > -17.6 && Math.abs(at.z) < 9.45))
      )
        return { floor: 0.017, gradeHeight: 0, contact: false }
    }
    const groundPoint = area.id === 'route' ? project(p.x, p.z, p.s) : null
    const onTerrain =
      groundPoint &&
      groundPoint.d > ridge.width(p.s) + 0.07 &&
      !approach(p.s) &&
      !(groundPoint.side > 0 && stationDistance(p) < 16) &&
      !(p.s > 15480 && p.s < 18030 && groundPoint.d < 9)
    const contact =
      onTerrain || beach || (area.plan?.grade && area.height(p.x, p.z) > 0)
    let gradeHeight = 0
    if (contact) {
      gradeHeight = area.height(p.x, p.z)
      floor = area.plan?.grade?.grid ? districtSole(p.x,p.z,gradeHeight) : gradeHeight + (area.plan?.locate(p.x,p.z)?.inside ? area.plan.shell.floor : .019)
    }
    return { floor, gradeHeight, contact }
  }
  function supportAt(x, z) {
    const root = ride.root
    let hit = roofAt(
      x,
      z,
      parked,
      roofs[model],
      root.position.y,
      root.rotation.x,
    )
    if (hit) return { ...hit, id: ride }
    for (const t of traffic) {
      if (!t.root.visible || !t.enabled) continue
      hit = roofAt(
        x,
        z,
        bumper(t),
        t.roof,
        t.root.position.y,
        t.root.rotation.x,
      )
      if (hit) return { ...hit, id: t }
    }
    const bay = area.bayAt?.(x, z)
    if (bay) {
      hit = roofAt(x, z, bay, bay.roof, bay.y, bay.pitch)
      if (hit) return { ...hit, id: bay, bay }
    }
    if (area.id === 'route') {
      const q = project(x, z, p.s)
      const edge = railAt(q, 0.27)
      if (edge && !ridge.bridge(q.s))
        return {
          id: 'rail',
          rail: true,
          gap: Math.abs(q.d - edge) - 0.12,
          y: 0.79,
          peak: 0.79,
        }
    }
    return null
  }
  function walk(dt) {
    if (outing.cast && ['KeyW', 'KeyA', 'KeyS', 'KeyD'].some(key)) stow()
    if (outing.cast && !outing.cast.tug && lure(time, outing.cast) === 'bite') {
      outing.cast.tug = true
      cue('tug')
    }
    if (outing.cast && lure(time, outing.cast) === 'missed') {
      stow()
      toast('It got away · J to cast again')
    }
    if (outing.ride === 'board' && (!shoreFoot || shoreFoot.offset < -2)) stow()
    if (
      outing.ride === 'bike' &&
      (shoreFoot?.depth > 0 || area.plan?.locate(p.x, p.z)?.inside)
    )
      stow()
    if (seat && (key('KeyW') || key('KeyS') || key('KeyA') || key('KeyD')))
      stand()
    if ((store.action && !consumable(store.action.kind)) || seat) {
      gait.stop()
      lastPace = turnLean = effort = 0
      stride = damp(stride, 0, 16, dt)
      return
    }
    const f = footPilot?.moving ? 1 : key('KeyW') - key('KeyS'),
      side = key('KeyD') - key('KeyA')
    const run =
      !store.action &&
      trip.food > 0 &&
      trip.water > 0 &&
      trip.energy > 7 &&
      (key('ShiftLeft') || key('ShiftRight'))
    let [dx, dz] = gait.move(
      p.angle,
      f,
      side,
      outing.ride === 'bike'
        ? run
          ? 8.9
          : 5.1
        : outing.ride === 'board'
          ? boardPace(shoreFoot.phase, run) *
            fitted(pack, region.outfitter, 'board')
          : shoreFoot?.swim
            ? run
              ? 2.05
              : 1.24
            : (run
                ? time < boost
                  ? 5.42
                  : 4.38
                : trip.energy < 8
                  ? 1.14
                  : 1.48) *
              (shoreFoot?.depth > 0 ? 0.52 : shoreFoot ? 0.89 : 1) *
              (1 - 0.2 * spring.load),
      dt,
      spring.air,
      spring.vault,
    )
    // Read slope in the direction of travel, including strafe and reverse.
    // Use a shoe-length probe for stability at triangle edges.
    const travel = Math.hypot(dx, dz)
    const terrainWalk =
      area.plan?.grade ||
      (area.id === 'route' &&
        project(p.x, p.z, p.s).d > 6.55 &&
        !approach(p.s) &&
        onPier(p.x, p.z, 0) !== true)
    let grade = 0
    if (!spring.air && !spring.perch && terrainWalk && travel > 0.00001) {
      grade =
        (area.height(p.x + (0.32 * dx) / travel, p.z + (0.32 * dz) / travel) -
          area.height(p.x, p.z)) /
        0.32
      const adjustment = slopePace(grade)
      dx *= adjustment
      dz *= adjustment
    }
    const elevated = spring.air || spring.perch
    const current = elevated ? supportAt(p.x, p.z) : null
    function clear(x, z) {
      // A curb is a step, not a slope. Bound its height independently
      // of frame length, but still require both foot and obstacle tests.
      const step =
        !elevated &&
        area.id === 'route' &&
        terrainWalk &&
        (strandAt(p, x, z) ||
          strandAt(p) ||
          cliffAt(x, z) ||
          cliffAt(p.x, p.z) ||
          waterfrontAt(x, z) ||
          waterfrontAt(p.x, p.z) ||
          coffeeFloor(x, z) != null ||
          coffeeFloor(p.x, p.z) != null ||
          branchAt(p.s, x, z, 2.25) ||
          blockAt(x, z, 3))
          ? 0.174
          : !elevated && area.plan?.grade?.grid
            ? 0.195 // raised kerb or uncovered slab beside a graded street
            : 0.006
      if (
        !spring.perch &&
        terrainWalk &&
        (!spring.air || area.height(x, z) > spring.y + 0.07) &&
        Math.abs(area.height(x, z) - area.height(p.x, p.z)) >
          Math.max(step, 0.006 + 0.78 * Math.hypot(x - p.x, z - p.z))
      )
        return false
      if (!elevated && footClear(x, z)) return true
      // Only ignore the contacted object. Walls, people and neighbouring
      // vehicles remain solid. Always allow stepping out of the shoulder pad.
      const at = supportAt(x, z)
      if (at) {
        const from = elevated ? current : supportAt(p.x, p.z)
        const leaving = from?.id === at.id && from.gap <= at.gap && from.gap > 0
        const grounded = spring.perch?.id === at.id
        if (!leaving && !grounded && (!spring.air || spring.y < at.y - 0.025))
          return false
      }
      return valid(x, z, 0.27, at)
    }
    const startX = p.x,
      startZ = p.z
    // First try the true displacement. At a contact, slide in the
    // most aligned free direction with only the tangential speed.
    if (clear(p.x + dx, p.z + dz)) {
      p.x += dx
      p.z += dz
    } else {
      for (const theta of [0.22, 0.44, 0.68, 0.91, 1.15, 1.37, 1.51]) {
        const c = Math.cos(theta),
          s = Math.sin(theta)
        const slide = (dir) => {
          const x = p.x + c * (dx * c - dir * dz * s),
            z = p.z + c * (dz * c + dir * dx * s)
          if (!clear(x, z)) return false
          p.x = x
          p.z = z
          return true
        }
        if (slide(-1) || slide(1)) break
      }
    }
    const moving = Math.hypot(p.x - startX, p.z - startZ)
    const oldFacing = facing
    if (moving > 0.00001) {
      const target = Math.atan2(startX - p.x, startZ - p.z)
      const rate = (7.3 - 1.9 * running) * dt
      facing += clamp(
        Math.atan2(Math.sin(target - facing), Math.cos(target - facing)) *
          (1 - Math.exp(-dt * 14)),
        -rate,
        rate,
      )
    }
    const pace = moving / Math.max(0.00001, dt)
    // Anticipate hills and acceleration through the trunk, with smaller
    // counter-rotation in the neck to steady the eyes.
    effort = damp(
      effort,
      clamp(
        grade * 2 + ((pace - lastPace) / Math.max(dt, 0.001)) * 0.052,
        -0.72,
        1.25,
      ),
      9,
      dt,
    )
    lastPace = pace
    if (outing.ride === 'board')
      pack.boardMeters = (pack.boardMeters || 0) + moving
    stride = damp(stride, Math.min(1, pace / 1.17), 17, dt)
    running = damp(running, T.MathUtils.smoothstep(pace, 1.62, 3.91), 12, dt)
    turnLean = damp(
      turnLean,
      clamp(((facing - oldFacing) / Math.max(0.001, dt)) * 0.16, -1, 1),
      10,
      dt,
    )
    if (!spring.air)
      phase += (moving * phaseRate(running)) / Math.max(0.67, stride)
    // Land out of a stop with one ankle carrying the weight. Do not
    // resume from a frozen aerial run pose on the next key press.
    if (!f && !side && stride < 0.005) {
      phase = (Math.floor(phase / Math.PI) + 0.51) * Math.PI
      running = 0
    }
    if (area.id === 'route') {
      const q = project(p.x, p.z, p.s)
      const r = trailAt(parked?.s)
      p.s =
        cliffAt(p.x, p.z)?.site.s ??
        strandAt(p)?.site.s ??
        waterfrontAt(p.x, p.z)?.site.s ??
        (r &&
        q.d > 16 &&
        (q.side < 0 || q.d > 64) &&
        terrainSample(p.x, p.z)?.r === r
          ? r.station
          : (blockAt(p.x, p.z, 4)?.s ?? q.s))
    }
    if (spring.state !== 'ready' || spring.perch) {
      const beach = beachState()
      const { floor } = walkingSurface(beach)
      let obstacle = 0
      if (spring.state === 'gather' && travel > 0.0001 && !outing.ride) {
        // Probe in the requested direction even when the player is already
        // pressing against the steel. Unobstructed jumps keep their normal arc.
        for (let d = 0.12; d < (run ? 3.1 : 1.36); d += 0.22) {
          const top = supportAt(
            p.x + (d * dx) / travel,
            p.z + (d * dz) / travel,
          )
          if (top && top.id !== spring.perch?.id)
            obstacle = Math.max(obstacle, top.peak - floor - spring.lift)
        }
      }
      const event = spring.step(
        dt,
        floor,
        running,
        beach?.depth || 0,
        phase,
        supportAt(p.x, p.z),
        obstacle,
      )
      if (event === 'launch') cue('pushOff')
      if (event === 'land') {
        const wet = beach?.depth > 0
        if (beach && !spring.perch)
          dust.scatter(time, p, floor, wet, facing, pace, spring.impact)
        cue(
          wet
            ? 'splashDown'
            : beach
              ? 'landSand'
              : shelteredRoom() || onPier(p.x, p.z, 0) === true
                ? 'landWood'
                : 'land',
        )
        touchdown = true
        phase = Math.ceil(phase / Math.PI) * Math.PI
      }
    }
    bob = phase
  }
  function drive(dt) {
    if (trip.charging) {
      p.speed = 0
      return
    }
    const m = models[model],
      hand = key('Space')
    const throttle = trip.tanks[model] <= 0 ? 0 : key('KeyW') - key('KeyS')
    const turn = wheel(key('KeyA') - key('KeyD'))
    const arcade = trip.handling === 'arcade'
    steer = rackInput(steer, turn, dt, trip.handling)
    const crossing =
      area.id === 'route' && beachReach(p.s) ? project(p.x, p.z, p.s) : null
    const soft =
      crossing &&
      crossing.side < 0 &&
      crossing.d > 7 &&
      !cliffAt(p.x, p.z) &&
      !blockAt(p.x, p.z, 2)
    const beach =
      soft ||
      (area.plan?.beach &&
        p.x < area.plan.beach.edge &&
        Math.abs(p.z - area.plan.beach.pier) > area.plan.beach.gap)
    const limit = Math.min(
      Math.min(trip.comfort, trip.water, trip.food) <= 0 ? 15 : Infinity,
      beach ? (model === 1 ? 25 : 13) : m.top,
    )
    let speed =
      p.speed + m.accel * dt * throttle * (throttle * p.speed < 0 ? 2.1 : 1)
    const drag =
      (hand ? 17 : trip.tanks[model] <= 0 ? 3 : 1.05) +
      0.00195 * speed ** 2 +
      (Math.abs(speed) > limit ? 13 : 0)
    speed = clamp(
      Math.sign(speed) * Math.max(0, Math.abs(speed) - drag * dt),
      -12,
      m.top,
    )
    if (model === 3)
      speed = accelerate(p.speed, throttle, hand, dt, trip.rain || 0, limit)
    if (coastRelease > 0) {
      // Let power taper as the driver takes over. Braking has priority.
      coastRelease = Math.max(0, coastRelease - dt)
      if (!hand && throttle >= 0 && p.speed > 0 && trip.tanks[model] > 0)
        speed = T.MathUtils.lerp(
          speed,
          clamp(p.speed + dt * (trip.thrust || 0), 0, m.top),
          T.MathUtils.smoothstep(coastRelease, 0, 0.38),
        )
      else coastRelease = 0
    }
    // Account for acceleration at the tire before adding grade or sand drag.
    const tireAcceleration = dt > 0 ? (speed - p.speed) / dt : 0
    if (area.id === 'route' && Math.abs(speed) > 0.2 && !hand) {
      const gravity =
        9.81 * ridge.grade(p.s) * Math.cos(p.angle - along(p.s).angle)
      speed = Math.min(limit, speed - gravity * dt)
    }
    manualThrust = dt > 0 ? (speed - p.speed) / dt : 0
    if (soft) {
      const roll = Math.sign(speed)
      const slope =
        (area.height(
          p.x - Math.sin(heading) * 1.4,
          p.z - Math.cos(heading) * 1.4,
        ) -
          area.height(p.x, p.z)) /
        1.4
      speed =
        roll *
        Math.max(
          0,
          Math.abs(speed) -
            dt * (1.1 + Math.abs(speed) * 0.16 + roll * 9.81 * slope),
        )
    }
    const {axle} = m
    let wheelAngle = steer * wheelLimit(m,p.speed,trip.handling)
    if (air.airborne) {
      // Keep wheel input for touchdown, but tires cannot redirect, propel
      // or brake the airborne chassis.
      speed = p.speed * Math.exp(-.005 * dt)
      slipping = false
      scrub = manualThrust = slidePower = 0
    } else {
      slidePower = arcade ? slideInput(slidePower,dt,p.speed,steer,hand,throttle) : 0
      p.angle += impactYaw * dt
      impactYaw *= Math.exp(-6*dt)
      const motion = corner(
        m, trip.handling, dt, speed, p.angle, heading, steer, hand, beach, trip.rain || 0, trip.gravel,
        { acceleration: tireAcceleration, slide: slidePower },
      )
      wheelAngle = motion.wheelAngle
      p.angle = motion.angle
      heading = motion.heading
      slipping = motion.slipping
      scrub = motion.scrub
      speed = motion.speed
    }
    const x = p.x - Math.sin(heading) * speed * dt,
      z = p.z - Math.cos(heading) * speed * dt
    if (
      Math.abs(speed) > 0.04 &&
      area.pushCar?.({ x, z, speed, angle: p.angle })
    ) {
      if (time > nextImpact) {
        cue('bump')
        bump = 0.036
        nextImpact = time + 0.74
      }
      speed *= Math.exp(-dt * 1.9)
    }
    const clean = valid(x, z, 1.09)
    const touch = !clean && area.id === 'route' && project(x, z, p.s)
    const edge = touch && railAt(touch, 1.09)
    const glide = edge ?
      glideAlongRail(
        p,
        along(touch.s).angle,
        heading,
        speed,
        dt,
        touch.side * (project(p.x, p.z, p.s).d < edge ? -1 : 1),
        (u, v) => valid(u, v, 0.97),
      )
      : !clean && trip.handling === 'arcade'
        ? brushPast(p, heading, speed, dt, steer, (u,v) => valid(u,v,1.09))
        : null
    if (clean) {
      p.x = x
      p.z = z
    } else if (glide) {
      p.x = glide.x
      p.z = glide.z
      p.angle = glide.angle
      heading = glide.heading
      speed = glide.speed
      if (time > nextImpact && Math.abs(speed) > 3) {
        bump = 0.026
        cue('bump')
        nextImpact = time + 1.1
      }
    } else {
      // Slide tangentially along obstacles, with space to steer away from rest.
      const freeX = valid(x, p.z, 0.97),
        freeZ = valid(p.x, z, 0.97)
      if (freeX && (!freeZ || Math.abs(x - p.x) > Math.abs(z - p.z))) p.x = x
      else if (freeZ) p.z = z
      if (Math.abs(speed) < 3.5 && throttle)
        p.angle += steer * dt * throttle * 0.92
      speed *= Math.exp(-dt * 12)
    }
    if (area.id === 'route') {
      p.s =
        cliffAt(p.x, p.z)?.site.s ??
        blockAt(p.x, p.z, 3)?.s ??
        project(p.x, p.z, p.s).s
      if (p.s <= 0.1 || p.s >= length - 0.1) {
        const link = nearby()
        if (link?.gateway) rebase(link, true)
        return
      }
    }
    p.speed = speed
    if (area.id === 'route' && arcade && (Math.abs(speed)>8 || air.lift || air.compression)) {
      const at = project(p.x,p.z,p.s)
      if (at.d <= ridge.width(p.s) || air.airborne) {
        const hit = flight.advance(p.s,speed,Math.cos(heading-along(p.s).angle),dt)
        if (hit > .65) {
          cue('touchdown',Math.min(1,hit/5))
          speed *= Math.exp(-.009*hit)
          p.speed = speed
        }
      } else flight.reset()
    } else flight.reset()
    ride.brake.color.set(throttle < 0 || hand ? 0xff824d : 0xff1421)
    ride.wheels.forEach((w, i) => {
      w.rotation.order = 'YXZ'
      const rear = w.position.z > 0
      const rotation = rear && arcade && !air.airborne ? hand ? 0 : 1 + Math.abs(slidePower)*.34 : 1
      w.rotation.x -=
        (speed * rotation * dt) / (w.userData.radius ?? (model === 0 ? 0.4 : 0.35))
      if (i % 2 === 0) {
        const tangent = Math.tan(wheelAngle)
        w.rotation.y = Math.atan(
          tangent / (1 + (w.position.x * tangent) / axle),
        )
      }
    })
  }
  let pass = 0,
    pan = 0
  function flow(dt) {
    area.crossing?.tick(dt, traffic, parked || p)
    const car = parked || p,
      road = area.id === 'route'
    const mapped = area.avenues && p.x > area.plan.avenues.inlandFrom
    if (mapped) {
      const a = area.avenues
      a.update(
        dt,
        p,
        car,
        trip.density,
        !!parked,
        trip.rain || 0,
        (q) => !area.blocked(q.x, q.z, 1.04),
        town,
      )
      if (!trip.auto && time > signalUntil) trip.signal = 0
      for (const t of traffic) {
        if (t.pushed) {
          a.fleet[t.i] = null
          continue
        }
        const v = a.fleet[t.i]
        t.enabled = !!v
        if (!v) {
          t.root.visible = false
          t.local = null
          continue
        }
        if (t.local !== v) {
          t.root.position.set(v.x, 0, v.z)
          t.root.rotation.y = v.angle
        }
        t.local = v
        t.speed = v.speed
        t.signal = v.signal
        t.steering = 0
        t.beforeD = t.d = v.d
      }
      return
    }
    if (traffic.some((t) => t.local)) {
      for (const t of traffic) {
        t.enabled = false
        t.local = null
        t.root.visible = false
      }
      area.avenues?.clear()
    }
    const dir = road
      ? trip.auto
        ? trip.dir
        : Math.cos(car.angle - along(car.s).angle) > 0
          ? 1
          : -1
      : Math.cos(car.angle) > 0
        ? 1
        : -1
    const pt = road ? along(car.s) : null
    const offset = road
      ? ((car.x - pt.x) * Math.cos(pt.angle) -
          (car.z - pt.z) * Math.sin(pt.angle)) *
        dir
      : mainLane
    if (!trip.auto || !driver.following || dir !== driver.sign) {
      resetFlow(driver, car.s)
      if (!trip.auto) driver.lane = driver.target = offset
    }
    Object.assign(driver, {
      physical: offset,
      single: road && ridge.active(car.s, 160),
      noPass:
        road &&
        (ridge.active(car.s, 360) ||
          !!scenicGround(car.s) ||
          roadLimit(car.s + dir * 55, dir, trip.rain || 0) < 22),
      narrow: road && roadLimit(car.s, dir, trip.rain || 0) < 17,
      following: trip.auto,
      manual: !trip.auto,
      sign: dir,
      d: car.s,
      speed: Math.abs(car.speed),
      desired: trip.limit * 0.44704,
      exit:
        (typeof trip.breakAt === 'number' &&
          Math.abs(trip.breakAt - car.s) < 210) ||
        !!(trip.destination && Math.abs(trip.destination.s - car.s) < 210),
    })
    const center = road ? car.s : -car.z
    const merging = recovery?.crossing
    // A vehicle using the coastal street network is outside highway lanes.
    const isolated =
      road && (!!detour || merging != null || Math.abs(offset) > 10)
    const list = [driver]
    const crossing = road && parked ? project(p.x, p.z, p.s) : null
    const active =
      area.plan?.court || trip.density === 0 ? 0 : trip.density === 1 ? 4 : road ? 12 : 8
    const half = road ? 525 : 333
    traffic.forEach((v, i) => {
      if (i >= active) {
        v.root.visible = false
        v.enabled = false
        return
      }
      if (v.pushed) return
      let entering = !v.enabled
      if (!v.enabled) {
        const delta = road
          ? [117, 72, -146, -253, -388, 248, 289, -75, -239, 426, 465, -462][i]
          : [68, 93, -84, -142, 221, 236, -274, -287][i]
        resetFlow(v, center + delta, road ? v.desired : 8)
        v.enabled = true
      }
      if (Math.abs(v.d - center) > half) {
        const dest = center + Math.sign(center - v.d) * (half - 2)
        if (
          !traffic.some(
            (w) =>
              w !== v &&
              w.enabled &&
              w.sign === v.sign &&
              Math.abs(w.d - dest) < 54,
          )
        ) {
          resetFlow(v, dest, road ? v.desired : 8)
          entering = true
        }
      }
      v.beforeD = v.d
      v.beforeLane = v.lane
      v.beforeSteering = v.steering
      v.footCap = crossing
        ? yieldSpeed(
            (crossing.s - v.d) * v.sign,
            crossing.d * crossing.side * v.sign - ridge.centre(v.d, v.lane),
            trip.rain || 0,
          )
        : Infinity
      if (road) {
        // Traffic has to see a stopped or wrong-way car even if the
        // two simulated drivers belong to different traffic streams.
        const closing = ((merging ?? car.s) - v.d) * v.sign
        const across = Math.abs(
          offset * dir * v.sign - ridge.centre(v.d, v.lane),
        )
        const crossingWidth =
          2.2 + 1.6 * Math.abs(Math.sin(car.angle - pt.angle))
        if (
          closing > (merging != null ? 13 : 0) &&
          (recovery || dockDrive || (dir !== v.sign && across < crossingWidth))
        ) {
          const space = Math.max(
            0,
            closing - (merging != null ? 18 : recovery || dockDrive ? 14 : 6.4),
          )
          v.footCap = Math.min(v.footCap, Math.sqrt(10 * space), space * 0.92)
        }
        // Reserve the crossing at a southbound service stop. Opposing
        // traffic yields upstream of the turn until the car clears it.
        const serviceAt =
          typeof trip.breakAt === 'number'
            ? trip.breakAt
            : trip.destination?.wharf ||
                trip.destination?.service ||
                trip.destination?.vista ||
                trip.destination?.pullout
              ? trip.destination.s
              : null
        const crossingSide =
          (trip.destination?.wharf ||
            trip.destination?.vista ||
            trip.destination?.pullout < 0) &&
          !trip.breakAt
            ? -1
            : 1
        const crossingBay =
          merging == null &&
          !detour &&
          dir * crossingSide < 0 &&
          trip.auto &&
          trip.breakTime <= 0 &&
          ((serviceAt != null && Math.abs(car.s - serviceAt) < 105) ||
            offset < 0.7)
        if (crossingBay && v.sign === crossingSide) {
          const gap = ((serviceAt ?? car.s) - v.d) * crossingSide
          if (gap > 0)
            v.footCap = Math.min(
              v.footCap,
              Math.sqrt(8 * Math.max(0, gap - 15)),
            )
        }
        v.footCap = Math.min(v.footCap, roadLimit(v.d, v.sign, trip.rain || 0))
        v.narrow = roadLimit(v.d, v.sign, trip.rain || 0) < 17
        v.single = ridge.active(v.d, 160)
        v.physical = ridge.centre(v.d, v.lane)
        v.noPass =
          ridge.active(v.d, 360) ||
          !!scenicGround(v.d) ||
          roadLimit(v.d + v.sign * 55, v.sign, trip.rain || 0) < 22
        const signal = signalAhead(v, time, trip.rain || 0)
        if (entering && signal) v.speed = Math.min(v.speed, signal.cap)
        v.junction = signal
        list.push(v)
      } else {
        const lane = area.plan.lane(v.sign, -v.d)
        const gap = (-car.z - v.d) * v.sign
        let cap =
          Math.abs(lane - car.x) < 2.32 && gap >= 0
            ? Math.min(8, Math.max(0, (gap - 9) * 0.5))
            : 8
        for (const b of traffic) {
          const gap = (b.d - v.d) * v.sign
          if (b.enabled && b.sign === v.sign && gap > 0)
            cap = Math.min(cap, Math.max(0, (gap - 8) * 0.54))
        }
        if (parked)
          cap = Math.min(
            cap,
            yieldSpeed((-p.z - v.d) * v.sign, p.x - lane, trip.rain || 0),
          )
        if (area.crossing) cap = Math.min(cap, area.crossing.cap(v))
        v.speed += clamp(cap - v.speed, -dt * 7, dt * 2.4)
        v.d += dt * v.sign * v.speed
      }
    })
    driver.junction =
      road &&
      trip.auto &&
      !parked &&
      !recovery &&
      !dockDrive &&
      !detour &&
      !trip.breakTime
        ? signalAhead(driver, time, trip.rain || 0)
        : null
    if (road)
      trafficStep(
        trip.breakTime > 0 || isolated ? list.slice(1) : list,
        dt,
        trip.rain || 0,
      )
    if (!trip.auto && time > signalUntil) trip.signal = 0
  }
  function moveTraffic(dt, previousPose) {
    pass = pan = 0
    const road = area.id === 'route',
      a = parked || p
    const lit = !!trip.signal && !parked && time % 0.78 < 0.425
    if (lit !== blinkLit && trip.signal && !parked) cue(lit ? 'tick' : 'tock')
    blinkLit = lit
    turnLamps[model](parked ? 0 : trip.signal, time)
    for (const t of traffic) {
      const root = t.root
      const clear = (q) =>
        bodyClear(q) &&
        !traffic.some(
          (b) =>
            b !== t &&
            b.enabled &&
            b.root.visible &&
            clearanceHit(q, bumper(b)) > 0,
        )
      const blocked = (q) => {
        const escape =
          !trip.auto &&
          Math.abs(p.speed) > 0.05 &&
          easePast(previousPose, p.speed, q, dt, clear)
        Object.assign(p, escape || { ...previousPose, speed: 0 })
        if (escape && road)
          p.s =
            cliffAt(p.x, p.z)?.site.s ??
            blockAt(p.x, p.z, 3)?.s ??
            project(p.x, p.z, p.s).s
        heading = p.angle
      }
      const shove = (q) => {
        const direction = Math.sign(p.speed) || (key('KeyS') ? -1 : 1)
        const pushed = pushAside(p, q, direction, clear)
        if (!pushed) return false
        const response = impactResponse(p,{speed:t.speed,...q},models[model].chassis.mass,t.mass,heading)
        if (response && response.closing > .1) {
          const {vx,vz,spin}=response
          // Blend the impulse with the already-validated escape direction.
          pushed.vx = pushed.vx*.4 + vx*.6
          pushed.vz = pushed.vz*.4 + vz*.6
          pushed.spin = spin
          if (!trip.auto) {
            p.speed = response.speed
            impactYaw = response.yaw
          }
        }
        t.pushed = pushed
        t.speed = 0
        t.local = null
        root.position.x = pushed.x
        root.position.z = pushed.z
        root.rotation.y = pushed.angle
        t.animate(t, dt, time, 0)
        return true
      }
      if (t.pushed) {
        const q = t.pushed
        if (!trip.density || Math.hypot(p.x - q.x, p.z - q.z) > 85) {
          t.pushed = null
          t.enabled = root.visible = false
          continue
        }
        slide(
          q,
          dt,
          (b) =>
            clear(b) &&
            clearanceHit(a, b) <= 0 &&
            (!parked || Math.hypot(b.x - p.x, b.z - p.z) > 3),
        )
        root.position.x = q.x
        root.position.z = q.z
        root.position.y = road ? ridge.height(project(q.x,q.z,a.s).s)-ridge.height(p.s) : area.height?.(q.x,q.z) ?? 0
        root.rotation.y = q.angle
        if (!parked && clearanceHit(a, q) > 0 && !shove(q) && previousPose) {
          blocked(q)
        }
        t.animate(t, dt, time, 0)
        continue
      }
      if (
        !t.enabled ||
        (road
          ? t.d < 0 || t.d > length || Math.abs(t.d - a.s) > 472
          : !t.local && Math.abs(t.d) > area.plan.style.laneLength)
      ) {
        root.visible = false
        continue
      }
      root.visible = true
      const previousX = root.position.x,
        previousZ = root.position.z,
        previousAngle = root.rotation.y
      const q = road ? along(t.d) : null
      const angle = t.local
        ? t.local.angle
        : (road
            ? q.angle
            : Math.atan(
                (area.plan.lane(t.sign, 1 - t.d) -
                  area.plan.lane(t.sign, -1 - t.d)) /
                  2,
              )) + (t.sign < 0 ? Math.PI : 0)
      const x = t.local
        ? t.local.x
        : road
          ? q.x + ridge.centre(t.d, t.lane) * Math.cos(angle)
          : area.plan.lane(t.sign, -t.d)
      const z = t.local
        ? t.local.z
        : road
          ? q.z - ridge.centre(t.d, t.lane) * Math.sin(angle)
          : -t.d

      const lateral =
        (x - p.x) * Math.cos(p.angle) - (z - p.z) * Math.sin(p.angle)
      const near = Math.max(0, 1 - Math.hypot(p.x - x, p.z - z) / 34)
      if (near > pass) {
        pass = near
        pan = clamp(lateral * 0.23, -1, 1)
      }
      const pose = (u, v, yaw) => {
        root.position.set(
          u,
          road
            ? ridge.height(t.d) - ridge.height(p.s)
            : (area.height?.(u, v) ?? 0),
          v,
        )
        const hill = area.plan?.grade
        const dx=Math.sin(yaw), dz=Math.cos(yaw)
        const slopeAt = (x,z) => Math.atan((area.height(u+x,v+z)-area.height(u-x,v-z))*.5)
        root.rotation.set(
          road ? Math.atan(ridge.grade(t.d) * t.sign) : hill ? -slopeAt(dx,dz) : 0,
          yaw,
          hill ? slopeAt(dz,-dx) : 0,
          'YXZ',
        )
      }
      pose(x, z, angle + (t.steering || 0))
      if (
        (parked && bodyAt(p.x, p.z, root, 0.53)) ||
        (transfer &&
          bodyAt(avatar.root.position.x, avatar.root.position.z, root, 0.53))
      ) {
        t.d = t.beforeD
        t.lane = t.beforeLane
        t.steering = t.beforeSteering
        t.speed = 0
        if (t.local)
          Object.assign(t.local, {
            x: previousX,
            z: previousZ,
            angle: previousAngle,
            speed: 0,
            d: t.local.beforeD,
          })
        pose(previousX, previousZ, previousAngle)
        if (time > nextImpact && !spring.air && !spring.perch) {
          lookBack = time + 0.65
          nextImpact = time + 1.25
          cue('bump')
        }
        t.animate(t, dt, time, 0)
        continue
      }
      const npc = bumper(t)
      const hit = clearanceHit(a, npc)
      if (hit > 0) {
        const prior = { x: previousX, z: previousZ, angle: previousAngle }
        const impact = impactResponse(a,{...npc,speed:t.speed},models[model].chassis.mass,t.mass,parked?a.angle:heading)?.closing || 0
        if (
          !parked &&
          previousPose &&
          clearanceHit(a, prior) > 0 &&
          clearanceHit(a, prior) >= clearanceHit(previousPose, prior) - 1e-7 &&
          (Math.abs(a.speed) > 0.08 || key('KeyW') || key('KeyS')) &&
          shove(prior)
        ) {
          if (time > nextImpact) {
            bump = Math.min(0.083, 0.014 + impact * 0.003)
            cue('bump')
            nextImpact = time + 0.75
          }
          continue
        }
        // Roll each body back to its own last safe pose. Leave the
        // player free to back away even when a car is touching a bumper.
        t.d = t.beforeD
        t.lane = t.beforeLane
        t.steering = t.beforeSteering
        t.speed = 0
        if (t.local)
          Object.assign(t.local, {
            x: previousX,
            z: previousZ,
            angle: previousAngle,
            speed: 0,
            d: t.local.beforeD,
          })
        pose(previousX, previousZ, previousAngle)
        if (
          !parked &&
          previousPose &&
          clearanceHit(a, prior) > 0 &&
          clearanceHit(a, prior) >= clearanceHit(previousPose, prior) - 1e-7
        ) {
          blocked(prior)
        }
        if (!parked && impact > 2.76 && time > nextImpact) {
          bump = 0.092
          cue('bump')
          nextImpact = time + 1.1
        }
        if (!parked && trip.auto && !trip.breakTime && !town) {
          recover('vehicle contact')
          recovery.delay = 0.34
        }
      }
      const distance = Math.hypot(x - p.x, z - p.z)
      root.geometry = t.local
        ? reduced(t.base, distance > 65 ? 2 : distance > 32 ? 1 : 0)
        : t.base
      t.animate(t, dt, time, distance)
    }
  }
  function courtBay(){
    if(!area.plan?.court || !parked || !models[model].electric || seat || transfer)return
    const b=area.plan.court.near(parked)
    return b && Math.hypot(p.x-b.x,p.z-b.z)<4.6 ? b : null
  }
  function nearEntry() {
    const [x, z] = area.data.entry
    return Math.hypot(x - p.x, z - p.z) < 23
  }
  function updateHUD() {
    roadsideStories.update(
      area.id,
      p,
      time,
      !!(
        modal ||
        opening ||
        creating ||
        lens ||
        cabin.adjusting ||
        (view === 3 && trip.driveGear === 'R') ||
        document.hidden ||
        el('hud').classList.contains('cinema') ||
        (el('deck').classList.contains('big') && !el('deck').hidden)
      ),
    )
    if (modal === 'travel') refreshPlanner?.(area, time)
    let hint = ''
    current = null
    if (parked) {
      const spot = area.plan?.locate(p.x, p.z)
      if (spot?.inside) {
        const v = spot.venue
        if (spot.counter || spot.board) {
          current = v
          hint = spot.board
            ? '<kbd>E</kbd> Try a wrap · ' + spot.board.label
            : v.architecture === 'guest-room'
              ? '<kbd>W</kbd> Walk outside　 <kbd>E</kbd> Rest　 <kbd>0</kbd> Roadbook'
              : '<kbd>E</kbd> Talk to ' + v.staff
        } else
          hint =
            (trip.destination?.finish || trip.destination?.onward) &&
            v.uid === itinerary.origin
              ? '<kbd>W</kbd> Walk outside　 <kbd>0</kbd> Roadbook'
              : v.architecture === 'guest-room'
                ? 'Walk to the bed to rest'
                : v.name + ' · Walk up to the counter'
      } else if (pedestrian) hint = '<kbd>E</kbd> Greet ' + pedestrian.name
      else if (spot) hint = spot.venue.name + ' · Walk through the open door'
      else if (parkedDistance() < 4.5) hint = '<kbd>F</kbd> Get in'
      else if (parkedDistance() > 35)
        hint = Math.round(parkedDistance()) + ' m to car · <kbd>R</kbd> Return'
    } else if (area.id !== 'route') {
      if (nearEntry())
        hint = area.plan.gateway
          ? 'Follow the road to ' + area.plan.gateway.route
          : area.plan.junction
            ? 'Turn onto ' + area.plan.junction.route
            : '<kbd>E</kbd> Join coastal route'
      else if (!inCity(area.data, p, 115))
        hint = 'District edge · <kbd>T</kbd> Travel'
    }
    if (
      !parked &&
      area.id === 'route' &&
      Math.abs(p.s - trailhead) < 4 &&
      Math.abs(p.speed) < 1.4
    )
      hint = '<kbd>F</kbd> Get out · Beach access　<kbd>W</kbd> Drive'
    if (area.id === 'route' && stationDistance(p) < 17) {
      if (parked) {
        const target = store.at(parked, model)
        hint = target?.text || hint
        if (!target?.run && parkedDistance() < 3.35 && canBoard())
          hint = '<kbd>F</kbd> Get in · ' + models[model].name
      } else
        hint =
          Math.abs(p.speed) < 1.4
            ? '<kbd>F</kbd> Get out · ' + brand(p.s)[0] + ' · EV / Gas'
            : 'Slow down for services'
    }
    if (
      parked &&
      pack.job &&
      area.id === pack.job.destination.id &&
      !current &&
      !hint
    ) {
      const d = pack.job.destination
      hint =
        'Delivery → ' +
        d.name +
        ' · ' +
        Math.round(Math.hypot(d.x - p.x, d.z - p.z)) +
        ' m'
    }
    if (current && pack.job?.to === current.uid)
      hint = '<kbd>E</kbd> Deliver · +' + money(pack.job.pay)
    if (parked && pedestrian?.talk)
      hint = '<kbd>E</kbd> Talk to ' + pedestrian.name
    if (regular()) hint = '<kbd>E</kbd> Talk to Rae'
    if (parked && area.id === 'route' && byCafe(p))
      hint = '<kbd>E</kbd> Order at Daybreak'
    if (parked && area.id === 'route' && byStand(p))
      hint = '<kbd>E</kbd> ' + region.outfitter.name
    const visit = area.id === 'route' ? around(p, along) : null
    if (visit && parked && visit.here) {
      remember(pack, visit.spot.id, 'seen', trip)
      hint = visit.guide
        ? '<kbd>E</kbd> Talk to ' + visit.spot.guide
        : '<kbd>0</kbd> Roadbook · <kbd>6</kbd> Camera · <kbd>7</kbd> Photo'
      if (visit.spot.bluff && !visit.guide && visit.x > -21)
        hint += visit.spot.wetland
          ? ' · Follow the lagoon walk'
          : ' · Follow the boardwalk to the bluff'
      if (parkedDistance() < 3.4) hint += ' · <kbd>F</kbd> Board'
    } else if (visit && !parked)
      hint =
        visit.spot.name +
        (Math.abs(p.speed) < 1.4
          ? ' · <kbd>F</kbd> Get out'
          : ' · <kbd>0</kbd> Field notes')
    const nearbySeat = chair()
    if (nearbySeat)
      hint = nearbySeat.patio
        ? '<kbd>E</kbd> Sit outside'
        : nearbySeat.picnic
          ? '<kbd>E</kbd> Sit at the picnic table'
          : nearbySeat.sunset
            ? '<kbd>E</kbd> Watch the Pacific'
            : nearbySeat.beach
              ? '<kbd>E</kbd> Sit facing the ocean'
              : nearbySeat.lounge
                ? '<kbd>E</kbd> Sit in the lounge'
                : nearbySeat.pier
                  ? '<kbd>E</kbd> Sit on the pier'
                  : '<kbd>E</kbd> Sit by the window'
    const coffee = parked && area.id === 'route' && coffeeAt(p.x, p.z, 3.4)
    if (coffee && Math.abs(coffee.u) < 4 && coffee.v < 3.4 && coffee.v >= -7) {
      const v = coffee.shop
      hint =
        v.name +
        ' · ' +
        (counterHere()
          ? '<kbd>E</kbd> Order to go'
          : nearbySeat
            ? '<kbd>E</kbd> Sit for table service'
            : neighborHere(v)
              ? '<kbd>E</kbd> Greet ' + v.regular.name
              : openNow(v, trip.hour)
                ? 'Take a seat or order at the counter'
                : hoursLabel(v))
    }
    if (seat) {
      const actions = [
        seat.vista
          ? '<kbd>0</kbd> Field notes'
          : seat.table
            ? '<kbd>Q</kbd> Order here'
            : '',
      ]
      for (const [k, key, label] of [
        ['water', 2, 'Water'],
        ['meal', 3, 'Eat'],
        ['coffee', 4, 'Sip'],
        ['food', 1, 'Chips'],
      ]) {
        if (pack[k])
          actions.push(
            '<kbd>' +
              key +
              '</kbd> ' +
              (pack.servings?.[k]?.[0]?.name || label),
          )
      }
      actions.push(
        seat.table
          ? '<kbd>C</kbd> ' + (tableView ? 'Wide view' : 'Table view')
          : '',
        '<kbd>E</kbd> Stand',
        seat.pier ? '<kbd>6</kbd> Camera' : '<kbd>B</kbd> Bag',
      )
      hint = store.action?.delivery
        ? 'Your order is on its way'
        : actions.filter(Boolean).join('　')
    }
    const urgent = [
      ['fuel', trip.tanks[model]],
      ['water', trip.water],
      ['food', trip.food],
      ['restroom', trip.comfort],
      ['rest', trip.energy],
    ].sort((a, b) => a[1] - b[1])[0]
    if (urgent[1] < 20 && !hint)
      hint =
        '<kbd>B</kbd> ' +
        (urgent[0] === 'fuel' && urgent[1] === 0
          ? 'Call for fuel'
          : 'Time for a ' + urgent[0] + ' stop')
    if (trip.breakTime > 0) hint = 'Turning around'
    if (model === 3)
      hint = hint
        .replace('Fuel', 'Charge')
        .replace('for fuel', 'for a charge')
        .replace('a fuel', 'a charging')
    if (trip.charging && !parked)
      hint =
        'Charging · ' +
        Math.floor(trip.tanks[3]) +
        '% · ' +
        Math.ceil(trip.charging.left) +
        's left · B to unplug'
    if(area.plan?.court){
      const b=courtBay()
      if(b) hint=trip.charging ? 'Bay '+b.id+' · '+Math.ceil(trip.charging.left)+'s · <kbd>E</kbd> Unplug' : trip.tanks[model]>=99.99 ? 'Fully charged · <kbd>F</kbd> Get in' : 'Bay '+b.id+' · <kbd>E</kbd> Plug in'
      else if(!parked && !trip.charging && area.plan.court.near(p))
        hint='<kbd>F</kbd> Step out　<kbd>G</kbd> Transfer to '+area.plan.excursion.to
    }
    if (spring.air) hint = ''
    if (recovery)
      hint =
        recovery.fade != null
          ? 'Roadside recovery'
          : recovery.gap
            ? 'Waiting for a gap · <kbd>G</kbd> Cancel'
            : recovery.waiting
              ? 'Waiting for green · <kbd>G</kbd> Cancel'
              : p.speed < -0.02
                ? 'Reversing · Checking clearance'
                : 'Rejoining traffic · <kbd>G</kbd> Cancel'
    if (town)
      hint = town.rescue
        ? 'Finding a clear lane'
        : town.status === 'signal'
          ? town.stop
            ? (p.speed < 0.24 ? 'Waiting at ' : 'Slowing for ') +
              town.stop.street
            : 'Waiting at crossing'
          : ''
    if (town?.slot)
      hint = town.reverse
        ? (town.parallel ? 'Pulling out · G to take over' : 'Backing out · G to take over')
        : 'Parking · G to take over'
    else if (parkingOffer()) hint = '<kbd>E</kbd> Park in the guest space'
    if (
      parked &&
      !seat &&
      !footPilot &&
      !transfer &&
      trip.destination?.onward
    ) {
      const spot = area.plan?.locate(p.x, p.z)
      if (spot?.inside && spot.venue.uid === itinerary.origin)
        hint =
          '<kbd>G</kbd> Autopilot to ' +
          trip.destination.name +
          '　 <kbd>W</kbd> Walk out　 <kbd>8</kbd> Your look'
      else if (parkedDistance() < 4.5 && canBoard())
        hint = '<kbd>F</kbd> Get in　 <kbd>G</kbd> Autopilot'
      else if (!hint && parkedDistance() < 28)
        hint =
          '<kbd>WASD</kbd> Walk to your car · ' +
          Math.ceil(parkedDistance()) +
          ' m　 <kbd>G</kbd> Autopilot'
    }
    if (
      !parked &&
      !trip.auto &&
      !hint &&
      trip.destination?.onward &&
      Math.abs(p.speed) < 0.35
    )
      hint =
        '<kbd>W</kbd> Drive　 <kbd>G</kbd> Autopilot to ' +
        trip.destination.name
    if (
      seat?.table?.uid === itinerary.firstStop.venue &&
      !store.action &&
      !footPilot &&
      pack.cafes?.[seat.table.uid]?.orders &&
      trip.destination?.finish
    ) {
      hint = [
        pack.meal && '<kbd>3</kbd> Eat',
        pack.coffee && '<kbd>4</kbd> Sip',
        '<kbd>E</kbd> Stand',
        '<kbd>C</kbd> ' + (tableView ? 'Wide view' : 'Table view'),
        '<kbd>G</kbd> Continue north',
      ]
        .filter(Boolean)
        .join('　')
    }
    if (parked && !seat && !store.action && !transfer && !trip.footAssist) {
      const hike = hiking()
      if (hike && !visit?.guide && !visit?.bench) {
        hint =
          (hike.end
            ? (hike.stop.trail === 'inn'
                ? '<kbd>E</kbd> Stay 8 h · Breakfast included'
                : '<kbd>E</kbd> Field notes · <kbd>7</kbd> Photo') + '　'
            : '') +
          '<kbd>G</kbd> ' +
          (hike.back
            ? 'Return to the car'
            : hike.stop.name + ' · ' + hike.r.length + ' m') +
          '　<kbd>T</kbd> Travel'
        if (parkedDistance() < 5) hint += '　<kbd>F</kbd> Board'
      } else if (offerWalk())
        hint =
          '<kbd>G</kbd> Walk to ' + region.terrace.name + '　<kbd>F</kbd> Car'
      else if (outing.cast)
        hint =
          lure(time, outing.cast) === 'bite'
            ? '<kbd>J</kbd> Bite! Reel now'
            : 'Waiting for a bite · Move to cancel'
      else if (outing.ride)
        hint =
          outing.ride === 'bike'
            ? '<kbd>K</kbd> Dismount'
            : '<kbd>J</kbd> Return board　' +
              Math.round(pack.boardMeters || 0) +
              ' m ridden'
      else if (area.id === 'route' && castAngle() !== null && !nearbySeat)
        hint = '<kbd>J</kbd> Cast a line'
      else if (shoreFoot?.offset >= -1)
        hint = '<kbd>J</kbd> Surf　 <kbd>Shift</kbd> Swim faster'
    }
    if (
      parked &&
      !seat &&
      !store.action &&
      !transfer &&
      !trip.footAssist &&
      !outing.cast &&
      !outing.ride
    ) {
      const promenade = promenadeHere()
      if (promenade) {
        const kiosk = counterHere()
        if (kiosk)
          hint =
            kiosk.name +
            ' · <kbd>E</kbd> ' +
            (openNow(kiosk, trip.hour) ? 'Order to go' : hoursLabel(kiosk))
        else if (nearbySeat) hint = '<kbd>E</kbd> Sit down'
        else if (pedestrian?.talk)
          hint = '<kbd>E</kbd> Talk to ' + pedestrian.name
        else if (castAngle() === null)
          hint =
            '<kbd>G</kbd> ' +
            (promenade.back
              ? 'Walk back to the car'
              : 'Walk to the end of the pier') +
            '　<kbd>7</kbd> Photo'
      }
    }
    if (spring.perch)
      hint = '<kbd>WASD</kbd> Step down　 <kbd>Space</kbd> Jump off'
    if (
      area.id === 'route' &&
      !footPilot &&
      !transfer &&
      Math.abs(nearestLodge(p.s).s - p.s) < 19
    ) {
      if (parked) hint = visitsOnRoad.prompt() || hint
      else if (Math.abs(p.speed) < 1.4)
        hint = '<kbd>F</kbd> Get out · ' + nearestLodge(p.s).name
    }
    if (trip.energy < 10 && !store.action && !footPilot && !parked)
      hint =
        'Exhausted · <kbd>B</kbd> Find a motel' +
        (pack.coffee ? ' · <kbd>4</kbd> Coffee' : '')
    if (
      parked &&
      !transfer &&
      !store.action &&
      !footPilot &&
      area.id === 'route'
    ) {
      const site = promenadeHere()?.site
      if (site) {
        const q = atPort(),
          ride = q?.site.park?.rideAt(p)
        if (ride) hint = '<kbd>E</kbd> Board ' + ride.name
        if (shopHere()) hint = '<kbd>E</kbd> Shop at ' + q.shop.name
        if (q?.shop?.bed) hint = visitsOnRoad.prompt() || hint
        if (!seat) hint = (hint ? hint + '　' : '') + '<kbd>L</kbd> Local walks'
      }
    }
    if (
      parked &&
      !seat &&
      !footPilot &&
      nearCityPier() &&
      !area.plan?.locate(p.x, p.z)?.inside &&
      !store.action &&
      !outing.cast &&
      !outing.ride &&
      !transfer
    ) {
      const board = area.boardwalk,
        ride = board.park.rideAt(p),
        shop = counterHere()
      const action = ride
        ? (ride.label ?? 'Board ' + ride.name)
        : shop
          ? openNow(shop, trip.hour)
            ? 'Order at ' + shop.name
            : 'Wait for ' + shop.name
          : board.seatAt(p)
            ? 'Sit down'
            : ''
      hint =
        (action
          ? '<kbd>E</kbd> ' + action + '　'
          : board.castAt(p) !== null
            ? '<kbd>J</kbd> Cast a line　'
            : '') + '<kbd>L</kbd> Local walks　<kbd>G</kbd> Car'
    }
    if (activeRide)
      hint =
        activeRide.name +
        ' · ' +
        Math.ceil(activeRide.duration - activeRide.age) +
        ' s　<kbd>E</kbd> Exit'
    if (dockDrive?.through)
      hint =
        'Turning onto ' + dockDrive.site.streetName + '　<kbd>G</kbd> Take over'
    else if (dockDrive)
      hint =
        'Parking near ' + dockDrive.site.streetName + '　<kbd>G</kbd> Take over'
    if (!hint && area.byway && cliffAt(p.x, p.z)) {
      if (parked) hint = '<kbd>L</kbd> Bluff walks　<kbd>G</kbd> Back to car'
      else if (Math.abs(p.speed) < 1 && !trip.auto)
        hint = '<kbd>F</kbd> Step out　<kbd>G</kbd> Autopilot'
    }
    el('prompt').innerHTML = hint
    trip.nav =
      town && trip.destination
        ? { turn: 0 }
        : directions(area, p, trip.destination, !!parked)
    if (town && trip.nav) {
      const line = [p.x, p.z]
      for (let i = 0; i < town.path.length; i += 3) {
        const q = town.path[i]
        if (q.d > town.d) line.push(q.x, q.z)
      }
      const last = town.path.at(-1)
      line.push(last.x, last.z)
      trip.nav.line = line
      trip.nav.d = last.d - town.d
      trip.nav.instruction = town.rescue
        ? 'Finding a clear lane'
        : trip.destination.id === area.id
          ? 'Approaching ' + trip.destination.name
          : 'Return to ' + (area.plan.junction?.route || 'Highway 1')
    }
    if (
      trip.destination &&
      !trip.auto &&
      !trip.footAssist &&
      !trip.destination.onward &&
      trip.destination.id === area.id &&
      !(
        area.id === 'route' &&
        (blockAt(p.x, p.z, 3.6) || branchAt(p.s, p.x, p.z, 2)?.d > 12)
      ) &&
      trip.nav.d < (area.id === 'route' ? 15 : trip.destination.venue ? 3 : 22)
    ) {
      if (trip.destination.finish) arriveFinish(trip.destination)
      else toast('Arrived · ' + trip.destination.name)
      trip.nav = trip.destination = null
    }
    el('drive').hidden = !!parked || view === 3
    trip.localAssist = !!town
    guideRoute(trip.nav, area, p, trip.destination, parked, town?.rescue)
    if (area.id === 'route') blockCues(trip.nav, p, trip.dir, recovery?.path)
    if (detour) trip.nav = bywayNav(detour, p)
    else if (!parked && trip.destination?.byway && onByway(p) && !dockDrive)
      trip.nav = bywayNav(launchByway(p), p)
    const walking = footLine(footPilot, p)
    if (walking) trip.nav = walking
    media.update(model, p, ride, parked, time, driver, traffic)
    tripHUD(trip, model, !!parked, p.s)
    el('hints').style.opacity = Math.abs(p.speed) > 4 ? 0.78 : 1
    instruments(
      area,
      p,
      models[model],
      parked,
      trip.nav,
      trip.driveGear,
      trip.dir,
      recovery?.path,
    )
  }

  function setCamera(dt) {
    if (tableView && (seat !== tableView.seat || seat?.rising)) {
      if (seat === tableView.seat) {
        p.angle = tableView.yaw
        pitch = tableView.pitch
      }
      tableView = null
    }
    const tasting =
      !parked &&
      ['coffee', 'meal', 'water', 'food'].includes(store.action?.kind)
    if (tasting && lastView === null) {
      lastView = { view, orbit, pitchView, lean: trip.lean, roof: trip.roof }
      view = 3
      orbit = pitchView = 0
      trip.lean = trip.roof = false
    } else if (!tasting && lastView !== null) {
      if (!parked && view === 3) {
        ;({ view, orbit, pitchView } = lastView)
        trip.lean = lastView.lean
        trip.roof = lastView.roof
      }
      lastView = null
    }
    const a = parked || p
    ride.root.position.set(a.x, model === 0 || model === 3 ? 0.004 : 0.026, a.z)
    const slope = area.id === 'route' ? ridge.grade(a.s) : 0
    const gradeHeading = slope ? along(a.s).angle : 0
    ride.root.rotation.set(
      Math.atan(slope * Math.cos(a.angle - gradeHeading)),
      a.angle,
      0,
      'YXZ',
    )
    if (parked && area.id === 'route')
      ride.root.position.y += ridge.height(a.s) - ridge.height(p.s)
    const cross =
      area.id === 'route' && beachReach(a.s) ? project(a.x, a.z, a.s) : null
    const contactMix =
      area.plan?.grade ||
      (area.id === 'route' && (cliffAt(a.x, a.z) || blockAt(a.x, a.z, 4)))
        ? 1
        : cross?.side < 0
          ? T.MathUtils.smoothstep(cross.d, 6.38, 8.6)
          : 0
    const support = springs[model](a, area.height, contactMix, dt)
    const roadLift = (support?.y ?? 0) + air.lift
    if (air.lift) {
      ride.root.position.y += air.lift
      ride.root.rotation.x = air.pitch
    }
    ride.groundShadow?.(air.lift,ride.root.rotation.x-Math.atan(slope*Math.cos(a.angle-gradeHeading)))
    if (support) {
      ride.root.position.y += support.y
      ride.root.rotation.x = support.pitch
      ride.root.rotation.z = support.bank
    }
    trip.aperture = damp(trip.aperture || 0, trip.windowOpen ? 1 : 0, 4, dt)
    trip.hatch = damp(trip.hatch || 0, trip.roof ? 1 : 0, 5, dt)
    if (ride.hatch) ride.hatch.position.z = 0.23 + 0.88 * trip.hatch
    trip.high = highBeams(a, traffic, trip, parked)
    const seatView = !parked && view === 3
    const v = Math.abs(p.speed)
    const longitudinal = clamp(
      (p.speed - lastSpeed) / Math.max(0.001, dt),
      -12,
      12,
    )
    const lateral = clamp(
      (Math.sin(p.angle - prevAngle) * p.speed) / Math.max(0.001, dt),
      -10,
      10,
    )
    impacts.length = 0
    reflectors[model](
      a,
      !parked && !air.airborne && area.id === 'route' ? along(a.s) : null,
      (side, end, weight) => {
        pitchVelocity -= end * 0.051 * weight
        rollVelocity += side * 0.073 * weight
        impacts.push({ side, end, weight })
      },
    )
    prevAngle = p.angle
    lastSpeed = p.speed
    bump = damp(bump, 0, 6, dt)
    const gravel =
      area.id === 'route' &&
      project(a.x, a.z, a.s).d > 6.3 &&
      !blockAt(a.x, a.z, 2) &&
      !branchAt(a.s, a.x, a.z)
    trip.gravel = gravel
    const surface = tires[model](a, gravel, dt, parked || air.airborne ? 0 : v)
    const motion = chassis.solve(
      model, dt, parked ? 0 : longitudinal, parked ? 0 : lateral,
      surface, impacts, trip.graphics === 2,
    )
    if (motion) {
      pitchLoad = motion.pitch
      rollLoad = motion.bank
      pitchVelocity = rollVelocity = 0
    } else {
      // Keep a lightweight response available while the WASM module initializes.
      const steps = Math.ceil(dt * 90)
      for (let i = 0; i < steps; i++) {
        const h = dt / steps
        pitchVelocity +=
          h * (118 * (longitudinal * 0.0027 - pitchLoad) - 14.6 * pitchVelocity)
        rollVelocity +=
          h *
          (93 * (-lateral * models[model].chassis.lever * 0.009 - rollLoad) -
            12.8 * rollVelocity)
        pitchLoad += pitchVelocity * h
        rollLoad += rollVelocity * h
      }
    }
    const bounce =
      air.compression + (motion?.height ?? surface.height) + bump * (Math.sin(time * 32) + 0.3 * Math.sin(time * 58))
    ride.body.rotation.x = pitchLoad + (motion ? 0 : surface.pitch) + bounce * 0.15
    ride.body.rotation.z = rollLoad + (motion ? 0 : surface.bank)
    ride.body.position.y = (model === 1 ? 0.09 : 0) + bounce
    if (model === 3) {
      const braking =
        !parked &&
        ((p.speed > 0 ? longitudinal : -longitudinal) < -1.28 ||
          (trip.auto && driver.junction?.hold && Math.abs(p.speed) < 0.2) ||
          key('Space') ||
          (key('KeyS') && p.speed >= 0))
      ride.root.userData.braking = braking
      ride.brake.color
        .set(braking ? 0xff181c : 0xb50411)
        .multiplyScalar(braking ? 3.6 : 1)
    }
    assistBlend = damp(assistBlend, trip.auto ? 1 : 0, 3.8, dt)
    const roadAngle = trip.auto
      ? steer * 0.415
      : steer * wheelLimit(models[model], p.speed, trip.handling)
    const wheelTurn = 1.28 * Math.tanh(roadAngle * 10)
    // The pelvis moves with the seat. Neck and shoulder loads follow
    // sustained acceleration with a small lag, independently of the wheel.
    trip.wheelAngle = roadAngle
    const settleBody = (prev, target, rate) =>
      parked ? 0 : damp(prev || 0, target, rate, dt)
    trip.sway = settleBody(
      trip.sway,
      clamp(lateral * 0.0048, -0.036, 0.036),
      6.7,
    )
    trip.surge = settleBody(
      trip.surge,
      clamp(longitudinal * 0.0049, -0.048, 0.026),
      7.6,
    )
    trip.bodyLift = settleBody(trip.bodyLift, bounce * 0.71, 17)
    trip.pedal = settleBody(
      trip.pedal,
      clamp((longitudinal * (p.speed < 0 ? -1 : 1)) / 5, -1, 1),
      9,
    )
    trip.shoulderCheck = settleBody(
      trip.shoulderCheck,
      p.speed < -0.15
        ? -0.71
        : Math.abs(trip.signal) === 1
          ? -trip.signal * 0.36 * (0.5 + 0.5 * Math.cos(time * 3.65))
          : 0,
      6,
    )
    trip.rejoining = !!recovery
    trip.driveGear = directionGear(
      trip.driveGear,
      p.speed,
      key('KeyW') - key('KeyS'),
      parked || trip.charging || transfer,
      trip.auto,
      town?.reverse || recovery?.plan?.[0]?.gear < 0,
    )
    const glass = scene.userData.windshield
    glass.open = trip.aperture
    trip.bladeAngle = advanceBlades(
      glass,
      dt,
      parked ? 1 : trip.wipers,
      trip.rain,
      p.speed,
    )
    ride.update?.(false, p.speed, model === 3 ? wheelTurn : steer, trip, dt)
    trip.ml = pack.ml || 0
    trip.coffeeLeft = pack.sips || 0
    trip.hasCup = pack.sips > 0
    inside.update(
      p,
      trip,
      !parked,
      seatView || view === 4,
      model,
      time,
      wheelTurn,
      dt,
      traffic,
      orbit,
      store.action,
      !parked && model === 3 && (view === 0 || view === 1 || view === 6)
        ? ride.body
        : null,
      view === 6 ||
        Math.cos(orbit + intro) < 0.78 ||
        trip.arm ||
        trip.smoking ||
        !!store.action,
    )
    if (!parked && (seatView || view === 4 || view === 5)) {
      // The cabin follows the same suspension as the exterior. The eye
      // moves with its seat, with separate neck damping for the horizon.
      inside.root.position.set(0, bounce, 0).applyQuaternion(ride.root.quaternion).add(ride.root.position)
      inside.root.quaternion.copy(ride.root.quaternion).multiply(ride.body.quaternion)
    }
    if (inside.root.visible) inside.illuminate(trip)
    scene.userData.cockpit = seatView
    scene.userData.rain = trip.rain || 0
    scene.userData.time = time
    scene.userData.speed = v
    scene.userData.shutterCar = parked ? null : ride.root
    scene.userData.mirror =
      !parked && (view === 3 || view === 4) ? inside.refresh : null
    document.body.classList.toggle('inSeat', seatView)
    document.body.classList.toggle('onFoot', !!parked)
    document.body.classList.toggle('inMenu', !!modal)
    cabin.update(
      model,
      view,
      parked,
      !!modal || (!el('deck').hidden && el('deck').classList.contains('big')),
    )
    if (!seatView || modal) clearPart()

    dust.update(time)
    shoreFoot = beachState()
    tracks.update(
      time,
      spring.air ? null : shoreFoot,
      p,
      facing,
      phase,
      trip.rain || 0,
      running,
      stride,
      touchdown,
    )
    touchdown = false
    const { wader, hulls } = scene.userData.water.uniforms
    wader.value.set(p.x, p.z, shoreFoot && !spring.air ? 1 : 0, phase)
    for (let i = 0; i < 2; i++) {
      const boat = area.coastalBoats?.[i] ?? area.hulls?.[i]
      if (boat)
        hulls.value[i].set(
          boat.position.x,
          boat.position.z,
          boat.scale.x,
          boat.rotation.y,
        )
      else hulls.value[i].z = 0
    }
    deliveryBag.visible = !!pack.job && !seat && !transfer && !!parked
    avatar.root.visible = !!parked
    camera.rotation.order = 'YXZ'
    if (parked) {
      let { floor, gradeHeight, contact } = walkingSurface(shoreFoot)
      if (shoreFoot && (shoreFoot.swim || outing.ride === 'board')) {
        const surfacing =
          outing.ride === 'board'
            ? 1
            : T.MathUtils.smoothstep(shoreFoot.offset, 3.3, 6.3)
        floor = gradeHeight = T.MathUtils.lerp(
          floor,
          shoreFoot.surface + (outing.ride === 'board' ? 0.07 : -1.19),
          surfacing,
        )
        contact = false
      }
      const cameraLift = spring.lift * 0.82 - spring.load * 0.057
      if (seat) {
        seated = clamp(
          seated + ((seat.rising ? -1 : 1) * dt) / (seat.rising ? 1.73 : 1.86),
          0,
          1,
        )
        if (!seated && seat.rising) {
          facing = seat.from
          seat = null
        }
      }
      // Approach facing away from the cushion. Leave the toes at the
      // spot reached by the approach as the pelvis travels backwards.
      const seatApproach = T.MathUtils.smoothstep(seated, 0, 0.25)
      const motion = seat && weightShift((seated - 0.25) / 0.75, seat.rising)
      const sit = motion?.height || 0
      const offset = 0.392 * (1 - sit)
      const ax = seat
        ? T.MathUtils.lerp(
            p.x,
            seat.x - Math.sin(facing) * offset,
            seatApproach,
          )
        : p.x
      const az = seat
        ? T.MathUtils.lerp(
            p.z,
            seat.z - Math.cos(facing) * offset,
            seatApproach,
          )
        : p.z
      avatar.root.position.set(ax, floor + spring.lift, az)
      const turn = seat
        ? Math.atan2(Math.sin(seat.from - facing), Math.cos(seat.from - facing))
        : 0
      avatar.root.rotation.set(
        0,
        facing + Math.PI + turn * (1 - seatApproach),
        0,
      )
      const right = Math.cos(facing),
        forward = Math.sin(facing)
      const terrain = contact
        ? (x, z) => {
            const u = p.x - x * right - z * forward, v = p.z + x * forward - z * right
            const g = area.height(u,v)
            return clamp(area.plan?.grade?.grid ? districtSole(u,v,g)-floor : g-gradeHeight,-0.34,0.34)
          }
        : null
      // Getting in or out poses the character itself, in animateDoor.
      if (!transfer) avatar.pose(
        time,
        seat ? 1.55 + seatApproach * Math.PI : phase,
        seat ? 0.45 * Math.sin(seatApproach * Math.PI) : stride,
        seat ? 0 : running,
        store.action?.delivery ? null : store.action,
        seat ? null : store.carrying,
        trip.cig,
        Math.max(0, (lookBack - time) / 0.65),
        sit,
        (shoreFoot?.depth || 0) - spring.lift,
        dt,
        spring.air || spring.perch ? null : terrain,
        turnLean,
        0,
        null,
        effort,
        pack,
        null,
        seat?.patio
          ? 0.468
          : seat?.pier || seat?.beach
            ? 0.43
            : area.id === 'route'
              ? 0.5
              : 0.58,
        spring,
        motion,
      )
      const waterY = outing.cast
        ? area.group.position.y - (area.boardwalk ? 0.025 : 0.32)
        : undefined
      gear(outing, time, lastPace, dt, shoreFoot, waterY)
      const look = clamp(pitch, -1.51, 1.56),
        sin = Math.sin(p.angle),
        cos = Math.cos(p.angle)
      const bias = seat?.sunset
        ? 0.59
        : seat
          ? 0.18
          : store.action || trip.smoking
            ? 0.66
            : 0.47
      const near = 1 - clamp((parkedDistance() - 2) / 3, 0, 1)
      const across = Math.abs(Math.sin(p.angle - parked.angle))
      const overCar =
        T.MathUtils.smoothstep(near * across, 0.24, 0.72) *
        (1 - T.MathUtils.smoothstep(look, 0, 0.22))
      let distance = seat?.sunset
        ? 2.36
        : seat
          ? 1.99
          : store.action || trip.smoking
            ? 2.13
            : 3.28
      for (let k = 0.42; k < distance; k += 0.18) {
        const x = ax + sin * k + cos * bias,
          z = az + cos * k - sin * bias
        if (
          (!seat || k > 1.08) &&
          (!valid(x, z, 0.12, spring.lift > 0.52 ? supportAt(x, z) : null) ||
            (spring.lift <= 0.52 &&
              ((overCar < 0.28 && bodyAt(x, z, ride.root, 0.12)) ||
                occupied(x, z, traffic, 0.12))))
        ) {
          distance = Math.max(0.48, k - 0.22)
          break
        }
      }

      const rise =
        near * (0.12 + across * (0.43 + 0.49 * overCar)) +
        (1 - T.MathUtils.smoothstep(distance, 0.55, 2)) * 0.32
      camera.position.set(
        ax + sin * distance * Math.cos(look) + cos * bias,
        Math.max(
          floor + 0.22,
          1.32 +
            gradeHeight +
            (seat?.sunset ? 0.43 * sit : 0) +
            cameraLift -
            0.304 * sit +
            rise -
            Math.sin(look) * distance +
            0.018 * Math.sin(phase * 2) * stride,
        ),
        az + cos * distance * Math.cos(look) - sin * bias,
      )
      // Keep the boom and near plane above the visible sand, including
      // when looking up while backing down a slope toward the water.
      if (area.id === 'route') {
        const eye = gradeHeight + cameraLift + 1.28
        const end = camera.position
        let safe = end.y
        for (let j = 1; j <= 14; j++) {
          const t = j / 14
          const ground = area.height(
            ax + (end.x - ax) * t,
            az + (end.z - az) * t,
          )
          safe = Math.max(safe, eye + (ground + 0.23 - eye) / t)
        }
        const beach = strandAt(p)
        end.y = Math.max(safe, shoreFoot ? shoreFoot.surface + 0.45 : -Infinity)
        if (beach?.under)
          end.y = Math.min(
            end.y,
            area.group.position.y + beach.site.level - 1.7,
          )
      }
      camera.rotation.set(
        clamp(
          pitch -
            0.054 -
            (seat?.sunset ? 0.096 * sit : 0) -
            Math.atan2(rise, distance) * Math.cos(look),
          -1.56,
          1.56,
        ),
        p.angle + (store.action || trip.smoking ? 0.112 : 0),
        0,
      )
      const shop = atPort()?.shop
      if (shop) {
        const c = camera.position,
          dx = c.x - ax,
          dz = c.z - az
        for (let j = 1; j <= 28; j++) {
          const u = j / 28
          const pt = { x: ax + dx * u, z: az + dz * u }
          if (!shop.contains(pt, -0.17)) {
            c.x = ax + (dx * (j - 1)) / 28
            c.z = az + (dz * (j - 1)) / 28
            break
          }
        }
        c.y = Math.min(c.y, gradeHeight + shop.room.height - 0.27)
      }
      const roomPos = coffeeAt(ax, az)
      if (roomPos)
        camera.position.y = Math.min(
          camera.position.y,
          gradeHeight + roomPos.shop.room.height - 0.27,
        )
      if (tableView && !lens) {
        const hand = Math.sin(seat.angle),
          front = Math.cos(seat.angle)
        camera.position.set(
          ax - 0.204 * hand,
          seat.table.y + 0.419 + serviceRoot.position.y,
          az - 0.204 * front,
        )
        camera.rotation.set(pitch, p.angle, 0)
      }
      if (lens) {
        avatar.root.visible = false
        camera.position.set(
          ax,
          floor + 1.59 + spring.lift - 0.44 * sit - 0.1 * spring.load,
          az,
        )
        camera.rotation.set(pitch, p.angle, 0)
      }
    } else if (view === 6) {
      ride.root.visible = true
      rig.place(
        camera,
        p,
        dt,
        area.id === 'route' ? null : area.blocked,
        trip.dir,
        area.height,
        roadLift,
      )
      if (rig.cinema && area.id === 'route') spanView(camera, p, along)
    } else if (view >= 3) {
      ride.root.visible = view === 5
      const head = view === 4,
        roof = view === 5
      const seat = head
        ? new T.Vector3(-1.145, 1.425, 0.132)
        : roof
          ? new T.Vector3(-0.1, 2.126 + 0.258 * trip.hatch, 0.236)
          : new T.Vector3(...driverSeat.eye)
      if (head) {
        // Turning back through the window brings the eye past the near shoulder.
        const inward = T.MathUtils.smoothstep(-Math.sin(orbit + 0.58), 0, 1)
        seat.z -= 0.162 * inward
        seat.x += 0.039 * inward
        seat.y += 0.043 * inward
      }
      if (view === 3) {
        seat.y +=
          trip.eyeHeight + 0.0022 * Math.sin(time * 1.73) + trip.bodyLift - bounce * 0.71
        seat.x += trip.sway
        seat.z += trip.surge
        driverSeat.lookBack(seat, orbit)
      }
      seat.applyQuaternion(ride.body.quaternion)
      seat.y += bounce
      seat.applyEuler(ride.root.rotation)
      camera.position.copy(ride.root.position).add(seat)
      camera.rotation.set(
        clamp(
          (roof ? -0.266 : head ? -0.145 : -0.168) +
            pitchView +
            pitchLoad * 0.5,
          -1.562,
          1.562,
        ),
        p.angle + (head ? 0.58 : 0) + orbit,
        ride.body.rotation.z * 0.41 + bounce * 0.14,
      )
    } else {
      if (Math.abs(p.speed) > 0.1 || drag || view) intro = damp(intro, 0, 3, dt)

      yaw = damp(yaw, p.angle, 6, dt)
      const drift = view === 1 ? assistBlend * 0.34 * Math.sin(time * 0.093) : 0
      if (panorama) {
        if (
          drag ||
          view !== 0 ||
          !area.plan?.suspension ||
          Math.abs(orbit - panStart) > 0.01 ||
          Math.abs(pitchView - panTilt) > 0.01
        )
          panorama = 0
        else if (Math.abs(p.speed) > 0.5 || panorama < 0) {
          panorama = -1
          panStart = orbit = damp(orbit, 0, 3, dt)
          panTilt = pitchView = damp(pitchView, 0, 3, dt)
          if (Math.abs(orbit) + Math.abs(pitchView) < 0.005) panorama = 0
        } else {
          const [x, z] = area.plan.suspension.view
          const theta = Math.atan2(p.x - x, p.z - z) - yaw
          panorama = Math.min(panorama + dt, 4)
          const t = T.MathUtils.smoothstep(panorama, 1, 3.8)
          panStart = orbit = t * Math.atan2(Math.sin(theta), Math.cos(theta))
          panTilt = pitchView = t * 0.162
        }
      }
      const angle = (view === 2 ? p.angle : yaw) + intro + orbit + drift
      let dist =
        [7.6, 10, -0.56][view] + (view === 0 ? Math.min(0.78, v * 0.019) : 0)
      if (area.id !== 'route')
        for (let i = 1; i < dist; i += 0.5) {
          const x = p.x + Math.sin(angle) * i,
            z = p.z + Math.cos(angle) * i
          if (area.blocked(x, z, 0.14) && inCity(area.data, { x, z })) {
            dist = i - 0.3
            break
          }
        }
      ride.root.visible = dist > 2.3 || (view === 2 && Math.cos(orbit) > 0.825)
      const lift = view === 2 ? 0 : clamp(pitchView, -1.39, 0.36)
      const radius = dist * Math.cos(lift)
      camera.position.set(
        p.x + Math.sin(angle) * radius,
        [
          model === 3 ? 2.91 : 2.67,
          4.6,
          model === 1 || model === 3 ? 1.76 : 1.37,
        ][view],
        p.z + Math.cos(angle) * radius,
      )
      camera.position.y = Math.max(
        roadLift + 0.26,
        camera.position.y -
          radius * slope * Math.cos(angle - gradeHeading) +
          roadLift +
          bounce * 0.7 -
          dist * Math.sin(lift),
      )
      camera.rotation.set(
        clamp(
          [-0.127, -0.245, -0.117][view] +
            (area.plan?.grade || support
              ? Math.atan(
                  (area.height(
                    p.x - 3 * Math.sin(angle),
                    p.z - 3 * Math.cos(angle),
                  ) -
                    area.height(p.x, p.z)) /
                    3,
                )
              : Math.atan(slope * Math.cos(angle - gradeHeading))) +
            pitchLoad * 0.25 +
            pitchView,
          -1.56,
          1.56,
        ),
        angle,
        rollLoad * 0.16,
      )
    }
    if (!parked && view >= 3 && view <= 5 && (support || slope || air.lift)) {
      const gaze = new T.Quaternion().setFromAxisAngle(
        new T.Vector3(0, 1, 0),
        -p.angle,
      )
      camera.quaternion.premultiply(gaze).premultiply(ride.root.quaternion)
    }
    if (!parked && area.height && view < 3) {
      const ground = area.height(camera.position.x, camera.position.z)
      camera.position.y = Math.max(camera.position.y, ground + 0.24)
    }
    const section = area.id === 'route' && routeSites.tunnel(p.s, 65)
    if (section) {
      const pos = project(p.x, p.z, p.s)
      // Ease the director behind the car before entering the bore. Let
      // the player orbit on either side without looking through masonry.
      if (!parked && view === 6 && rig.cinema) {
        const blend = T.MathUtils.smoothstep(
          Math.min(pos.s - section.start + 65, section.end - pos.s + 65),
          0,
          46,
        )
        const eye = new T.Vector3(
          p.x + 7.4 * Math.sin(p.angle),
          roadLift + 3.03,
          p.z + 7.4 * Math.cos(p.angle),
        )
        const q = camera.quaternion.clone()
        camera.position.lerp(eye, blend)
        camera.lookAt(
          p.x - 12 * Math.sin(p.angle),
          roadLift + 1.34,
          p.z - 12 * Math.cos(p.angle),
        )
        camera.quaternion.slerp(q, 1 - blend)
      }
      if (parked || [0, 1, 6].includes(view)) {
        const eye = camera.position
        const c = project(eye.x, eye.z, p.s)
        if (routeSites.tunnel(c.s, 1)) {
          const a = along(c.s),
            sign = pos.side || section.side
          const w = clamp(
            c.d * c.side * sign,
            0.6,
            sign === section.side ? section.width - 0.6 : 100,
          )
          eye.x = a.x + Math.cos(a.angle) * sign * w
          eye.z = a.z - Math.sin(a.angle) * sign * w
          if (sign === section.side)
            eye.y = Math.min(eye.y, roadLift + headroom(section, w) - 0.43)
        }
      }
    }
    if (parked || view !== 6)
      camera.fov = parked
        ? lens
          ? lensAngle
          : tableView
            ? 51
            : 69
        : view >= 3
          ? view === 3
            ? trip.seatFov
            : 74
          : (view === 2 ? 67 : 51) + Math.abs(p.speed) * 0.14
    if (transfer) animateDoor(dt, a)
    if (parked && store.action?.room)
      bedCamera(
        store.action,
        store.action.room.pillow ? null : along(store.action.room.s),
        avatar,
        camera,
        time,
        area.group.position.y,
      )
    if (activeRide) {
      const { site, id, age } = activeRide
      const view = site.park.camera(id, age, p.angle, pitch)
      activeRide.speed = view.speed
      avatar.root.visible = deliveryBag.visible = false
      camera.position.fromArray(view.eye)
      camera.position.y += area.group.position.y
      camera.up.fromArray(view.up)
      camera.lookAt(
        view.target[0],
        view.target[1] + area.group.position.y,
        view.target[2],
      )
      camera.up.set(0, 1, 0)
      camera.fov = view.fov ?? 71 + Math.min(11, view.speed * 0.45)
    }
    camera.near = parked || transfer || view >= 3 ? 0.065 : 0.23
    camera.far = area.plan?.suspension?.headlands ? 7900 : area.plan?.suspension ? 4200 : 1100
    camera.updateProjectionMatrix()
  }
  let room = null,
    nextRoomSound = 0
  function shelteredRoom() {
    if (!parked) return null
    if (area.plan) {
      const spot = area.plan.locate(p.x, p.z)
      return spot?.inside ? spot.venue.kind : null
    }
    const shop = atPort()?.shop
    if (shop) return shop.bed ? 'hotel' : shop.menu ? 'coffeehouse' : 'rental'
    if (area.id === 'route' && coffeeAt(p.x, p.z)) return 'coffeehouse'
    if (area.id === 'route' && lodgeInside(p, along)) return 'hotel'
    if (stationDistance(p) > 18) return null
    const { angle, x, z } = along(nearestStop(p.s))
    const u = (p.x - x) * Math.cos(angle) - (p.z - z) * Math.sin(angle),
      v = (p.x - x) * Math.sin(angle) + (p.z - z) * Math.cos(angle)
    if (u < 14.84 || u > 21) return null
    return Math.abs(v) < 6.77
      ? 'bar'
      : Math.abs(v + 10.42) < 3.21
        ? 'rental'
        : null
  }
  let sum = 0,
    count = 0
  function renderView() {
    scanDetail(!(trip.graphics === 2 || (trip.graphics === 0 && economyMode)))
    treeDetail(!(trip.graphics === 2 || (trip.graphics === 0 && economyMode)))
    present(
      scene,
      camera,
      trip.graphics === 0 && economyMode ? 2 : trip.graphics,
      area.preparing,
    )
    return renderer.domElement
  }
  function frame(now, hidden = false) {
    if (creating) {
      previous = now
      return
    }
    if (!hidden && (document.hidden || now < previous)) return
    meter.begin(modal === 'pause')
    const dt = clamp((now - previous) / 1000, 0, 0.1)
    previous = now
    if (modal === 'pause') return
    const pan = key('ArrowLeft') - key('ArrowRight')
    const tilt = key('ArrowUp') - key('ArrowDown')
    if (pan || tilt) aim(pan * dt * 2.12, tilt * dt * 1.38)
    time += dt
    // Cinematic is an explicit choice to prioritize picture quality.
    // Keep its resolution stable even after a slow shader warm-up.
    if (!hidden && trip.graphics === 1) {
      sum = count = 0
      if (quality !== 1) {
        quality = 1
        economyMode = false
        resize()
      }
    } else if (!hidden) sum += dt
    if (!hidden && trip.graphics !== 1 && ++count === 120) {
      const next = clamp(
        quality + (sum > 4.25 ? -0.1 : sum < 2.22 ? 0.05 : 0),
        0.55,
        1,
      )
      if (quality !== next) {
        quality = next
        economyMode = quality < (economyMode ? 0.84 : 0.71)
        resize()
      }
      count = sum = 0
    }
    // Substep relative vehicle motion even during a slow frame. Two cars
    // approaching at 100 m/s must never swap sides between contact tests.
    const steps = Math.max(1, Math.ceil(dt / 0.025))
    for (let sub = 0; sub < steps; sub++) advance(dt / steps)
    function advance(dt) {
      flow(dt)
      if (
        !parked &&
        !trip.energy &&
        !transfer &&
        !store.action &&
        Math.abs(p.speed) > 0.1
      ) {
        // Brake along the current heading before the exhaustion fade.
        trip.signal = 2
        const ds =
          Math.sign(p.speed) * Math.max(0, Math.abs(p.speed) - 5.2 * dt)
        const x = p.x - Math.sin(p.angle) * ds * dt,
          z = p.z - Math.cos(p.angle) * ds * dt
        if (valid(x, z, 1.09)) {
          p.x = x
          p.z = z
          p.speed = ds
          if (area.id === 'route') p.s = project(x, z, p.s).s
        } else p.speed = 0
        moveTraffic(dt)
        return
      }
      if (!parked && store.action?.kind === 'rest') {
        moveTraffic(dt)
        return
      }
      if (transfer) {
        moveTraffic(dt)
        return
      }
      if (walkPortAfterExit && parked) {
        const site = walkPortAfterExit
        walkPortAfterExit = null
        walkPort(site, 'kitchen')
      }
      if (activeRide) {
        activeRide.age += dt
        if (activeRide.age >= activeRide.duration) leaveRide(true)
        moveTraffic(dt)
        return
      }
      const before = parked ? null : { x: p.x, z: p.z, s: p.s, angle: p.angle }
      if (footPilot && parked) {
        guide(dt)
        if (transfer || !parked) return
      }
      if (trip.auto && town) {
        driveTown(dt)
        const delta = p.angle - heading
        steer = damp(
          steer,
          clamp(
            Math.atan(
              (Math.atan2(Math.sin(delta), Math.cos(delta)) * 2.89) /
                Math.max(0.01, p.speed * dt),
            ) / 0.415,
            -1,
            1,
          ),
          7,
          dt,
        )
        heading = p.angle
        for (const [i, w] of ride.wheels.entries()) {
          w.rotation.x -= (p.speed * dt) / (w.userData.radius ?? 0.37)
          if (i % 2 === 0) w.rotation.y = steer * 0.38
        }
      } else if (trip.auto) {
        const returning = !!recovery
        const port = trip.destination?.byway
          ? bywayFor(trip.destination.byway)?.gate
          : trip.destination?.wharf &&
            waterfronts.find((site) => site.id === trip.destination.wharf)
        let event = detour
          ? followByway(detour, p, trip, dt, bodyClear, blockedByCar)
          : returning
            ? returnStep(dt)
            : dockDrive
              ? stepArrival(
                  dockDrive,
                  trip,
                  p,
                  dt,
                  time,
                  bodyClear,
                  blockedByCar,
                )
              : port
                ? arrivalCruise(trip, p, dt, model, driver, port, cruise)
                : cruise(trip, p, dt, model, driver)
        if (event === 'enter') {
          dockDrive = startArrival(
            port,
            p,
            trip.dir,
            bodyClear,
            (x, z) => valid(x, z, 0.28),
            !!trip.destination.byway,
          )
          if (!dockDrive) event = 'blocked'
        }
        if (event === 'arrive' && dockDrive?.through) {
          dockDrive = null
          detour = launchByway(p)
          trip.auto = true
          event = 'moving'
        }
        if (event === 'overlook') {
          const arrived = bywayFor(detour.id).site
          disengage()
          trip.destination = trip.nav = null
          visits[arrived.id + '-parked'] = true
          pendingSave = true
          toast(
            arrived.stops.at(-1).name +
              ' · F to step out · L for the trail · G to return',
            8000,
          )
          return
        }
        if (event === 'rejoin') {
          p.s = bywayFor(detour.id).gate.approach.n.s
          detour = null
          recover('byway rejoin')
          return
        }
        if (event === 'blocked' && detour) {
          disengage()
          toast('Clear the turn · G to retry')
          return
        }
        if (event === 'blocked' && port) {
          p.speed = 0
          disengage()
          toast('Parking lane blocked · G to retry')
          return
        }
        if (event === 'arrive' && dockDrive) {
          const { site, walk } = dockDrive
          trip.destination = trip.nav = null
          p.speed = 0
          heading = p.angle
          exit()
          if (parked) {
            parked.promenade = { id: site.id, walk }
            visits[site.id + '-parked'] = true
            pendingSave = true
            walkPortAfterExit = site
          } else toast('Parked · F to step out')
          return
        }
        if (
          !returning &&
          !detour &&
          !event &&
          !trip.breakTime &&
          Math.abs(p.speed) < 0.22 &&
          // Waiting at a stop line or queued behind traffic is intentional.
          !(driver.junction?.hold && driver.junction.distance < 115) &&
          trip.limit > 0
        ) {
          if (stall.step(driver, dt)) recover('stalled')
        } else stall.reset()
        // Cruise must obey the same barriers as a manually driven car.
        // Stop at the last clear pose if a merge is physically blocked.
        if (
          !event &&
          !valid(p.x, p.z, 1.09) &&
          valid(before.x, before.z, 1.09)
        ) {
          Object.assign(p, before, { speed: 0 })
          trip.thrust = 0
          recover('blocked road edge')
          moveTraffic(dt)
          return
        }
        ride.brake.color.set(trip.thrust < -0.9 ? 0xff824d : 0xff1421)
        const delta = p.angle - heading
        const curve = dockDrive
          ? Math.abs(p.speed) > 0.03
            ? trip.yawRate / p.speed
            : 0
          : Math.atan2(Math.sin(delta), Math.cos(delta)) /
            Math.max(0.1, p.speed * dt)
        if (!returning)
          steer = damp(
            steer,
            clamp(Math.atan(curve * 2.89) / 0.415, -1, 1),
            7,
            dt,
          )
        heading = p.angle
        ride.wheels.forEach((w, i) => {
          w.rotation.order = 'YXZ'
          w.rotation.x -=
            (p.speed * dt) / (w.userData.radius ?? (model === 0 ? 0.4 : 0.35))
          if (i % 2 === 0) w.rotation.y = steer * 0.38
        })
        const link = nearby()
        if (
          link &&
          area.id === 'route' &&
          (trip.destination?.id === link.plan.id ||
            (!trip.destination &&
              link.gateway &&
              trip.dir === -link.gateway.direction)) &&
          !returning &&
          !trip.breakTime &&
          Math.abs(p.s - link.plan.station) < 13
        ) {
          if (rebase(link, true)) {
            trip.destination ??= places.find(
              (v) => v.id === area.id && v.district,
            )
            townPilot(true)
          }
          return
        }
        if (event === 'arrive') {
          steer = clamp((steer * 0.415) / wheelLimit(models[model], p.speed, trip.handling), -1, 1)
          const dest = trip.destination
          if (dest.service && !dest.rental) {
            trip.destination = trip.nav = null
            startVisit(dest.s, true, dest.taste && !!dest.kitchen)
            if (!parked) toast('Arrived · ' + dest.name + ' · F to get out')
            moveTraffic(dt)
            return
          }
          if(dest.excursion) {
            jump(dest.id,dest.s)
            return
          }
          if (dest.id !== 'route') go(dest.id)
          if (dest.id === 'route' || (dest.x === 3 && dest.z === 0)) {
            if (dest.pullout) {
              if (view === 6 && rig.cinema) {
                view = 0
                rig.reset()
              }
              toast(
                dest.name + ' · F to step out · G on foot to walk to Daybreak',
                7200,
              )
            } else if (dest.vista && trailAt(dest.s)) {
              view = 0
              rig.reset()
              toast(
                dest.name + ' · F to step out · G to follow the trail',
                6900,
              )
            } else toast('Arrived · ' + dest.name)
            trip.destination = trip.nav = null
          } else townPilot()
        }
        if (event === 'service') {
          const s = trip.breakAt
          trip.breakAt = null
          startVisit(s)
          if (!parked) pilot()
          moveTraffic(dt)
          return
        }
        if (event === 'resume') toast('Cruising again')
      } else {
        const n = Math.ceil(dt * 75)
        for (let i = 0; i < n; i++) parked ? walk(dt / n) : drive(dt / n)
      }
      if (parked || trip.auto) {
        slidePower = impactYaw = 0
        flight.reset()
      }
      if (resumeOnLanding && !air.airborne) {
        resumeOnLanding = false
        pilot()
      }
      manualJunction()
      moveTraffic(dt, before)
    }
    const credit = Math.floor(trip.mileage / 16093.44)
    // Give a long outing the same clock budget as a roadside break.
    // Long waterfront walks and rides use the highway clock. Keep walking
    // distance, shop service times and the rides themselves in real seconds.
    const onTownDeck = parked && area.boardwalk?.onDeck(p)
    const onWaterfront =
      onTownDeck ||
      (parked &&
        area.id === 'route' &&
        (footPilot?.wharf ||
          activeRide ||
          atPort() ||
          strandAt(p) ||
          cliffAt(p.x, p.z)))
    const timeRate = onWaterfront
      ? 0.2
      : parked &&
          area.id === 'route' &&
          trailAt(parked.s) &&
          parkedDistance() > 13
        ? 0.28
        : 1
    // Scale biological time, never mileage or the battery. A coastal
    // drive at speed now spans roughly one day instead of a working week.
    const rate = !parked && area.id === 'route' ? routeClock(p.speed) : timeRate
    tick(trip, dt, parked ? lastPace : p.speed, model, !!parked, rate)
    const roadPay = 600 * (Math.floor(trip.mileage / 16093.44) - credit)
    if (roadPay > 0) {
      pack.cash += roadPay
      pack.roadPay = (pack.roadPay || 0) + roadPay
    }
    if (
      pack.meter &&
      !timeLeft(pack, trip.hour, pack.meter.id, pack.meter.model, pack.meter)
    ) {
      pack.meter = null
      toast('Parking time has ended')
    }
    store.update(dt, area.id === 'route', !!parked)
    if (advanceMealStop(trip, pack, mealNext(trip.destination, journeyEnd))) {
      refresh = -1
      if (!footPilot?.meal)
        toast(
          'Breakfast paid · G to continue north · Leftovers stay in your bag',
          4800,
        )
    }
    if (
      (trip.auto || trip.footAssist) &&
      !footPilot?.visit &&
      !transfer &&
      !store.action &&
      !trip.breakTime
    ) {
      if (trip.energy < 12 && pack.coffee) store.use('coffee')
      else if (trip.water < 32 && pack.water) store.use('water')
      else if (trip.food < 32 && (pack.meal || pack.food))
        store.use(pack.meal ? 'meal' : 'food')
    }
    if (
      !trip.energy &&
      !transfer &&
      !store.action &&
      spring.state === 'ready' &&
      !footPilot?.visit
    ) {
      if (parked || Math.abs(p.speed) < 0.15) carRest(true)
    }
    if (trip.charging && !parked) p.speed = 0
    if (trip.awaitPower && !trip.charging && !store.action) {
      trip.awaitPower = false
      trip.footAssist = ''
      pilot()
    }
    if (
      trip.tanks[model] === 0 &&
      !trip.charging &&
      !parked &&
      trip.auto &&
      !store.action
    ) {
      disengage()
      p.speed = 0
      pilot()
    }
    if (connected !== !!trip.charging) {
      connected = !!trip.charging
      cue(connected ? 'plug' : trip.tanks[3] === 100 ? 'full' : 'unplug')
      if (!connected && trip.tanks[3] === 100) toast('Charging complete · 100%')
    }
    if (!opening && collectPage(pack, findPage(area.id, p), trip))
      pendingSave = true
    visit(area.id, p, visits)
    if (normalStart && !opening) {
      trackStops()
      if (
        time >= nextSave ||
        (pendingSave &&
          !transfer &&
          !store.action &&
          !spring.air &&
          !recovery &&
          !town?.slot)
      )
        autosave()
    }
    if (hidden && !transfer) return
    area.update(p, trip.graphics === 2 || (trip.graphics === 0 && economyMode))
    overlap()
    pedestrian = area.people?.(
      p,
      time,
      dt,
      !!parked,
      trip.graphics === 2 || (trip.graphics === 0 && economyMode),
      store.action,
      seat,
      served(seat, pack),
      trip.hour,
    )
    area.coffee?.(
      p,
      time,
      dt,
      trip.hour,
      seat,
      trip.graphics === 2 || (trip.graphics === 0 && economyMode),
    )
    if (area.byway)
      area.coastalBoats = area.byway(
        p,
        time,
        trip.graphics === 2 || (trip.graphics === 0 && economyMode),
      )
    area.boardwalk?.animate(
      p,
      time,
      dt,
      trip.hour,
      activeRide,
      trip.graphics === 2 || (trip.graphics === 0 && economyMode),
      cue,
    )
    const guest = area.waterfront?.(
      p,
      time,
      dt,
      trip.hour,
      trip.graphics === 2 || (trip.graphics === 0 && economyMode),
      pack,
      activeRide,
    )
    if (parked && pack.locals?.meeting && !activeRide) {
      const found = advanceCommunity(pack, p, trip.hour)
      if (found) {
        toast(found.line, 5900)
        pendingSave = true
      }
    }
    const local = area.animate?.(p, time, dt, keys.has('KeyH'), store.action)
    if (parked && area.id === 'route') pedestrian = guest || local
    area.birds?.(p, time, dt, keys.has('KeyH'))
    if (parked || trip.auto || air.airborne) {
      slipping = false
      scrub = 0
    }
    if (!parked) area.tracks?.(air.airborne ? { ...p, speed:0 } : p, slipping)
    const where = shelteredRoom()
    if (where !== room) {
      if (where) {
        cue('arrive')
        nextRoomSound = time + 4
      }
      room = where
    }
    const terrace = seat?.table?.uid === region.terrace.uid
    const coffeeSeat = coffeeByUid.get(seat?.table?.uid)
    serviceRoot.position.y = coffeeSeat ? coffeeSeat.y - ridge.height(p.s) : 0
    const atTable = terrace || coffeeSeat
    deckService(
      time,
      dt,
      atTable ? store.action : null,
      atTable ? seat : null,
      atTable ? served(seat, pack) : [],
    )
    const atCafe = terrace
      ? region.terrace
      : seat?.patio &&
        seat.table &&
        area.plan?.venues.find((v) => v.uid === seat.table.uid)
    const openPatio = !!atCafe && openNow(atCafe, trip.hour)
    if (
      (openPatio ||
        room === 'bar' ||
        (room === 'cafe' &&
          openNow(area.plan?.locate(p.x, p.z)?.venue ?? {}, trip.hour)) ||
        (!area.plan && parked && byCafe(p))) &&
      time > nextRoomSound
    ) {
      nextRoomSound = time + 7 + Math.random() * 11
      cue(Math.sin(time) > 0.21 ? 'steam' : 'cups')
    }
    setCamera(dt)
    lead(trip.charging, parked || p, ride,area.plan?.court?.near(parked||p))
    opening?.(dt, camera)
    const coastFrame =
      area.id === 'route'
        ? parked
          ? localShore(p, along(p.s))
          : along(p.s)
        : null
    const bore = area.id === 'route' && routeSites.tunnel(p.s)
    const covered = !!bore && project(p.x, p.z, p.s).side === bore.side
    if (covered) scene.userData.rain = 0
    light(camera.position, time, trip.hour, {
      covered,
      latitude: area.plan?.geo
        ? streetProjection(area.plan.geo, p).lat
        : coastalFrame.tie[1] - p.z / 110980,
      rotation: area.plan?.geo?.rotation ?? 0,
      forward: camera.getWorldDirection(shadowForward),
      ...p,
      trip,
      time,
      sheltered:
        covered ||
        (!!parked &&
          (!!room ||
            (area.id === 'route' &&
              stationDistance(p) < 9 &&
              project(p.x, p.z, p.s).d > 8))),
      walking: !!parked,
      district: !!area.plan,
      coastline: coastFrame,
    })
    if (area.plan?.relief) scene.fog.density *= 1 - .42 * scene.userData.skyState.day * (1 - trip.rain)
    roadLights.forEach((apply, i) => apply(i >= cars.length || !parked))
    pods.tick(p, time, area.id === 'route')
    spray(parked || air.airborne ? null : ride.root, p.speed, traffic, camera.position)
    const bluff = area.byway && cliffAt(p.x, p.z)
    const seaside =
      bluff &&
      (bluff.site.tour.query === 'monterey' ? bayAudio : cliffMix)(
        bluff.site,
        bluff.x,
        bluff.z,
        time,
        trip.rain || 0,
        camera.rotation.y,
      )
    const routeDeck = !!parked && !area.plan && onPier(p.x, p.z, 0) === true
    const survey =
      !seaside && coastFrame &&
      surveySound(
        p,
        camera.rotation.y,
        coastFrame.angle,
        coverage(p.x, p.z),
        surf,
        routeDeck,
      )
    const shore = seaside
      ? seaside.distance
      : shoreFoot
        ? Math.max(0, -shoreFoot.offset)
        : area.id === 'route'
          ? (survey?.distance ?? coastFrame.beach ?? coastFrame.coast)
          : Math.abs(p.x + area.plan.style.shore)
    const wharf = atPort()
    const cafeEntry = parked && area.id === 'route' && coffeeAt(p.x, p.z, 4)
    const machine = cafeEntry?.shop?.machine
    const cafeActive = machine && openNow(cafeEntry.shop, trip.hour)
    sound(
      p.speed,
      false,
      !parked && (keys.has('KeyH') || (honk && drag)),
      clamp(1 - shore / 215, 0, 1),
      !!parked,
      {
        room,
        wharf: wharf?.volume ?? survey?.wharf ?? 0,
        rideId: activeRide?.id,
        rideSpeed: activeRide?.speed || 0,
        rideAge: activeRide?.age,
        rideConfig: activeRide?.site.park.config,
        byKitchen: wharf?.shop?.kind === 'kitchen',
        midway: area.boardwalk
          ? area.boardwalk.volume(p)
          : wharf?.site.park
            ? clamp((wharf.u - 160) / 90, 0, 1) *
              clamp((225 - wharf.v) / 110, 0, 1)
            : 0,
        coffee: cafeActive ? coffeeMix(p.x, p.z) : 0,
        coffeePan: cafeActive
          ? clamp(
              ((machine.x - p.x) * Math.cos(camera.rotation.y) -
                (machine.z - p.z) * Math.sin(camera.rotation.y)) *
                0.32,
              -1,
              1,
            )
          : 0,
        deck: !!onTownDeck || (routeDeck && !survey),
        cafe: openPatio || room === 'cafe',
        inland:
          !!area.plan?.streetTrees && p.x >= area.plan.streetTrees.inlandFrom,
        hour: trip.hour,
        impacts,
        pace: seat || spring.air || spring.state === 'settle' ? 0 : lastPace,
        run: running,
        rain: trip.rain,
        sweep: scene.userData.windshield,
        sand: !!shoreFoot || (parked && coastFrame?.beach < 17),
        wading: shoreFoot?.depth > 0,
        surf: seaside?.surf ?? surfMix(p.x, p.z, time, trip.rain || 0, shore),
        seaPan:
          seaside?.seaPan ??
          survey?.seaPan ??
          -Math.cos(camera.rotation.y - (coastFrame?.angle ?? 0)),
        inside: view === 3,
        aperture: view === 4 || view === 5 ? 1 : trip.aperture,
        gravel: trip.gravel,
        wood:
          !!onTownDeck ||
          wharf?.wood ||
          !!room ||
          (!!parked &&
            area.id === 'route' &&
            (onPier(p.x, p.z, 0.26) === true ||
              (stationDistance(p) < 15 && project(p.x, p.z, p.s).d > 14.7))),
        model,
        pass,
        pan,
        bob,
        slipping,
        scrub,
        airborne: air.airborne,
        load: key('KeyW') || trip.auto,
      },
    )
    if (now - refresh > 67 || refresh < 0) {
      refresh = now
      updateHUD()
    }
    if (hidden) return
    renderView()
    if (captureNext) {
      cue('shutter')
      captureNext = false
      if (parked && area.id === 'route') {
        if (pods.framed(camera)) {
          pack.dolphinPhotos = (pack.dolphinPhotos || 0) + 1
          pendingSave = true
        }
        const at = around(p, along)
        if (at?.here) remember(pack, at.spot.id, 'photo', trip)
      }
      if (snapshotPage(pack, area.id, p, trip, canvas)) pendingSave = true
      photograph(canvas, toast)
    }
  }
  // A shareable walking start for each reviewed beach. Leave the normal
  // new-trip flow and existing local save untouched.
  const siteId = new URLSearchParams(location.search).get('walk')
  const selected = sites.find((o) => o.id === siteId)
  if (selected?.drifts?.length && selected.access != null) {
    const start = selected.start + selected.access
    const [offset, center, , width] = selected.drifts[0]
    const station = selected.start + offset
    const q = along(station),
      gate = along(start)
    go('route', start)
    const distance = center - width - 1.3
    const point = (a, d) => ({
      x: a.x - d * Math.cos(a.angle),
      z: a.z + d * Math.sin(a.angle),
      s: a.s,
      angle: a.angle,
      speed: 0,
    })
    const carSpot = point(gate, selected.verge + 4.85),
      foot = point(q, distance)
    carSpot.angle -= Math.PI / 2
    if (valid(carSpot.x, carSpot.z, 1.09) && valid(foot.x, foot.z, 0.27)) {
      parked = carSpot
      Object.assign(p, foot)
      p.angle = facing = q.angle + Math.PI / 2
      pitch = -0.174
      hints(true)
      toast('Beach trail · W to cross the dunes · Shift to run', 3600)
    }
  }
  function arriveAtShop(arrival, v) {
    const parkZ =
      (v.retail ? arrival.venues.find((b) => b.kind === 'cafe').z : v.z) + 4.6
    const edge = v.parking ? null : arrival.street?.section(parkZ).edge
    parked = {
      ...p,
      x: Number.isFinite(edge) ? edge - 1.42 : v.x - 4.6,
      z: parkZ,
      ...(parkingSpace(v) ??
        (v.parking
          ? { x: v.parking[0], z: v.parking[1], angle: v.parking[2] }
          : {})),
    }
    Object.assign(p, v.retail ? { x: v.x + 2.7, z: v.z } : placed(v, v.terrace ? -2.25 : -3.7, 0))
    p.angle = facing = (v.yaw || 0) + ((v.retail ? 1 : -1) * Math.PI) / 2
    pitch = 0
    intro = 0
    hints(true)
    area.update(p, false)
    toast(
      (v.retail ? v.name : arrival.name) + ' · W to walk in · E at the counter',
      3500,
    )
  }
  const stopName = new URLSearchParams(location.search).get('stop')
  const query = new URLSearchParams(location.search)
  const arrival = districts.get(
    new URLSearchParams(location.search).get('district'),
  )
  const legacyDistrict =
    stopName &&
    [...districts.values()].find((d) =>
      d.venues.some((v) => v.legacyStop === stopName),
    )
  const localStop = legacyDistrict?.venues.find(
    (v) => v.legacyStop === stopName,
  )
  const cityZ = localStop?.z
  if (arrival) {
    go(arrival.id)
    const v =
      arrival.businesses.find((v) => v.id === stopName) ||
      arrival.venues.find((v) => v.kind === 'cafe') ||
      arrival.venues[0]
    trip.hour = 16.6
    trip.weather = 1
    if(arrival.court && !stopName) toast(arrival.tip,8500)
    else arriveAtShop(arrival, v)
    if (query.has('table') && v.menu) {
      const patio = arrival.street?.patios.find((t) => t.uid === v.uid)
      const place =
        (query.get('table') === 'outside' &&
          (patio?.seats[0] ?? v.seats.find((q) => q.patio))) ||
        v.seats[0]
      Object.assign(
        p,
        place.patio && v.court
          ? {
              x: place.x + 0.62 * Math.sin(place.angle),
              z: place.z + 0.62 * Math.cos(place.angle),
            }
          : placed({ ...place, yaw: v.yaw }, -0.88, 0),
      )
      interact()
      toast('Q to order at your table · E to stand', 5400)
    }
  } else if (stopName === 'moonbucks' || localStop) {
    if (localStop) go(legacyDistrict.id)
    else go('route', 15444)
    const a = localStop
      ? { x: localStop.offset, z: cityZ, angle: 0 }
      : along(15444)
    const right = (u) => ({
      x: a.x + u * Math.cos(a.angle),
      z: a.z - u * Math.sin(a.angle),
    })
    parked = { ...p, ...right(localStop ? 9 : 8.35) }
    Object.assign(p, right(16.78))
    p.angle = facing = a.angle - Math.PI / 2
    pitch = -0.11
    intro = 0
    hints(true)
    area.update(p, false)
    toast('E to interact · B for your bag · F by the car')
  }
  function startDream() {
    go('route', pierStation)
    const road = along(pierStation - 13)
    parked = {
      ...worldAt(road, -8.05, 0),
      angle: road.angle + Math.PI,
      s: road.s,
      speed: 0,
    }
    Object.assign(p, pierPoint(0, 175))
    facing = p.angle
    pitch = 0.01
    trip.hour = 17.22
    trip.weather = 1
    intro = 0
    hints(true)
    area.update(p, false)
    toast('Malibu Pier · E to sit under an umbrella · Q for the menu', 7200)
  }
  el('daybreak').onclick = () => {
    if (!trip.charging && !store.action) {
      disengage()
      trip.destination = null
      startDream()
    } else toast('Finish your current stop first')
  }
  function scenicDrive(d) {
    if (!d?.approach) return
    if (trip.charging || store.action || transfer)
      return toast('Finish your current stop first')
    const { from, hour, stop } = d.approach
    const target = d.venues.find((v) => v.id === stop)
    const start =
      query.get('near') === '1' && d.junction
        ? d.station + Math.sign(from - d.station) * 145
        : from
    jump('route', start, d.station < from)
    trip.hour = hour
    trip.weather = 1
    trip.destination = {
      name: target.name,
      id: d.id,
      venue: target.uid,
      s: d.station,
      ...target.door,
    }
    pilot()
    toast(
      d.approach.title +
        ' · ' +
        target.name +
        ' · G to take over · M for sound',
      6500,
    )
  }
  for (const district of districts.values()) {
    if (!district.approach) continue
    const button = document.createElement('button')
    button.textContent = 'Sunset drive · ' + district.name
    button.onclick = () => scenicDrive(district)
    el('daybreak').after(button)
  }
  const lookout = placesOfInterest.find((v) => v.vista === query.get('vista'))
  if (lookout) {
    jump('route', lookout.s - 235, false)
    trip.hour = 16.91
    trip.weather = 1
    choose(lookout, true)
  }
  if (query.has('drive')) scenicDrive(districts.get(query.get('drive')))
  if (arrival && query.get('light') === 'evening') trip.hour = 17.35
  if (arrival && query.get('light') === 'morning') trip.hour = 10.3
  if (arrival && query.get('light') === 'night') trip.hour = 19.1
  if (new URLSearchParams(location.search).has('dream')) startDream()
  if (new URLSearchParams(location.search).has('recovery')) {
    const start = along(trailhead)
    Object.assign(p, worldAt(start, -mainLane, 0), { angle: start.angle })
    trip.density = 1
    toast('Wrong lane · Press G to recover', 8300)
  }
  if (new URLSearchParams(location.search).has('afternoon')) {
    go('route', origin - 580)
    trip.hour = 17.48
    trip.weather = 1
    const s = nearestStop(origin)
    trip.destination = { name: brand(s)[0], s, id: 'route', service: true }
    toast('Malibu · G to cruise to ' + brand(s)[0] + ' · M for sound', 7500)
  }
  if (new URLSearchParams(location.search).get('app') === 'youtube')
    el('deck').querySelector('[data-tab="2"]').click()
  // Shareable test starts stay independent of the player's saved journey.
  if (
    !location.search ||
    query.has('morning') ||
    query.has('opening') ||
    query.has('create') ||
    query.has('avenue') ||
    query.has('hotel') ||
    query.has('north')
  ) {
    const legacy = query.has('hotel') || query.has('north')
    const [id, venue] = (legacy ? itinerary.hotel : itinerary.origin).split('/')
    const home = districts.get(id)
    const v = home.venues.find((v) => v.id === venue)
    jump(id, home.station)
    trip.hour = itinerary.departure
    trip.weather = 1
    trip.destination = legacy
      ? journeyEnd
      : {
          ...places.find((q) => q.venue === itinerary.firstStop.venue),
          onward: true,
        }
    arriveAtShop(home, v)
    settleIn(v)
    if (
      (normalStart && !progress.snapshot && !location.search) ||
      query.has('opening') ||
      query.has('create')
    )
      startFilm = () => {
        if (!matchMedia('(prefers-reduced-motion: reduce)').matches)
          opening = prologue({
            home: v,
            car: parked,
            actor: avatar.root,
            name: customize.snapshot().characterName,
            area: home.name,
            region: itinerary.regionLabel,
            meal: trip.destination.name,
            goal: journeyEnd.name.split(' · ')[0],
            miles: Math.round(length / 1609.344),
            end: () => {
              opening = null
            },
          })
      }
    if (legacy)
      toast(v.name + ' · G for Autopilot · W to walk · F to board', 6200)
    else el('toast').style.opacity = 0
    const start = area.avenues?.nodes.find((n) => n.id === query.get('avenue'))
    if (start) {
      Object.assign(
        p,
        start.world(
          Math.min(2.65, (start.widths[0] - 4) * 0.36),
          start.widths[1] / 2 + 24,
        ),
        { angle: start.bearing },
      )
      orient()
      intro = 0
      toast(
        start.roads.join(' × ') +
          ' · G for breakfast at ' +
          trip.destination.name,
        7500,
      )
    } else if (query.has('north')) {
      Object.assign(p, parked)
      delete p.promenade
      delete p.strand
      orient()
      pilot()
    }
  }
  if (normalStart && progress.snapshot) loadTrip(progress.snapshot)
  if (
    query.has('create') ||
    ((normalStart || query.has('opening')) &&
      !customize.snapshot().characterName)
  ) {
    creating = true
    modal = 'studio'
    customize(null, true)
  } else startFilm?.()
  if (query.has('sur')) {
    jump('route', highlandStart)
    intro = 0
    trip.hour = 16.65
    trip.weather = 1
    choose(journeyEnd, true)
  }
  if (query.has('gate')) {
    const goal = journeyEnd
    jump(goal.id)
    const [x, z, angle] = area.plan.suspension.preview
    Object.assign(p, { x, z, angle })
    heading = prevAngle = yaw = p.angle
    intro = 0
    trip.hour = 16.85
    trip.weather = 1
    choose(goal, true)
  }
  function pacificDrive(d = region.drive) {
    if (transfer || store.action || trip.charging)
      return toast('Finish your current stop first')
    const target = d.marker
      ? {
          ...coastalRoad.places.find((q) => q.name === d.marker),
          id: 'route',
          x: 3,
          z: 0,
        }
      : d.endpoint === 'origin'
        ? places.find((q) => q.district && q.id === endpoints[0].id)
        : d.stop
          ? places.find((q) => q.outing === d.stop || q.vista === d.stop)
          : journeyEnd
    jump('route', d.start, target.s < d.start)
    intro = 0
    trip.hour = d.hour
    trip.weather = 1
    choose(target, true)
    view = 6
    rig.reset(true)
    toast(d.title + ' · G to take over · Shift + 6 for chase view', 6800)
  }
  const passage = region.passages.find((q) => q.id === query.get('coast'))
  const scenic = passage ? { ...passage } : requestDrive(query)
  function visitCoffee(v, atHour = 10.2) {
    if (transfer || store.action || trip.charging)
      return toast('Finish your current stop first')
    jump('route', v.s)
    trip.weather = 1
    trip.hour = atHour
    intro = 0
    parked = curbParking(v)
    Object.assign(p, v.at(0, Math.min(4.7, v.apron * 0.64)), {
      angle: v.angle,
      s: v.s,
      speed: 0,
    })
    facing = p.angle
    pitch = -0.04
    hints(true)
    area.update(p, false)
    rig.reset(true)
    toast(
      v.name + ' · ' + v.street + ' · W to enter · E at a table or the counter',
      6900,
    )
  }
  function curbParking(v) {
    const { n, a, d, u } = v.approach
    // Search in the actual kerb lane, avoiding cars already placed by the street.
    const offset = Math.sign(u) * (a.width * 0.5 - 1.28)
    let bay
    for (let i = 0; i < 120; i++) {
      const run = d + (i % 2 ? 1 : -1) * (6 + Math.floor(i / 2) * 0.68)
      if (run < 17 || run > a.length - 4) continue
      const pos = {
        x: n.x + a.dx * run - a.dz * offset,
        z: n.z + a.dz * run + a.dx * offset,
        angle: a.angle + (u < 0 ? Math.PI : 0),
        s: n.s,
        speed: 0,
      }
      if (bodyClear(pos) && !blockedByCar(pos)) {
        bay = pos
        break
      }
    }
    return bay ?? { ...p, speed: 0 }
  }
  function visitWaterfront(site, atHour, approach = false, spot = '') {
    if (transfer || store.action || trip.charging)
      return toast('Finish your current stop first')
    if (spot === 'drive') {
      jump('route', site.approach.n.s - 245)
      trip.hour = atHour
      trip.weather = 1
      intro = 0
      choose(portGoal(site), true)
      return
    }
    jump('route', site.s)
    trip.hour = atHour
    trip.weather = 1
    intro = 0
    parked = curbParking(site)
    const rideGate = site.park?.rides.find((r) => r.id === spot)
    const vendor = site.shops.find((v) => v.kind === spot)
    const start = rideGate
      ? { x: rideGate.x, z: rideGate.z }
      : vendor
        ? vendor.at(0, 4.4)
        : spot === 'beach'
          ? strandOut(site, site.point(0, site.plaza[3] - 15)).at(-1)
          : approach
            ? site.walk[0]
            : site.pier(6, -28)
    if (spot === 'beach') p.strand = site.id
    Object.assign(p, start, {
      angle:
        rideGate?.angle ??
        vendor?.angle ??
        (approach ? site.street.angle : site.deck.angle + 0.16) + Math.PI,
      s: site.s,
      speed: 0,
    })
    facing = p.angle
    pitch = -0.045
    area.update(p, false)
    hints(true)
    rig.reset(true)
    toast(site.name + ' · L for local walks · E to interact · G for Auto', 6800)
  }
  function nearCityPier() {
    return area.boardwalk?.near(p.x, p.z, 72)
  }
  function visitPier(site, spot, hour) {
    if (transfer || store.action || trip.charging)
      return toast('Finish your current stop first')
    jump(site.district, 0, false, true)
    trip.hour = hour
    trip.weather = 1
    intro = 0
    if (site.parking) {
      const [x, z, angle] = site.parking
      Object.assign(p, { x, z, angle })
      heading = prevAngle = yaw = angle
      if (spot === 'drive') {
        area.update(p, false)
        rig.reset(true)
        return choose({ ...journeyEnd, scenic: site.scenic }, true)
      }
    }
    parked = { ...p }
    const walks = area.boardwalk.walks
    const q =
      walks.find((q) => q.id === spot) ??
      walks.find((q) => q.id === site.start) ??
      walks[0]
    Object.assign(p, { x: q.x, z: q.z, angle: q.angle, speed: 0 })
    facing = q.angle
    pitch = spot === 'wheel' ? 0.22 : -0.045
    area.update(p, false)
    rig.reset(true)
    hints(true)
    toast(q.name + ' · L for local walks · G to return to the car', 4600)
  }
  function visitDrive(spot, hour, ctx = byways[0]) {
    const { site: cliff, gate } = ctx,
      cliffStops = cliff.stops
    if (transfer || store.action || trip.charging)
      return toast('Finish your current stop first')
    if (spot === 'route') return choose(driveGoal(ctx), true)
    const turn = spot === 'turn'
    jump('route', turn ? gate.approach.n.s - 245 : cliff.s)
    trip.hour = hour
    trip.weather = 1
    intro = 0
    if (turn) return choose(driveGoal(ctx), true)
    const stop = cliffStops.find((q) => q.id === spot)
    Object.assign(
      p,
      cliff.world(
        stop?.d ?? cliff.tour.drives?.[spot] ?? cliff.tour.start,
        stop ? 2.94 : 1.82,
      ),
      { speed: 0 },
    )
    orient()
    if (stop) {
      parked = { ...p }
      Object.assign(p, { x: stop.x, z: stop.z, angle: stop.angle })
      facing = stop.angle
      pitch = stop.pitch ?? -0.105
      hints(true)
      toast(stop.name + ' · L for local walks · G to return', 6200)
    } else {
      if (spot !== 'manual') choose(driveGoal(ctx), true)
      if (query.get('view') === 'driver') view = 3
    }
    area.update(p, false)
    rig.reset(true)
  }
  const wharfStart = waterfronts.find((v) => v.id === query.get('waterfront'))
  const coffeeStart = coffeeStops.find((v) => v.id === query.get('coffee'))
  const streetStart = blockStart(query.get('block'))
  const initialByway = byways.find(({ site }) =>
    query.has(site.tour.query ?? 'westcliff'),
  )
  const initialPier = cityPiers.find((q) => query.has(q.query))
  if (initialPier) {
    const h = query.get('hour')?.trim()
    visitPier(
      initialPier,
      query.get(initialPier.query),
      h && +h >= 0 && +h < 24 ? +h : 17.25,
    )
  } else if (initialByway) {
    const h = query.get('hour')?.trim()
    visitDrive(
      query.get(initialByway.site.tour.query ?? 'westcliff'),
      h && +h >= 0 && +h < 24 ? +h : 17.15,
      initialByway,
    )
  } else if (wharfStart) {
    const h = query.get('hour')?.trim()
    visitWaterfront(
      wharfStart,
      h && +h >= 0 && +h < 24 ? +h : 17.45,
      query.has('approach'),
      query.get('spot'),
    )
  } else if (coffeeStart) {
    const h = query.get('hour')?.trim()
    visitCoffee(coffeeStart, h && +h >= 0 && +h < 24 ? +h : 10.2)
  } else if (streetStart) {
    const { x, z, s, angle, name } = streetStart
    jump('route', s)
    Object.assign(p, { x, z, s, angle })
    orient()
    intro = 0
    const hour = query.get('hour')?.trim()
    trip.hour = hour && +hour >= 0 && +hour < 24 ? +hour : 15.3
    trip.weather = 1
    area.update(p)
    choose(journeyEnd, query.has('auto'))
    if (query.get('view') === 'driver') view = 3
    rig.reset(true)
    if (!trip.auto) toast(name + ' · WASD to drive · G for Highway 1', 6600)
  } else if (scenic) {
    const hour = query.get('hour')?.trim()
    if (hour && +hour >= 0 && +hour < 24) scenic.hour = +hour
    pacificDrive(scenic)
    if (query.get('view') === 'driver') view = 3
  } else if (query.has('pacific')) pacificDrive()
  if (query.has('california')) pacificDrive(region.north)
  function trailPreview(stop, atEnd = true) {
    launchStop(stop)
    const r = trailAt(stop.station)
    if (atEnd) {
      Object.assign(p, r.points.at(-1))
      p.angle = facing = vistaPose(r).angle
      pitch = vistaPose(r).pitch
      toast(
        stop.name +
          (r.lodging ? ' · E to check in' : ' · 6 for camera · 7 for photo') +
          ' · G to return',
        4200,
      )
    }
    trip.hour = 17.28
    trip.weather = 1
    area.update(p)
  }
  const visitTrail = chapterStops.find(
    (q) => q.trail && q.id === query.get('trail'),
  )
  if (visitTrail) trailPreview(visitTrail)
  if (query.has('incline')) {
    const d = [...districts.values()].find((d) => d.bluff)
    if (d) {
      go(d.id)
      Object.assign(p, { x: d.grade.x + 2.55, z: d.grade.z + 83, angle: 0 })
      orient()
      intro = 0
      trip.hour = 16.55
      trip.weather = 1
      choose(journeyEnd, true)
    }
  }
  // Isolated short scenes use the real trip controller and leave progress alone.
  const courtyard = lodges.find((v) => v.uid === 'lodge/' + query.get('motel'))
  if (courtyard) {
    const a = along(courtyard.s)
    jump('route', courtyard.s)
    intro = 0
    trip.energy = 12
    trip.hour = 8.4
    trip.weather = 1
    pack.cash = 10000
    parked = {
      ...p,
      ...worldAt(a, 8.45, 0),
      angle: a.angle,
      speed: 0,
      s: courtyard.s,
    }
    facing = a.angle - Math.PI / 2
    Object.assign(p, worldAt(a, 11.25, -0.36), {
      angle: facing,
      speed: 0,
      s: courtyard.s,
    })
    pitch = -0.05
    area.update(p, false)
    hints(true)
    rig.reset(true)
    toast(
      courtyard.name +
        ' · W to the office · E to check in · G for an automatic stay',
      7000,
    )
  }
  const previewStop = query.get('break')
  if (['motel', 'coffee', 'station', 'nap'].includes(previewStop)) {
    const inn = previewStop === 'motel' || previewStop === 'nap'
    const s = inn ? nearestLodge(origin).s : nearestStop(origin)
    jump('route', s - 600)
    intro = 0
    trip.hour = previewStop === 'motel' ? 20.5 : 16.7
    trip.weather = 1
    trip.density = 1
    pack.cash = 10000
    if (inn) trip.energy = previewStop === 'nap' ? 29 : 14
    else {
      trip.energy = previewStop === 'coffee' ? 18 : 74
      trip.tanks[model] = 14
      trip.comfort = 14
      trip.water = 15
      trip.food = 17
      pack.water = pack.food = 0
    }
    choose(journeyEnd, true)
    toast('Autopilot · G to take over', 4000)
  }
  // Shareable day trips use the same entrances and routing as Travel.
  const page = pageTarget(query.get('journey'))
  if (page) {
    intro = 0
    trip.hour = page.id === 'route' ? 15.3 : page.s === 0 ? 9 : 16.4
    trip.weather = 1
    if (page.id === 'route') {
      jump('route', Math.max(10, page.s - 280))
      choose(page, false)
    } else {
      jump(page.id, page.s, false, page.pier, page.venue, page)
      const start = scenicApproach(page)
      if (start && valid(start.x, start.z, 1.12)) {
        Object.assign(p, start)
        orient()
        area.update(p, false)
      }
      toast(page.name + ' · T to explore the coast', 5200)
    }
  }
  renderer.setAnimationLoop(frame)
}
