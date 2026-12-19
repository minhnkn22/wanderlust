// Compare staged stereo PCM to the actual JS scheduler. The left-minus-right
// channel isolates panned melodies and chords, cancelling kick, bass and noise.
import { readFileSync } from 'node:fs'
import { join } from 'node:path'
import assert from 'node:assert/strict'
import { score } from '../music.mjs'

for (const track of [1, 2]) {
  const { voices, period } = score(track)
  const data = readFileSync(join(process.argv[2], 'music' + track + '.bin'))
  const rate = data.readUInt32LE(4)
  const frames = (t) => Math.round(t * rate)
  const left = (i) => data.readInt16LE(12 + 4 * i) / 32767
  const right = (i) => data.readInt16LE(14 + 4 * i) / 32767
  const intro = data.readUInt32LE(8)
  // Tails must be gone well before the native loop reconnects to the opening.
  const loopEnd = intro + frames(period)
  assert.equal(12 + 4 * loopEnd, data.length)
  assert.deepEqual(
    data.subarray(-4096),
    data.subarray(12 + 4 * intro - 4096, 12 + 4 * intro),
  )
  const hits = voices.filter((v) => v.type === 'noise')
  let maxHitError = 0
  for (const hit of hits) {
    const index = frames(hit.when)
    let i = index - 16
    while (
      i < index + 16 &&
      Math.abs(left(i) - 2 * left(i - 1) + left(i - 2)) < 0.014
    )
      ++i
    maxHitError = Math.max(maxHitError, Math.abs(i - index))
  }
  assert(maxHitError < 8, 'high-pass percussion onsets')
  const tones = []
  for (const v of voices) {
    if (v.type === 'noise') continue
    const {
      gain,
      outputs: [pan],
    } = v.outputs[0]
    const balance = -Math.SQRT2 * Math.sin((pan.pan.value * Math.PI) / 4)
    const signal = (i) => {
      const t = i / rate
      if (i < 0 || i >= frames(v.stopTime - v.when)) return 0
      const attack = gain.start - v.when
      const decay = Math.min(1, (t - attack) / (gain.end - gain.start))
      const envelope = t < attack ? t / attack : (gain.to / gain.value) ** decay
      const sine = Math.sin(2 * Math.PI * v.frequency.value * t)
      const wave =
        v.type === 'triangle' ? (Math.asin(sine) * 2) / Math.PI : sine
      return wave * balance * envelope * gain.value
    }
    const start = frames(v.when)
    tones.push((i) => signal(i - start))
    const delay = pan.outputs[1]
    if (delay)
      tones.push(
        (i) =>
          signal(i - start - frames(delay.delayTime.value)) *
          delay.outputs[0].gain.value,
      )
  }
  let worst = 0
  for (let i = 0; i < frames(period); i += 251) {
    const predicted = tones.reduce((sum, tone) => sum + tone(i), 0)
    worst = Math.max(worst, Math.abs(left(i) - right(i) - predicted))
  }
  assert(
    worst < 1.02 / 32767,
    'stereo waveform exceeds PCM quantization tolerance',
  )
  console.log({ track, hits: hits.length, maxHitError, worst })
}
