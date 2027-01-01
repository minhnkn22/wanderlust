// Three stations that the browser plays itself, note by note. Nothing here is a recording.
// It grew out of the old version's src/sound.js: the same few chords, a plucked string, soft keys and a room.

const hertz = (key) => 440 * 2 ** ((key - 69) / 12)
// How far ahead notes are written down. A tab in the background gets a timer once a second, so more than that.
const AHEAD = 1.7

// Chords as MIDI keys: the bass first, then what the hand plays.
const stations = [
  {
    bpm: 74,
    chords: [
      [36, 55, 60, 64, 71],
      [45, 52, 60, 64, 67],
      [41, 53, 57, 60, 64],
      [43, 55, 59, 62, 64],
      [40, 52, 59, 62, 67],
      [45, 52, 57, 60, 64],
      [38, 50, 57, 60, 65],
      [43, 55, 59, 62, 69],
    ],
    tune: [72, 74, 76, 79, 81, 84],
    play(p, bar, beat, at, chord, chance) {
      // Thumb and three fingers, as a folk guitarist would.
      const finger = [0, 3, 2, 4, 1, 3, 2, 3][beat]
      p.pluck(chord[finger], at, finger ? 0.2 : 0.34, (finger - 2) * 0.16)
      if (beat === 0) chord.slice(1).forEach((key, i) => p.pad(key, at, p.step * 8.4, 0.02, i * 0.3 - 0.45))
      if (bar % 4 > 1 && [0, 3, 4, 6].includes(beat) && chance > 0.35) p.keys(this.tune[Math.floor(chance * 97) % 6], at, 1.7, 0.05, 0.2)
    },
  },
  {
    bpm: 102,
    chords: [
      [41, 57, 60, 64, 67],
      [43, 59, 62, 64, 67],
      [40, 55, 59, 62, 66],
      [45, 55, 60, 64, 67],
      [38, 57, 60, 64, 65],
      [43, 55, 59, 62, 65],
      [36, 55, 59, 64, 67],
      [36, 55, 58, 64, 67],
    ],
    tune: [76, 79, 81, 84, 83, 79],
    play(p, bar, beat, at, chord, chance) {
      if (beat % 4 === 0) p.kick(at)
      if (beat % 4 === 2) p.brush(at, 0.11, 1900, 0.16)
      p.brush(at, beat % 2 ? 0.045 : 0.022, 7600, 0.06)
      if ([0, 3, 6].includes(beat)) p.bass(beat === 6 ? chord[0] + 7 : chord[0], at, p.step * 1.7, 0.27)
      if ([1, 4, 7].includes(beat)) chord.slice(1).forEach((key, i) => p.keys(key, at + i * 0.008, 0.75, 0.042, i * 0.25 - 0.4))
      if (beat === 0) chord.slice(2).forEach((key, i) => p.pad(key + 12, at, p.step * 8.2, 0.009, i * 0.5 - 0.5))
      if (bar % 8 > 3 && chance > 0.5 && beat % 2 === 0) p.pluck(this.tune[Math.floor(chance * 89) % 6], at, 0.13, 0.35)
    },
  },
  {
    bpm: 58,
    chords: [
      [45, 60, 64, 67, 71],
      [41, 57, 60, 64, 69],
      [36, 55, 59, 64, 67],
      [40, 55, 59, 62, 66],
      [38, 57, 60, 65, 69],
      [41, 55, 57, 60, 64],
      [43, 57, 60, 62, 65],
      [43, 55, 59, 62, 65],
    ],
    tune: [76, 72, 79, 74, 71, 84],
    play(p, bar, beat, at, chord, chance) {
      if (beat === 0) {
        p.piano(chord[0], at, 6, 0.17, -0.2)
        chord.slice(1).forEach((key, i) => {
          p.piano(key, at + 0.03 + i * 0.045, 5, 0.075, i * 0.14 - 0.2)
          p.pad(key, at, p.step * 8.6, 0.014, i * 0.5 - 0.75)
        })
      }
      if ([3, 5, 6].includes(beat) && chance > 0.42) p.piano(this.tune[Math.floor(chance * 83) % 6], at + (chance - 0.5) * 0.03, 4, 0.085, 0.15)
      if (beat === 4) p.piano(chord[2], at, 3.5, 0.05, -0.1)
    },
  },
]

// The same numbers every time: a station sounds composed, and not thrown together.
function dice(seed) {
  let n = (seed * 2654435761) >>> 0
  n = Math.imul(n ^ (n >>> 15), 2246822519)
  n = Math.imul(n ^ (n >>> 13), 3266489917)
  return ((n ^ (n >>> 16)) >>> 0) / 4294967296
}

export function makeRadio() {
  let ctx, out, room, noise, timer, mix
  let level = 0.6
  const strings = new Map()

  function wake() {
    if (ctx) return ctx.resume()
    ctx = new AudioContext({ latencyHint: 'playback' })
    const soft = ctx.createDynamicsCompressor()
    soft.threshold.value = -16
    soft.ratio.value = 3
    out = ctx.createGain()
    out.gain.value = level
    out.connect(soft).connect(ctx.destination)
    // A room, made of noise that dies away and grows darker.
    const long = Math.floor(ctx.sampleRate * 1.9)
    const walls = ctx.createBuffer(2, long, ctx.sampleRate)
    for (const side of [0, 1]) {
      const into = walls.getChannelData(side)
      let last = 0
      for (let i = 0; i < long; i++) {
        const gone = i / long
        last += ((Math.random() * 2 - 1) * (1 - gone) ** 3 - last) * (0.55 - gone * 0.42)
        into[i] = last
      }
    }
    room = ctx.createConvolver()
    room.buffer = walls
    const wet = ctx.createGain()
    wet.gain.value = 0.32
    room.connect(wet).connect(out)
    noise = ctx.createBuffer(1, ctx.sampleRate / 4, ctx.sampleRate)
    const hiss = noise.getChannelData(0)
    for (let i = 0; i < hiss.length; i++) hiss[i] = Math.random() * 2 - 1
  }

  // A burst of noise that runs round and round and loses its edge: a plucked string (Karplus and Strong, 1983).
  function string(key) {
    if (strings.has(key)) return strings.get(key)
    const rate = 24000
    const buffer = ctx.createBuffer(1, rate * 2.2, rate)
    const into = buffer.getChannelData(0)
    const round = Math.round(rate / hertz(key) - 0.5)
    let before = 0
    for (let i = 0; i < round; i++) into[i] = before = before * 0.45 + (dice(key * 977 + i) * 2 - 1) * 0.55
    const keeps = 0.9975 - (key - 40) * 0.00008
    for (let i = round + 1; i < into.length; i++) into[i] = (into[i - round] + into[i - round - 1]) * 0.5 * keeps
    for (let i = 0, n = into.length, fade = rate * 0.3; i < fade; i++) into[n - 1 - i] *= i / fade
    strings.set(key, buffer)
    return buffer
  }

  function band() {
    const to = mix
    const place = (pan, wet = 0.5) => {
      const spot = ctx.createStereoPanner()
      spot.pan.value = pan
      spot.connect(to.dry)
      if (wet) {
        const send = ctx.createGain()
        send.gain.value = wet
        spot.connect(send).connect(to.wet)
      }
      return spot
    }
    const tone = (key, at, long, loud, pan, { type = 'sine', attack = 0.01, detune = 0, wet = 0.5 } = {}) => {
      const wave = ctx.createOscillator()
      const gain = ctx.createGain()
      wave.type = type
      wave.frequency.value = hertz(key)
      wave.detune.value = detune
      gain.gain.setValueAtTime(0, at)
      gain.gain.linearRampToValueAtTime(loud, at + attack)
      gain.gain.exponentialRampToValueAtTime(0.0001, at + long)
      wave.connect(gain).connect(place(pan, wet))
      wave.start(at)
      wave.stop(at + long + 0.02)
      return wave
    }
    const burst = (at, long, loud, from, pan) => {
      const hiss = ctx.createBufferSource()
      hiss.buffer = noise
      const high = ctx.createBiquadFilter()
      high.type = 'highpass'
      high.frequency.value = from
      const gain = ctx.createGain()
      gain.gain.setValueAtTime(loud, at)
      gain.gain.exponentialRampToValueAtTime(0.0001, at + long)
      hiss.connect(high).connect(gain).connect(place(pan, 0.15))
      hiss.start(at)
      hiss.stop(at + long + 0.02)
    }
    return {
      pluck(key, at, loud, pan) {
        const wood = ctx.createBufferSource()
        wood.buffer = string(key)
        const gain = ctx.createGain()
        gain.gain.value = loud
        wood.connect(gain).connect(place(pan, 0.4))
        wood.start(at)
      },
      pad(key, at, long, loud, pan) {
        for (const detune of [-5, 6]) tone(key, at, long, loud, pan, { type: 'triangle', attack: long * 0.3, detune, wet: 0.9 })
      },
      // Three partials, the upper ones gone first, as in a bell that is struck softly.
      keys(key, at, long, loud, pan) {
        tone(key, at, long, loud, pan)
        tone(key + 12, at, long * 0.5, loud * 0.28, pan)
        tone(key + 24, at, long * 0.16, loud * 0.16, pan)
      },
      piano(key, at, long, loud, pan) {
        for (const [up, much, part] of [[0, 1, 1], [12, 0.42, 0.7], [19.02, 0.17, 0.45], [24, 0.1, 0.33], [27.86, 0.05, 0.2]]) {
          tone(key + up, at, long * part, loud * much, pan, { attack: 0.006, detune: up ? 2 : 0 })
        }
        burst(at, 0.025, loud * 0.1, 1500, pan)
      },
      bass: (key, at, long, loud) => tone(key, at, long, loud, 0, { type: 'triangle', attack: 0.014, wet: 0 }),
      kick(at) {
        const drum = tone(45, at, 0.3, 0.34, 0, { attack: 0.003, wet: 0 })
        drum.frequency.setValueAtTime(118, at)
        drum.frequency.exponentialRampToValueAtTime(46, at + 0.12)
      },
      brush: (at, loud, from, long) => burst(at, long, loud, from, 0.15),
    }
  }

  function hush() {
    clearInterval(timer)
    const old = mix
    mix = null
    if (!old) return
    old.dry.gain.setTargetAtTime(0, ctx.currentTime, 0.12)
    old.wet.gain.setTargetAtTime(0, ctx.currentTime, 0.12)
    setTimeout(() => {
      old.dry.disconnect()
      old.wet.disconnect()
    }, 2200)
  }

  return {
    get running() {
      return !!mix
    },
    play(which) {
      wake()
      hush()
      const station = stations[which]
      mix = { dry: ctx.createGain(), wet: ctx.createGain() }
      mix.dry.connect(out)
      mix.wet.connect(room)
      const players = band()
      players.step = 30 / station.bpm
      let next = ctx.currentTime + 0.08
      let count = 0
      const write = () => {
        // After a sleep of the whole machine: go on from now, and do not play what was missed.
        if (next < ctx.currentTime) next = ctx.currentTime + 0.05
        while (next < ctx.currentTime + AHEAD) {
          const bar = Math.floor(count / 8)
          station.play(players, bar, count % 8, next, station.chords[bar % 8], dice(which * 100003 + count))
          count++
          next += players.step
        }
      }
      write()
      timer = setInterval(write, 300)
    },
    stop() {
      hush()
      // Nothing is worked out while nothing plays.
      setTimeout(() => !mix && ctx?.suspend(), 2400)
    },
    volume(value) {
      level = value
      out?.gain.setTargetAtTime(value, ctx.currentTime, 0.04)
    },
  }
}
