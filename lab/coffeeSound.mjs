import assert from 'node:assert/strict'
import { coffeeSound } from '../src/coffeeSound.js'
const buffers = [],
  sources = []
const mix = {
  value: 0,
  setTargetAtTime(v) {
    this.value = v
  },
}
const pan = { ...mix }
const tick = coffeeSound(
  {
    createGain: () => ({ gain: mix, connect() {} }),
    createStereoPanner: () => ({ pan, connect() {} }),
    createBuffer(ch, length, rate) {
      const channels = Array.from(
        { length: ch },
        () => new Float32Array(length),
      )
      buffers.push(...channels)
      return {
        length,
        duration: length / rate,
        getChannelData: (i) => channels[i],
      }
    },
    createBufferSource: () => ({
      playbackRate: {},
      connect() {},
      start() {
        sources.push(this)
      },
      stop() {
        this.stopped = true
      },
    }),
  },
  {},
)
tick(0, 0, 0, true)
assert.equal(buffers.length, 0)
for (let i = 0; i < 16; i++) tick(i / 30, 0.35, -0.5, true)
assert(pan.value < 0 && tick(1, 0.51, 0.6, true))
assert(pan.value > 0 && !tick(2, 0.46, 0.6, true) && !tick(3, 0.52, 0.6, true))
for (let i = 4; i < 50; i++) tick(i, 1, 0, true)
assert(mix.value === 1 && sources.length >= 5)
tick(50, 0, 0, true)
assert(sources[0].stopped && mix.value === 0)
assert(tick(51, 0.55, -0.5, true))
tick(52, 1, 0, false)
assert(mix.value === 0 && sources.at(-1).stopped)
assert.equal(
  buffers.reduce((s, c) => s + c.byteLength, 0),
  1047840,
)
for (const samples of buffers) {
  const peak = samples.reduce((p, v) => Math.max(p, Math.abs(v)), 0)
  assert(peak > 0.005 && peak < 0.1)
}
console.log('Coffeehouse sound, pan, threshold, gain and sample cache passed')
