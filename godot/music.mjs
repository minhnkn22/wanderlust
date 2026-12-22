// Run just the two original stations from sound.js on a deterministic clock.
// Record the Web Audio operations used by music(), without starting the DOM.
import assert from 'node:assert/strict'
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import { runInNewContext } from 'node:vm'

const source = readFileSync(new URL('../src/sound.js', import.meta.url), 'utf8')
const stations = source.match(/let channel = 0,[\s\S]*?\nlet percussion\b/)
assert(stations, 'Check station boundaries in sound.js')
const rate = 44100
const frames = (seconds) => Math.round(seconds * rate)
const tau = Math.PI * 2

export function score(track) {
  const voices = []
  let tick, interval
  function node(fields) {
    return {
      ...fields,
      connect(target) {
        ;(this.outputs ??= []).push(target)
        return target
      },
    }
  }
  function param(value = 0) {
    return {
      value,
      setValueAtTime(v, t) {
        this.value = v
        this.start = t
      },
      linearRampToValueAtTime(v, t) {
        this.value = v
        this.start = t
      },
      exponentialRampToValueAtTime(v, t) {
        this.start ??= ctx.currentTime
        this.end = t
        this.to = v
      },
      setTargetAtTime() {}, // Output/station volume lives on the native player.
    }
  }
  function voice(type) {
    return node({
      type,
      frequency: param(),
      start(t) {
        this.when = t
        voices.push(this)
      },
      stop(t) {
        this.stopTime = t
      },
    })
  }
  const ctx = {
    currentTime: 0,
    resume() {},
    createGain: () => node({ gain: param() }),
    createDelay: () => node({ delayTime: param() }),
    createStereoPanner: () => node({ pan: param() }),
    createOscillator: () => voice('sine'),
    createBufferSource: () => voice('noise'),
    createBiquadFilter: () => node({ frequency: param() }),
  }
  runInNewContext(
    stations[0].replace('export function music', 'function music') +
      '\nmusic(track)',
    {
      ctx,
      track,
      enabled: true,
      volume: ctx.createGain(),
      clearInterval() {},
      setInterval(fn, ms) {
        tick = fn
        interval = ms / 1000
      },
    },
  )
  // The melody's half-bar-pair rotation takes 16 bars to repeat.
  function advance() {
    ctx.currentTime += interval
    tick()
  }
  advance()
  const step = voices.find((v) => v.type === 'noise').when - voices[0].when
  const period = 128 * step
  for (let t = interval; t < period; t += interval) advance()
  const hits = voices.filter((v) => v.type === 'noise')
  assert.equal(hits.filter((hit) => hit.when < period).length, 80)
  return { voices: voices.filter((v) => v.when < period), step, period }
}

// Both high-pass hits start at offset zero in the same white-noise buffer.
// Web Audio's default high-pass resonance is 1 dB.
function percussion(hz, length) {
  const w = (tau * hz) / rate
  const c = Math.cos(w)
  const alpha = Math.sin(w) / (2 * 10 ** (1 / 20))
  const b = (1 + c) / 2
  let state = 4517,
    x1 = 0,
    x2 = 0,
    y1 = 0,
    y2 = 0
  return Float32Array.from({ length }, () => {
    state = (Math.imul(state, 1664525) + 1013904223) >>> 0
    const x = state / 2147483648 - 1
    const y =
      (b * (x - 2 * x1 + x2) + 2 * c * y1 - (1 - alpha) * y2) / (1 + alpha)
    x2 = x1
    x1 = x
    y2 = y1
    y1 = y
    return y
  })
}

function render(v, mix) {
  const noise = v.type === 'noise'
  const [first] = v.outputs
  const gain = noise ? first.outputs[0].gain : first.gain
  const panner = noise ? null : first.outputs[0]
  const delay = panner?.outputs[1]
  const repeat = delay ? frames(delay.delayTime.value) : 0
  const echo = delay?.outputs[0].gain.value
  const angle = (((panner?.pan.value ?? 0) + 1) * tau) / 8
  const left = noise ? 1 : Math.cos(angle)
  const right = noise ? 1 : Math.sin(angle)
  const length = frames(v.stopTime - v.when)
  const samples = noise && percussion(first.frequency.value, length)
  const offset = frames(v.when)
  assert(
    offset + length + repeat <= mix.length / 2,
    'Extend music intro for longer tails',
  )
  const attack = gain.start - v.when
  const decay = Math.log(gain.to / gain.value) / (gain.end - gain.start)
  const f = v.frequency
  // With no preceding automation event, the kick frequency ramp starts
  // when the scheduler queued the oscillator, before its audible onset.
  const sweep = f.to && Math.log(f.to / f.value) / (f.end - f.start)
  assert(['noise', 'triangle', 'sine'].includes(v.type))
  for (let i = 0; i < length; ++i) {
    const t = i / rate
    const amp =
      t < attack
        ? (gain.value * t) / attack
        : Math.max(gain.to, gain.value * Math.exp((t - attack) * decay))
    let cycles = f.value * t
    if (sweep) {
      const ramp = Math.min(t, f.end - v.when)
      const hz = f.value * Math.exp((v.when - f.start) * sweep)
      cycles = (hz * Math.expm1(sweep * ramp)) / sweep + f.to * (t - ramp)
    }
    const wave = noise
      ? samples[i]
      : v.type === 'sine'
        ? Math.sin(tau * cycles)
        : 1 - 4 * Math.abs(((cycles + 0.25) % 1) - 0.5)
    const k = 2 * (offset + i)
    mix[k] += left * amp * wave
    mix[k + 1] += right * amp * wave
    if (repeat) {
      mix[k + 2 * repeat] += left * amp * wave * echo
      mix[k + 2 * repeat + 1] += right * amp * wave * echo
    }
  }
}

function bake(track, out) {
  const { voices, step, period } = score(track)
  const cycle = frames(period)
  // Play the opening once, then loop after all previous chord and delay
  // tails have died away. Keep the 40 ms pickup only on first play.
  const intro = frames(16 * step)
  const mix = new Float32Array(2 * (cycle + intro))
  for (const voice of voices) render(voice, mix)
  for (let i = 0; i < 2 * intro; ++i) mix[2 * cycle + i] += mix[i]
  const data = Buffer.alloc(12 + mix.length * 2)
  data.write('MUS1')
  data.writeUInt32LE(rate, 4)
  data.writeUInt32LE(intro, 8)
  let peak = 0
  for (let i = 0; i < mix.length; ++i) {
    peak = Math.max(peak, Math.abs(mix[i]))
    data.writeInt16LE(Math.round(mix[i] * 32767), 12 + 2 * i)
  }
  writeFileSync(join(out, 'music' + track + '.bin'), data)
  console.log({
    track,
    step,
    cycle,
    intro,
    voices: voices.length,
    peak,
    bytes: data.length,
  })
}

if (import.meta.main) {
  const out = process.argv[2]
  if (!out) throw Error('Usage: node godot/music.mjs <project>/data')
  mkdirSync(out, { recursive: true })
  for (const track of [1, 2]) bake(track, out)
}
