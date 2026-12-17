// One shared coffee bar, whichever doorway the listener is near. All the
// source material is synthesized once, in small buffers, on first approach.
import { rand, tau } from './geometry.js'

const rate = 12000
const clamp = (v, lo = 0, hi = 1) => Math.max(lo, Math.min(hi, v))
const pad = (ctx, seconds, channels = 1) =>
  ctx.createBuffer(channels, Math.round(seconds * rate), rate)

// Pulses at speech pitch excite two short resonances. Overlap several
// irregular phrases, without words or a recording of any real speaker.
function* crowd(ctx, r) {
  const b = pad(ctx, 8.7, 2)
  const left = b.getChannelData(0),
    right = b.getChannelData(1)
  for (let voice = 0; voice < 8; voice++) {
    const base = 102 + voice * 14,
      pan = 0.14 + 0.72 * r()
    let phase = r(),
      pos = Math.floor(r() * b.length)
    for (let t = 0; t < b.length;) {
      const n = Math.floor(rate * (0.106 + 0.148 * r()))
      const amp = 0.009 + 0.018 * r()
      const hz = base * (0.83 + 0.34 * r()),
        slope = (r() - 0.6) * 0.29
      const a = 1.9 * Math.cos(((320 + 410 * r()) * tau) / rate)
      const c = 1.84 * Math.cos(((830 + 1100 * r()) * tau) / rate)
      let x = 0,
        y = 0,
        u = 0,
        v = 0
      for (let i = 0; i < n; i++) {
        phase += (hz * (1 + (slope * i) / n)) / rate
        const pulse = (phase >= 1 ? 1 : 0) + (r() - 0.5) * 0.14
        if (phase >= 1) phase--
        const first = a * x - 0.9025 * y + pulse,
          second = c * u - 0.8464 * v + pulse
        // Differentiate to suppress DC and smooth both ends of each syllable.
        const value =
          (first - x + 0.44 * (second - u)) *
          amp *
          Math.min(1, i / 140, (n - 1 - i) / 380)
        left[pos] += value * (1 - pan)
        right[pos] += value * pan
        y = x
        x = first
        v = u
        u = second
        pos = (pos + 1) % b.length
      }
      const pause = Math.floor(
        rate * (r() < 0.27 ? 0.16 + 0.6 * r() : r() * 0.054),
      )
      pos = (pos + pause) % b.length
      t += n + pause
    }
    yield
  }
  return b
}

function ceramic(ctx) {
  const b = pad(ctx, 0.53),
    out = b.getChannelData(0)
  for (const [delay, hz, amp] of [
    [0, 1660, 0.039],
    [0.009, 3370, 0.015],
    [0.156, 1930, 0.018],
    [0.214, 2830, 0.009],
  ]) {
    const offset = Math.floor(delay * rate)
    for (let i = 0; i < rate * 0.31; i++) {
      const t = i / rate
      out[i + offset] +=
        Math.sin(tau * hz * t) * Math.min(1, i / 12) * Math.exp(-t * 24) * amp
    }
  }
  return b
}

// The burr motor spins down as a dose finishes. The steam wand opens in
// two short stages. Both sounds share the same pan and room reflections.
function machine(ctx, r, steam) {
  const b = pad(ctx, steam ? 1.64 : 2.26),
    out = b.getChannelData(0)
  let phase = 0,
    slow = 0,
    fast = 0
  for (let i = 0; i < out.length; i++) {
    const t = i / rate
    const start = clamp(t / 0.085),
      stop = clamp((out.length - i) / (0.31 * rate))
    const noise = r() - 0.5
    slow += 0.13 * (noise - slow)
    fast += 0.55 * (noise - fast)
    phase += (tau * (85 + start * stop * 89 + 4 * Math.sin(23 * t))) / rate
    const motor = Math.sin(phase) + 0.33 * Math.sin(phase * 3)
    const signal = steam
      ? 0.061 * (noise - fast) * (t > 0.2 && t < 0.31 ? 0.25 : 1)
      : (0.012 * motor + 0.034 * (fast - slow) + 0.055 * slow) *
        (0.86 + 0.14 * Math.sin(74 * t))
    out[i] = start * stop * signal
  }
  return b
}

export function coffeeSound(ctx, bus) {
  const random = rand(5023)
  let ambience,
    groups,
    level,
    pan,
    bed,
    next,
    step = 0,
    inside = false
  // Keep the one-time synthesis off the critical path of a single game
  // frame. Each call makes at most one voice or one utensil sound.
  function* prepare() {
    ambience = yield* crowd(ctx, random)
    const cups = ceramic(ctx)
    yield
    const burrs = machine(ctx, random, false)
    yield
    groups = [cups, burrs, cups, machine(ctx, random, true)]
    level = ctx.createGain()
    level.gain.value = 0
    level.connect(bus)
    pan = ctx.createStereoPanner()
    pan.connect(level)
  }
  const buffers = prepare()
  return (time, amount, direction, active, crowdGain = 0) => {
    const enter = !inside && amount >= 0.5
    if (enter) inside = true
    else if (amount < 0.36) inside = false
    // The public promenade borrows just the conversations. Keep machinery
    // and the entrance chime exclusive to an actual coffeehouse.
    const volume = active ? Math.max(amount ** 1.5, crowdGain) : 0
    if (!volume) {
      if (bed) {
        level.gain.setTargetAtTime(0, time, 0.048)
        bed.stop(time + 0.32)
        bed = null
      }
      return false
    }
    if (!level && !buffers.next().done) return enter
    if (!bed) {
      bed = ctx.createBufferSource()
      bed.buffer = ambience
      bed.loop = true
      bed.connect(level)
      bed.start(time, time % ambience.duration)
      next = time + 1.1 + random()
    }
    level.gain.setTargetAtTime(volume, time, 0.17)
    if (!amount) return false
    pan.pan.setTargetAtTime(0.74 * clamp(direction || 0, -1, 1), time, 0.12)
    if (time >= next) {
      const source = ctx.createBufferSource()
      source.buffer = groups[step++ % groups.length]
      source.playbackRate.value = 0.91 + 0.17 * random()
      source.connect(pan)
      source.start(time)
      next = time + 3.1 + random() * 5.3
    }
    return enter
  }
}
