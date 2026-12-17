import { acoustics } from './acoustics'
import { coffeeSound } from './coffeeSound.js'
import { wharfSound } from './wharfSound.js'
import { midwaySound } from './midwaySound.js'
let space, counter, pilings, midway
import { el, toast } from './hud'
let gust, air, ctx, volume, engine, wind, horn, surf, swell, tire
let surfPan, sprayPan, hiss, breakers, boom
let enabled = true
function unlock() {
  if (!window.AudioContext) return
  if (!ctx) init()
  ctx
    .resume()
    .then(() => {
      if (ctx.state === 'running') {
        removeEventListener('pointerdown', unlock, true)
        removeEventListener('keydown', unlock, true)
      }
    })
    .catch(() => {})
}
addEventListener('pointerdown', unlock, true)
addEventListener('keydown', unlock, true)
let motor,
  rubber,
  flip,
  previousHalf = 0
let harmonics,
  passBy,
  pan,
  roadFilter,
  foot,
  shoe,
  lastStep = 0
function icon() {
  el('audio').setAttribute('aria-pressed', String(enabled))
  el('audio').innerHTML =
    '<svg viewBox="0 0 24 24"><path d="M3 9h4l5-5v16l-5-5H3z"/><path d="' +
    (enabled ? 'M16 8q4 4 0 8M19 5q7 7 0 14' : 'M16 9l6 6m0-6-6 6') +
    '"/></svg>'
}
icon()
function init() {
  ctx = new AudioContext()
  volume = ctx.createGain()
  volume.gain.value = 0
  volume.connect(ctx.destination)
  function tone(f, type, gain) {
    const osc = ctx.createOscillator(),
      out = ctx.createGain()
    osc.type = type
    osc.frequency.value = f
    out.gain.value = gain
    osc.connect(out)
    out.connect(volume)
    osc.start()
    return { osc, gain: out.gain }
  }
  engine = tone(42, 'triangle', 0.21)
  harmonics = [
    tone(80, 'triangle', 0),
    tone(125, 'sine', 0),
    tone(205, 'sine', 0),
  ]
  horn = tone(392, 'sawtooth', 0)
  const noise = ctx.createBuffer(1, ctx.sampleRate * 3, ctx.sampleRate)
  const buffer = noise.getChannelData(0)
  for (let i = 0; i < buffer.length; i++) buffer[i] = Math.random() * 2 - 1
  const source = ctx.createBufferSource()
  percussion = noise
  space = acoustics(ctx, volume, noise)
  counter = coffeeSound(ctx, space.spot)
  pilings = wharfSound(space.wash)
  midway = midwaySound(space.wash, cue)
  source.buffer = noise
  source.loop = true
  wind = ctx.createBiquadFilter()
  wind.type = 'lowpass'
  wind.frequency.value = 150
  source.connect(wind)
  wind.connect(volume)
  // Separate the low road rumble and the slow wash of the surf.
  tire = ctx.createGain()
  wind.disconnect()
  wind.connect(tire).connect(volume)
  surf = ctx.createBiquadFilter()
  surf.type = 'lowpass'
  surf.frequency.value = 850
  swell = ctx.createGain()
  // Three decorrelated layers. The bass of the breaker travels further
  // inland than the treble of bubbles in the nearest sheet of water.
  surfPan = ctx.createStereoPanner()
  sprayPan = ctx.createStereoPanner()
  swell.gain.value = 0
  source.connect(surf).connect(swell).connect(surfPan).connect(volume)
  function seawater(type, hz, offset) {
    const loop = ctx.createBufferSource(),
      filter = ctx.createBiquadFilter(),
      level = ctx.createGain()
    loop.buffer = noise
    loop.loop = true
    loop.playbackRate.value = 0.94 + offset * 0.056
    filter.type = type
    filter.frequency.value = hz
    filter.Q.value = 0.62
    level.gain.value = 0
    loop.connect(filter).connect(level)
    loop.start(0, offset)
    return { level, filter }
  }
  breakers = seawater('bandpass', 545, 0.62)
  hiss = seawater('bandpass', 3520, 1.45)
  boom = seawater('lowpass', 175, 2.13)
  breakers.level.connect(surfPan)
  hiss.level.connect(sprayPan).connect(volume)
  boom.level.connect(volume)
  pan = ctx.createStereoPanner()
  roadFilter = ctx.createBiquadFilter()
  roadFilter.type = 'bandpass'
  roadFilter.Q.value = 0.41
  passBy = ctx.createGain()
  passBy.gain.value = 0
  source.connect(roadFilter).connect(passBy).connect(pan).connect(volume)
  foot = ctx.createGain()
  foot.gain.value = 0
  shoe = ctx.createBiquadFilter()
  shoe.type = 'lowpass'
  source.connect(shoe).connect(foot).connect(space.spot)
  shower = ctx.createGain()
  shower.gain.value = 0
  const rain = ctx.createBiquadFilter()
  rain.type = 'lowpass'
  rain.frequency.value = 5000
  source.connect(rain).connect(shower).connect(volume)
  // Two filtered noise bands for wet rubber and the short reversal
  // at the end of a sweep, mixed from the actual blade angle.
  motor = ctx.createBiquadFilter()
  motor.type = 'bandpass'
  motor.Q.value = 2.6
  rubber = ctx.createGain()
  flip = ctx.createGain()
  flip.gain.value = rubber.gain.value = 0
  source.connect(motor).connect(rubber).connect(volume)
  const pivot = ctx.createBiquadFilter()
  pivot.type = 'lowpass'
  pivot.frequency.value = 370
  source.connect(pivot).connect(flip).connect(volume)
  air = ctx.createStereoPanner()
  air.pan.value = -0.73
  gust = ctx.createGain()
  gust.gain.value = 0
  const gustFilter = ctx.createBiquadFilter()
  gustFilter.type = 'lowpass'
  gustFilter.frequency.value = 1680
  source.connect(gustFilter).connect(gust).connect(air).connect(volume)
  source.start()
}
export function toggle() {
  if (!ctx) init()
  ctx.resume()
  enabled = !enabled
  icon()
  toast(enabled ? 'Sound on' : 'Sound off')
}
export function sound(
  speed,
  paused,
  honk,
  beach = 0,
  walking = false,
  mix = {},
) {
  if (!ctx) return
  const t = ctx.currentTime
  volume.gain.setTargetAtTime(enabled && !paused ? 0.43 : 0, t, 0.06)
  const aperture = walking ? 0 : mix.aperture || 0
  const closedCabin = mix.inside && !walking ? 1 - aperture : 0
  // A continuous doorway blend keeps the weather and passing tyres
  // audible from window seats. Preserve the previous mix elsewhere.
  const coffee = walking ? Math.max(0, Math.min(1, mix.coffee || 0)) : 0
  const shelter = coffee ? Math.min(1, coffee * 1.65) : mix.room ? 1 : 0
  const pier = pilings(t, mix, walking, enabled && !paused)
  const fair = midway(t, mix, walking, enabled && !paused)
  const exposure = pier?.level ?? 0
  // A beach under the boards should never add sand or wet footsteps.
  if (pier)
    mix = {
      ...mix,
      sand: !mix.wood && mix.sand,
      gravel: !mix.wood && mix.gravel,
      wading: !mix.wood && mix.wading,
      deck: pier.deck,
      pass: (mix.pass || 0) * (1 - 0.84 * exposure),
    }
  if (
    !paused &&
    counter(t, coffee, mix.coffeePan, enabled, fair?.crowd) &&
    !mix.room
  )
    cue('arrive')
  if (enabled && !paused)
    space.tick(
      t,
      coffee ? { ...mix, cafe: false, room: coffee >= 0.5 } : mix,
      walking,
      closedCabin,
    )
  const sweeping = mix.inside && !walking && mix.sweep?.hz
  const phase = sweeping ? mix.sweep.phase : 0
  const angular = Math.abs(Math.sin(phase))
  motor.frequency.setTargetAtTime(194 + 224 * angular, t, 0.045)
  rubber.gain.setTargetAtTime(
    sweeping ? angular * (0.17 - 0.052 * (mix.rain || 0)) : 0,
    t,
    0.047,
  )
  const half = phase >= Math.PI
  if (sweeping && previousHalf !== half) {
    flip.gain.cancelScheduledValues(t)
    flip.gain.setTargetAtTime(0.154, t, 0.006)
    flip.gain.setTargetAtTime(0, t + 0.018, 0.042)
  }
  previousHalf = half
  shower.gain.setTargetAtTime(
    (mix.rain || 0) * (0.21 - 0.15 * closedCabin) * (1 - 0.84 * shelter),
    t,
    0.4,
  )
  if (stationGain)
    stationGain.gain.setTargetAtTime(
      channel ? level * (walking ? 0.15 - 0.107 * shelter : 1) : 0,
      t,
      0.21,
    )
  const buffeting = 0.77 + 0.14 * Math.sin(t * 16) + 0.09 * Math.sin(t * 25)
  air.pan.setTargetAtTime(fair?.pan ?? -0.73, t, 0.15)
  gust.gain.setTargetAtTime(
    buffeting *
      (fair?.wind ??
        aperture *
          Math.min(1.5, Math.abs(speed) / 29) *
          (mix.inside ? 0.86 : 0.6)),
    t,
    0.1,
  )
  const { crash = 0, fizz = 0, shore = 0 } = mix.surf || {}
  // Distance from dry sand increases out on a pier, yet the water stays close.
  const ocean =
    Math.max(beach, exposure) *
    (mix.surf?.exposure ?? 1) *
    (1 - 0.82 * closedCabin) *
    (1 - 0.87 * shelter)
  const storm = 1 + 0.52 * (mix.rain || 0)
  const oceanPan = mix.seaPan || 0
  surfPan.pan.setTargetAtTime(pier?.surfPan ?? 0.54 * oceanPan, t, 0.15)
  sprayPan.pan.setTargetAtTime(pier?.sprayPan ?? 0.79 * oceanPan, t, 0.15)
  swell.gain.setTargetAtTime(
    ocean * (0.15 + 0.15 * shore + 0.14 * fizz),
    t,
    0.42,
  )
  surf.frequency.setTargetAtTime(620 + 510 * fizz, t, 0.23)
  boom.level.gain.setTargetAtTime(
    ocean * storm * (0.22 + (0.45 + exposure * 0.31) * crash),
    t,
    0.28,
  )
  breakers.level.gain.setTargetAtTime(
    ocean * storm * (0.06 + 0.38 * crash),
    t,
    0.14,
  )
  breakers.filter.frequency.setTargetAtTime(360 + 592 * crash, t, 0.12)
  hiss.level.gain.setTargetAtTime(
    ocean *
      (pier?.foam ?? shore) *
      (0.016 + 0.124 * fizz + 0.069 * crash) *
      (1 - 0.85 * closedCabin),
    t,
    0.19,
  )
  hiss.filter.frequency.setTargetAtTime(1780 + 2210 * fizz, t, 0.2)
  tire.gain.setTargetAtTime(
    mix.airborne ? 0 : walking
      ? 0.12 * (1 - 0.78 * coffee) + (fair?.rolling || 0)
      : (0.22 + Math.min(0.63, Math.abs(speed) * 0.019)) *
          (1 - 0.73 * closedCabin) *
          (mix.gravel
            ? 1.32
            : 1 + 0.49 * (mix.rain || 0) * Math.min(1, Math.abs(speed) / 23)),
    t,
    0.13,
  )
  const {
    inside = false,
    model = 0,
    pass: outside = 0,
    pan: side = 0,
    bob = 0,
    slipping = false,
    load = false,
  } = mix
  const pass = outside * (1 - 0.82 * shelter)
  const v = Math.abs(speed),
    closed = inside && !walking
  // The pitch rises within each gear and drops on each upshift.
  const gear = Math.min(5, Math.floor(v / 10.28))
  const rev =
    model === 3
      ? 92 + v * 8.25
      : ([39, 31, 46][model] +
          Math.min(v, 9) * 4 +
          v * 1.65 +
          (v - gear * 10.28) * 4.6) *
        (1 + 0.009 * Math.sin(13 * t))
  const power = walking
    ? 0
    : model === 3
      ? Math.min(v / 14, 1) * (load ? 0.048 : 0.019)
      : (load ? 0.186 : 0.117) * (closed ? 0.83 : 1)
  engine.gain.setTargetAtTime(fair?.motor || power, t, 0.1)
  engine.osc.frequency.setTargetAtTime(fair?.motor ? 81 : rev, t, 0.073)
  harmonics.forEach((h, i) => {
    h.osc.frequency.setTargetAtTime(rev * [2.007, 3.018, 4.04][i], t, 0.071)
    h.gain.setTargetAtTime(
      power * [0.33, 0.21, 0.105][i] * (closed ? 0.53 : 1),
      t,
      0.135,
    )
  })
  wind.frequency.setTargetAtTime(
    walking ? (fair?.hz ?? 130) : 175 + v * (closed ? 8 : 14),
    t,
    0.2,
  )
  const scrub = walking ? 0 : (mix.scrub ?? (slipping ? 1 : 0))
  const rollingHz = (370 + 310 * pass) * (1 - 0.37 * coffee)
  roadFilter.frequency.setTargetAtTime(
    rollingHz + scrub * ((mix.gravel ? 880 : 1450) - rollingHz),
    t,
    0.083,
  )
  passBy.gain.setTargetAtTime(
    pass * pass * (closed ? 0.23 : 0.53) + scrub * (0.18 - 0.11 * closedCabin),
    t,
    0.054,
  )
  pan.pan.setTargetAtTime(side, t, 0.079)
  if (
    walking &&
    (mix.pace ?? 1) > 0.12 &&
    Math.floor(bob / Math.PI) !== lastStep
  ) {
    lastStep = Math.floor(bob / Math.PI)
    shoe.frequency.value = mix.wading
      ? 1820
      : mix.sand
        ? 980
        : mix.wood
          ? 822
          : lastStep % 2
            ? 440
            : 365
    if (mix.wood) {
      const plank = ctx.createOscillator(),
        level = ctx.createGain()
      plank.frequency.setValueAtTime(lastStep % 2 ? 192 : 175, t)
      plank.frequency.exponentialRampToValueAtTime(94, t + 0.081)
      level.gain.setValueAtTime(0.06, t)
      level.gain.exponentialRampToValueAtTime(0.0001, t + 0.135)
      plank.connect(level).connect(space.spot)
      plank.start(t)
      plank.stop(t + 0.15)
    }
    foot.gain.cancelScheduledValues(t)
    foot.gain.setValueAtTime(mix.wading ? 0.38 : mix.sand ? 0.206 : 0.29, t)
    if (mix.sand) {
      const grit = ctx.createBufferSource(),
        band = ctx.createBiquadFilter(),
        fade = ctx.createGain()
      grit.buffer = percussion
      band.type = 'bandpass'
      band.Q.value = 0.95
      band.frequency.setValueAtTime(mix.wading ? 3420 : 2670, t)
      band.frequency.exponentialRampToValueAtTime(
        mix.wading ? 750 : 1370,
        t + 0.18,
      )
      fade.gain.setValueAtTime(0.0001, t)
      fade.gain.linearRampToValueAtTime(mix.wading ? 0.27 : 0.128, t + 0.024)
      fade.gain.exponentialRampToValueAtTime(
        0.0001,
        t + (mix.wading ? 0.39 : 0.24),
      )
      grit.connect(band).connect(fade).connect(volume)
      grit.start(t, (lastStep * 0.417) % 2.4, 0.45)
    }
    foot.gain.exponentialRampToValueAtTime(0.0001, t + 0.16)
  }
  horn.gain.setTargetAtTime(honk ? 0.08 : 0, t, 0.013)
}

// Two original, procedurally arranged stations, scheduled on the audio clock.
let channel = 0,
  stationGain,
  level = 0.48,
  radioTimer,
  beat = 0,
  next = 0,
  output,
  shower
export function music(value, vol = level) {
  level = vol
  if (!value && !ctx) return
  if (value && !enabled) toggle()
  if (value) {
    ctx.resume()
    volume.gain.setTargetAtTime(0.43, ctx.currentTime, 0.04)
  }
  if (!stationGain) {
    stationGain = ctx.createGain()
    stationGain.connect(volume)
  }
  stationGain.gain.setTargetAtTime(value ? level : 0, ctx.currentTime, 0.08)
  if (value === channel) return
  channel = value
  clearInterval(radioTimer)
  if (output) {
    const old = output
    old.gain.setTargetAtTime(0, ctx.currentTime, 0.04)
    setTimeout(() => old.disconnect(), 440)
  }
  if (!channel) return
  output = ctx.createGain()
  output.connect(stationGain)
  const mix = output
  const delay = ctx.createDelay()
  delay.delayTime.value = channel === 1 ? 0.51 : 0.303
  const echo = ctx.createGain()
  echo.gain.value = 0.21
  delay.connect(echo).connect(mix)
  const step = 30 / (channel === 1 ? 82 : 118)
  beat = 0
  next = ctx.currentTime + 0.04
  function note(
    key,
    when,
    duration,
    amount,
    type = 'sine',
    p = 0,
    attack = 0.013,
  ) {
    const o = ctx.createOscillator(),
      g = ctx.createGain(),
      position = ctx.createStereoPanner()
    position.pan.value = p
    o.type = type
    o.frequency.value = 440 * 2 ** ((key - 69) / 12)
    g.gain.setValueAtTime(0, when)
    g.gain.linearRampToValueAtTime(amount, when + attack)
    g.gain.exponentialRampToValueAtTime(0.0001, when + duration)
    o.connect(g).connect(position).connect(mix)
    if (key >= 55) position.connect(delay)
    o.start(when)
    o.stop(when + duration + 0.01)
    return o
  }
  function sequence() {
    if (next < ctx.currentTime) next = ctx.currentTime + 0.02
    while (next < ctx.currentTime + 0.36) {
      const bar = Math.floor(beat / 8),
        j = beat % 8,
        driving = channel === 2
      const root = (
        driving ? [38, 34, 41, 36] : [36, 40, 33, 38, 36, 40, 33, 31]
      )[bar % (driving ? 4 : 8)]
      const minor = [33, 38, 40].includes(root),
        chord = [12, minor ? 15 : 16, 19, minor ? 22 : 23, 26]
      if (!j || j === 5) note(root, next, step * 5, 0.32, 'triangle')
      if (j === 0 || (!driving && j === 5))
        chord.forEach((k, i) =>
          note(
            root + k,
            next + i * 0.022,
            step * 12,
            0.108,
            'sine',
            i * 0.3 - 0.6,
            0.12,
          ),
        )
      const index = [2, 0, 3, 1, 4, 1, 3, 0][(beat + Math.floor(bar / 2)) % 8]
      if (driving || [0, 3, 5, 7].includes(j))
        note(
          root + chord[index] + 12,
          next,
          step * 2.4,
          0.115,
          driving ? 'triangle' : 'sine',
          0.4 * Math.sin(beat),
        )
      if (j % 4 === 0 || (driving && j % 2 === 0))
        note(41, next, 0.28, 0.38).frequency.exponentialRampToValueAtTime(
          38,
          next + 0.14,
        )
      if (j % 2 === 1 || j === 4) {
        const g = ctx.createGain(),
          s = ctx.createBufferSource()
        s.buffer = percussion
        const f = ctx.createBiquadFilter()
        f.type = 'highpass'
        f.frequency.value = j === 4 ? 2100 : 7600
        g.gain.setValueAtTime(j === 4 ? 0.1 : 0.043, next)
        g.gain.exponentialRampToValueAtTime(
          0.0001,
          next + (j === 4 ? 0.22 : 0.085),
        )
        s.connect(f).connect(g).connect(mix)
        s.start(next)
        s.stop(next + 0.23)
      }
      beat++
      next += step
    }
  }
  sequence()
  radioTimer = setInterval(sequence, 85)
}
let percussion

// Short mechanical cues keep the walk, charge and drive transitions audible.
export function cue(kind, weight = 1) {
  if (!ctx || !enabled) return
  const t = ctx.currentTime
  function voice(freq, to, delay, dur, amp, type = 'sine') {
    const a = ctx.createOscillator(),
      g = ctx.createGain(),
      s = t + delay
    a.type = type
    a.frequency.setValueAtTime(freq, s)
    a.frequency.exponentialRampToValueAtTime(to, s + dur * 0.68)
    g.gain.setValueAtTime(0.0001, s)
    g.gain.exponentialRampToValueAtTime(amp, s + 0.009)
    g.gain.exponentialRampToValueAtTime(0.0001, s + dur)
    a.connect(g).connect(space.spot)
    a.start(s)
    a.stop(s + dur + 0.02)
  }
  function brush(hz, to, delay, span, amp) {
    const a = ctx.createBufferSource(),
      filter = ctx.createBiquadFilter(),
      g = ctx.createGain(),
      at = t + delay
    a.buffer = percussion
    filter.type = 'bandpass'
    filter.Q.value = 1.3
    filter.frequency.setValueAtTime(hz, at)
    filter.frequency.exponentialRampToValueAtTime(to, at + span)
    g.gain.setValueAtTime(0.0001, at)
    g.gain.exponentialRampToValueAtTime(amp, at + 0.007)
    g.gain.exponentialRampToValueAtTime(0.0001, at + span)
    a.connect(filter).connect(g).connect(space.spot)
    a.start(at, Math.random() * 0.9)
    a.stop(at + span + 0.02)
  }
  if (kind === 'touchdown') {
    voice(122, 46, 0, .22, .39 * weight, 'triangle')
    brush(480, 91, 0, .19, .28 * weight)
    voice(86, 40, .058, .23, .22 * weight)
  } else if (kind === 'sea-lion') {
    for (const d of [0, 0.42]) {
      const f = d ? 138 : 158
      voice(f, f * 0.62, d, 0.39, 0.066 * weight, 'sawtooth')
      voice(f * 2.21, f * 1.42, d + 0.017, 0.29, 0.057 * weight, 'triangle')
      brush(912, 290, d, 0.29, 0.146 * weight)
    }
  } else if (kind === 'organ') {
    for (const [i, n] of [0, 4, 7, 12, 9, 7, 4, 2, 5, 9, 7, 2].entries()) {
      const f = 293.66 * 2 ** (n / 12)
      voice(f, f, i * 0.3, 0.39, 0.021 * weight, 'triangle')
      voice(f * 2, f * 1.995, i * 0.3, 0.32, 0.007 * weight)
      if (i % 3 === 0) voice(f / 2, f / 2, i * 0.3, 0.75, 0.028 * weight)
    }
  } else if (kind === 'prize') {
    voice(1338, 1335, 0, 0.42, 0.014 * weight)
    voice(2671, 2668, 0, 0.28, 0.005 * weight)
    voice(1752, 1749, 0.119, 0.53, 0.012 * weight)
  } else if (kind === 'bell') {
    for (const a of [0, 0.104]) {
      voice(1790, 1787, a, 0.73, 0.094)
      voice(2944, 2951, a, 0.36, 0.038)
    }
  } else if (kind === 'cast') {
    brush(1880, 700, 0, 0.33, 0.13)
    brush(3190, 530, 0.58, 0.3, 0.2)
  } else if (kind === 'tug') {
    for (const a of [0, 0.15]) {
      brush(3300, 825, a, 0.107, 0.24)
      voice(670, 148, a, 0.099, 0.1)
    }
  } else if (kind === 'shower') {
    brush(3600, 1600, 0.12, 3, 0.22)
    brush(1320, 780, 0.25, 2.9, 0.19)
    for (let i = 0; i < 32; i++)
      brush(2760 + (i % 7) * 240, 1020, 0.24 + i * 0.088, 0.101, 0.053)
  } else if (kind === 'shutter') {
    for (const delay of [0, 0.058]) {
      brush(4160, 910, delay, 0.076, 0.18)
      voice(660, 230, delay, 0.049, 0.048, 'triangle')
    }
  } else if (kind === 'pushOff') {
    brush(680, 2120, 0, 0.142, 0.14)
    brush(250, 90, 0.02, 0.103, 0.22)
  } else if (['land', 'landWood', 'landSand', 'splashDown'].includes(kind)) {
    const wet = kind === 'splashDown',
      sand = kind === 'landSand'
    for (const delay of [0, 0.048]) {
      brush(sand ? 280 : 178, 85, delay, 0.2, 0.54)
      brush(wet ? 2050 : sand ? 1360 : 1064, 430, delay + 0.012, 0.165, 0.13)
    }
    if (kind === 'landWood') voice(154, 102, 0.01, 0.21, 0.098)
    if (wet || sand)
      for (let i = 0; i < 14; i++)
        brush(
          1600 + Math.random() * 3100,
          wet ? 900 : 530,
          0.02 + i * 0.017,
          wet ? 0.26 : 0.093,
          wet ? 0.089 : 0.034,
        )
  } else if (kind === 'seal' || kind === 'twist') {
    for (let j = 0; j < 5; j++) brush(2840, 1578, j * 0.039, 0.073, 0.184)
    if (kind === 'seal') {
      voice(1256, 363, 0.118, 0.054, 0.116, 'triangle')
      brush(6840, 3510, 0.149, 0.183, 0.275)
    }
  } else if (kind === 'swallow') {
    brush(755, 299, 0.015, 0.242, 0.17)
    voice(374, 150, 0.024, 0.152, 0.082)
    voice(128, 247, 0.128, 0.114, 0.079)
  } else if (kind === 'rustle' || kind === 'crunch') {
    for (let j = 0; j < 8; j++)
      brush(
        2380 + j * 609,
        1785,
        j * (kind === 'rustle' ? 0.038 : 0.013),
        0.146,
        0.173,
      )
  } else if (kind === 'spark' || kind === 'tab') {
    brush(6358, 2372, 0, 0.073, 0.32)
    voice(1674, 405, 0.023, 0.061, 0.085, 'triangle')
    if (kind === 'spark') {
      brush(7904, 3780, 0.035, 0.258, 0.236)
      brush(827, 341, 0.043, 0.36, 0.211)
    }
  } else if (kind === 'arrive' || kind === 'bell' || kind === 'cups') {
    const hz = kind === 'bell' ? 1046 : kind === 'arrive' ? 1320 : 2138
    const level = kind === 'cups' ? 0.022 : 0.056
    voice(hz, hz, 0, 0.76, level)
    voice(hz * 2.39, hz * 2.38, 0, 0.32, level * 0.4)
    if (kind !== 'bell')
      voice(hz * 0.756, hz * 0.755, 0.137, 0.74, level * 0.86)
  } else if (kind === 'steam') {
    brush(3428, 5941, 0.02, 0.87, 0.095)
    brush(7104, 4209, 0.29, 1.04, 0.072)
    voice(175, 168, 0, 0.88, 0.034, 'triangle')
  } else if (
    ['food', 'water', 'coffee', 'meal', 'reach', 'rest', 'wrap'].includes(kind)
  ) {
    const liquid = ['coffee', 'water'].includes(kind)
    for (let j = 0; j < (kind === 'reach' ? 1 : 4); j++) {
      const node = ctx.createBufferSource(),
        g = ctx.createGain(),
        f = ctx.createBiquadFilter()
      node.buffer = percussion
      const at = t + 0.09 + j * (liquid ? 0.49 : 0.34)
      f.type = 'bandpass'
      f.frequency.value = liquid ? 590 : kind === 'rest' ? 220 : 3300
      g.gain.setValueAtTime(0.0001, at)
      g.gain.exponentialRampToValueAtTime(0.24, at + 0.021)
      g.gain.exponentialRampToValueAtTime(0.0001, at + 0.33)
      node.connect(f).connect(g).connect(space.spot)
      node.start(at, j * 0.23)
      node.stop(at + 0.4)
      if (liquid) voice(304 + j * 13, 155, 0.09 + j * 0.49, 0.147, 0.129)
    }
  } else if (kind === 'tick' || kind === 'tock') {
    voice(kind === 'tick' ? 1340 : 942, 383, 0, 0.045, 0.09, 'triangle')
    voice(446, 174, 0.002, 0.084, 0.108)
  } else if (kind === 'bump') {
    voice(188, 44, 0, 0.25, 0.63, 'triangle')
    voice(283, 98, 0.016, 0.19, 0.32, 'sawtooth')
  } else if (kind === 'glass') {
    voice(176, 151, 0.02, 0.82, 0.14, 'triangle')
    voice(287, 97, 0.75, 0.1, 0.15)
  } else if (kind === 'latch') {
    voice(562, 155, 0, 0.047, 0.28, 'triangle')
    voice(178, 92, 0.051, 0.11, 0.34)
  } else if (kind === 'door') {
    space.wash(t, 3820, 160, 0.131, 0.26, -0.38)
    space.wash(t + 0.098, 184, 62, 0.45, 0.41, -0.31)
    space.wash(t + 0.144, 2300, 1240, 0.09, 0.13, -0.35)
    voice(341, 85, 0, 0.087, 0.27, 'triangle')
    voice(121, 51, 0.12, 0.37, 0.73)
    voice(318, 167, 0.124, 0.18, 0.26, 'triangle')
  } else {
    const tones =
      kind === 'full'
        ? [554, 659, 831]
        : kind === 'plug'
          ? [415, 554]
          : [554, 415]
    tones.forEach((f, i) => voice(f, f, i * 0.113, 0.65, 0.147))
  }
}

export function captureAudio() {
  if (!ctx) init()
  ctx.resume()
  const bus = ctx.createMediaStreamDestination()
  volume.connect(bus)
  return {
    track: bus.stream.getAudioTracks()[0],
    release: () => volume.disconnect(bus),
  }
}
