// Near-field detail. Keep the radio and UI out of the early reflections.
// Distances (metres) are extra paths from floor, walls and ceiling.
export function acoustics(ctx, master, noise) {
  const gain = () => {
    const g = ctx.createGain()
    g.gain.value = 0
    return g
  }
  const spot = ctx.createGain(),
    room = gain(),
    cabin = gain()
  spot.connect(master)
  for (const [bus, paths] of [
    [room, [3.4, 5.8, 8.9, 13.6, 19.4, 26.8, 42.7, 61.3]],
    [cabin, [0.83, 1.16, 2.4, 3.6]],
  ]) {
    spot.connect(bus)
    paths.forEach((path, i) => {
      const delay = ctx.createDelay(0.2),
        bounce = ctx.createBiquadFilter(),
        level = gain(),
        pan = ctx.createStereoPanner()
      delay.delayTime.value = path / 343
      level.gain.value = (bus === room ? 0.27 : 0.14) * Math.pow(0.72, i)
      pan.pan.value = (i % 2 ? 0.83 : -0.69) / (1 + i * 0.09)
      bounce.frequency.value = 6500 / (1 + path * 0.17)
      bus
        .connect(delay)
        .connect(bounce)
        .connect(level)
        .connect(pan)
        .connect(master)
    })
  }
  function wash(at, hz, end, span, amp, side, attack = 0.007) {
    const source = ctx.createBufferSource(),
      band = ctx.createBiquadFilter(),
      level = gain(),
      pan = ctx.createStereoPanner()
    source.buffer = noise
    source.loop = true
    band.type = 'bandpass'
    band.Q.value = 0.87
    band.frequency.setValueAtTime(hz, at)
    band.frequency.exponentialRampToValueAtTime(end, at + span)
    level.gain.setValueAtTime(0.00001, at)
    level.gain.linearRampToValueAtTime(amp, at + attack)
    level.gain.exponentialRampToValueAtTime(0.00001, at + span)
    pan.pan.value = side
    source.connect(band).connect(level).connect(pan).connect(spot)
    source.start(at, Math.random() * 2.9)
    source.stop(at + span + 0.01)
  }
  const treads = ctx.createBufferSource(),
    spray = ctx.createBiquadFilter(),
    pass = gain(),
    pan = ctx.createStereoPanner()
  treads.buffer = noise
  treads.loop = true
  treads.playbackRate.value = 0.93
  spray.type = 'bandpass'
  spray.Q.value = 0.7
  treads.connect(spray).connect(pass).connect(pan).connect(master)
  treads.start(0, 1.28)
  let step,
    breath = 0,
    next = 0
  let pilingAt = 0,
    grindAt = 0,
    wareAt = 0,
    flockAt = 0,
    lapAt = 0,
    songAt = 0,
    rustleAt = 0
  function tick(t, m, walking, closed) {
    for (const { side, end, weight } of m.impacts || []) {
      const when = t + (end > 0 ? 0.016 : 0)
      wash(when, 232, 67, 0.138, 0.52 * weight, side * 0.52, 0.003)
      wash(
        when,
        2180,
        587,
        0.059,
        0.11 * weight * (1 - 0.75 * closed),
        side * 0.68,
        0.002,
      )
    }
    if (m.deck && t > pilingAt) {
      pilingAt = t + 4.8 + Math.random() * 3.7
      const side = Math.sin(t * 0.42) * 0.76
      // A low thump at a piling followed by water draining through the braces.
      wash(t, 130, 62, 0.82, 0.24, side, 0.09)
      wash(t + 0.14, 640, 2200, 2.6, 0.09, side, 0.44)
      wash(t + 0.36, 238, 169, 0.48, 0.049, -side, 0.07)
    }
    if (m.cafe) {
      if (t > grindAt) {
        grindAt = t + 18 + Math.random() * 17
        const power = m.room ? 0.088 : 0.043
        wash(t, 118, 289, 2.6, power, -0.57, 0.17)
        wash(t, 885, 1240, 2.1, power * 0.41, -0.54, 0.22)
        wash(t + 2.17, 210, 90, 0.14, power, -0.55)
      }
      if (t > wareAt) {
        wareAt = t + 5 + 7 * Math.random()
        const side = Math.random() * 1.6 - 0.8
        for (const [offset, freq, amp] of [
          [0, 1560, 0.014],
          [0.021, 3620, 0.006],
          [0.187, 1860, 0.009],
          [0.286, 2580, 0.006],
        ]) {
          const strike = ctx.createOscillator(),
            ring = gain(),
            pan = ctx.createStereoPanner()
          const at = t + offset
          strike.frequency.value = freq * (1 + 0.15 * side)
          ring.gain.setValueAtTime(0.00001, at)
          ring.gain.exponentialRampToValueAtTime(amp, at + 0.003)
          ring.gain.exponentialRampToValueAtTime(0.00001, at + 0.23)
          pan.pan.value = side
          strike.connect(ring).connect(pan).connect(spot)
          strike.start(at)
          strike.stop(at + 0.24)
        }
      }
    }
    // Wind through the street trees and an answering morning phrase.
    if (m.inland) {
      const outdoors =
        (1 - 0.88 * closed) * (m.room ? 0.17 : 1) * (1 - 0.73 * (m.rain || 0))
      if (t > rustleAt) {
        rustleAt = t + 3 + Math.random() * 4
        wash(
          t,
          780,
          1760,
          5.4,
          0.027 * outdoors,
          0.65 - Math.random() * 1.3,
          1.9,
        )
      }
      if (m.hour >= 5.7 && m.hour < 11.5 && t > songAt) {
        songAt = t + 6 + Math.random() * 12
        const base = 2030 + Math.random() * 740,
          side = Math.random() * 1.6 - 0.8
        for (const [delay, start, peak, end, level] of [
          [0, 1, 1.39, 0.86, 0.019],
          [0.163, 0.91, 1.14, 0.81, 0.012],
          [0.3, 1.24, 1.38, 1.1, 0.009],
          [1.33, 0.72, 0.92, 0.61, 0.007],
          [1.47, 0.64, 0.93, 0.72, 0.006],
        ]) {
          const at = t + delay,
            tone = ctx.createOscillator(),
            envelope = gain(),
            pan = ctx.createStereoPanner()
          pan.pan.value = delay < 1 ? side : -side
          tone.frequency.setValueAtTime(base * start, at)
          tone.frequency.exponentialRampToValueAtTime(base * peak, at + 0.043)
          tone.frequency.exponentialRampToValueAtTime(base * end, at + 0.105)
          envelope.gain.setValueAtTime(0.00001, at)
          envelope.gain.linearRampToValueAtTime(outdoors * level, at + 0.025)
          envelope.gain.exponentialRampToValueAtTime(0.00001, at + 0.123)
          tone.connect(envelope).connect(pan).connect(spot)
          tone.start(at)
          tone.stop(at + 0.13)
        }
      }
    }
    // Water sucking back between the planks, then a brighter slap against
    // the wall. Only the inlet recipes supply a level for this close layer.
    const lap = m.surf?.lapping
    if (lap > 0 && m.surf.fizz > 0.62 && !m.room && t > lapAt) {
      lapAt = t + 2.5 + 1.14 * m.surf.crash
      const amp = lap * (1 - 0.86 * closed)
      const side = (m.seaPan || 0) * 0.77
      wash(t, 660, 238, 0.43, 0.052 * amp, side, 0.064)
      wash(t + 0.38, 740, 2050, 0.95, 0.036 * amp, side, 0.19)
    }
    // Distant shore calls follow the seaward side as the camera turns.
    const calls = m.surf?.calls
    const flock =
      calls == null
        ? walking && (m.sand || m.deck)
          ? 1
          : 0
        : m.hour > 5.5 && m.hour < 19.8
          ? calls * (1 - 0.91 * closed)
          : 0
    if (flock > 0 && !m.room && t > flockAt) {
      flockAt = t + 16 + Math.random() * 25
      const pitch = 830 + Math.random() * 170
      for (let i = 0; i < 3; i++) {
        const at = t + 0.32 * i
        const note = ctx.createOscillator(),
          level = gain(),
          pan = ctx.createStereoPanner()
        const hz = pitch * (1 - 0.053 * i)
        note.type = 'triangle'
        note.frequency.setValueAtTime(hz * 0.74, at)
        note.frequency.exponentialRampToValueAtTime(hz * 1.12, at + 0.055)
        note.frequency.exponentialRampToValueAtTime(hz * 0.67, at + 0.23)
        level.gain.setValueAtTime(0.00001, at)
        level.gain.linearRampToValueAtTime(
          (0.016 * flock) / (i + 1),
          at + 0.063,
        )
        level.gain.exponentialRampToValueAtTime(0.00001, at + 0.27)
        pan.pan.value = (m.seaPan || 0) * 0.8 - i * 0.07
        note.connect(level).connect(pan).connect(spot)
        note.start(at)
        note.stop(at + 0.28)
      }
    }
    room.gain.setTargetAtTime(m.room ? 1 : 0, t, 0.065)
    cabin.gain.setTargetAtTime(closed, t, 0.042)
    const near = Math.min(1, m.pass || 0),
      cover = (1 - 0.9 * closed) * (m.room ? 0.085 : 1)
    spray.frequency.setTargetAtTime(
      (1300 + 2650 * near) * (1 - 0.69 * closed),
      t,
      0.063,
    )
    pass.gain.setTargetAtTime(
      near ** 2 * (0.085 + 0.133 * (m.rain || 0)) * cover,
      t,
      0.05,
    )
    pan.pan.setTargetAtTime(m.pan || 0, t, 0.035)
    const half = Math.floor((m.bob || 0) / Math.PI),
      pace = m.pace || 0,
      run = m.run || 0
    if (walking && pace > 0.12 && step !== undefined && half !== step) {
      const side = half % 2 ? -0.26 : 0.26
      const amp =
        Math.min(1, pace * 0.83) * (0.86 + Math.random() * 0.19 + 0.33 * run)
      const freq = m.wood ? 242 : m.sand ? 453 : m.gravel ? 861 : 352
      wash(t, freq, 105, 0.16, 0.255 * amp, side)
      wash(t + 0.025, 2850, 1020, 0.121, 0.054 * amp, side)
      // Offload the ball of the foot, then brush the fabric on the backswing.
      const release = t + 0.23 - 0.13 * run
      wash(
        release,
        m.wading ? 4800 : m.sand ? 2250 : 1400,
        830,
        0.236,
        0.089 * amp,
        side,
        0.032,
      )
      wash(t + 0.07, 2340, 4090, 0.27, 0.034 * amp, -side, 0.066)
      if (m.gravel || m.sand)
        for (let i = 0; i < 6; i++)
          wash(
            release + Math.random() * 0.092,
            1500 + 3150 * Math.random(),
            980,
            0.039,
            0.041 * amp,
            side,
          )
    }
    step = walking ? half : undefined
    if (walking && run > 0.55) breath = run
    if (breath > 0.03 && t > next) {
      wash(t, 610, 1010, 0.72, 0.065 * breath, 0, 0.17)
      wash(t + 0.47, 1250, 621, 0.93, 0.101 * breath, 0, 0.19)
      next = t + 1.58
      breath *= 0.51
    }
  }
  return { tick, spot, wash }
}
