// Record the game's own WebGL canvas in a temporary Chrome context.
// node tools/coast_reel.mjs https://host/path/ /path/to/review [--game-audio] [shot ...]
// Only the canvas and, on request, this game's sound bus. No desktop or microphone.
import { createRequire } from 'node:module'
import { mkdirSync, writeFileSync } from 'node:fs'
import { join, resolve } from 'node:path'

const [address, directory, ...options] = process.argv.slice(2)
const sound = options.includes('--game-audio')
const only = options.filter(s => s !== '--game-audio')
if (!address || !directory) throw new Error('Pass a preview URL and an output folder')
const output = resolve(directory)
const { chromium } = createRequire(join(process.cwd(), 'package.json'))('playwright')
const shots = [
  { name: '01-incline', drive: 'coast', duration: 9, hour: 9.6 },
  { name: '02-pier', drive: 'malibu', duration: 10, hour: 15.3 },
  { name: '03-point-mugu', drive: 'mugu', duration: 26, hour: 18.44 },
  { name: '03-western-malibu', drive: 'malibu', duration: 9, hour: 16.7, point: ['south_011', -594.357, -186.97] },
  { name: '04-bixby', drive: 'sunset', duration: 10, hour: 18.54 },
  { name: '05-the-span', drive: 'sunset', duration: 12, hour: 18.55, point: ['bixby', 127, 173] },
  { name: '06-headlands', drive: 'carmel', duration: 10, hour: 18.4 },
  { name: '07-fog', drive: 'mist', duration: 8, hour: 6.3 },
  { name: '08-fort', drive: 'bridge', duration: 10, hour: 7.36 },
  { name: '09-presidio', drive: 'city', duration: 8, hour: 7.66 },
  { name: '10-bush', drive: 'city', duration: 11, hour: 8.16, point: ['city_nob_hill', 435.64, -82.98] },
  { name: '11-golden', drive: 'bridge', duration: 11, hour: 17, point: ['fort_point', 285, 111], view: 'hood' },
  { name: '12-across', drive: 'sunset', duration: 12, hour: 18.53, point: ['bixby', 35, -32], view: 'chase' },
  { name: '13-incline', drive: 'coast', duration: 10, hour: 10.5, wait: 8200, view: 'hood' },
  { name: '14-fog', drive: 'mist', duration: 8, hour: 7.15, wait: 3300, view: 'seat' },
  { name: '15-wall', drive: 'bridge', duration: 12, hour: 18.45, point: ['fort_point', -103, 18], view: 'chase' },
]

mkdirSync(output, { recursive: true })
const browser = await chromium.launch({
  channel: 'chrome', headless: true,
  args: ['--use-angle=metal', '--enable-gpu', '--ignore-gpu-blocklist', '--mute-audio'],
})

async function take(shot) {
  // New context for every shot. Nothing is read from or written to the player's journal.
  const context = await browser.newContext({ viewport: { width: 1280, height: 720 } })
  const page = await context.newPage()
  if (sound) await page.addInitScript(() => {
    const connect = AudioNode.prototype.connect
    // Mirror just the final mix. A branch to a submix would record it twice.
    AudioNode.prototype.connect = function (to, ...args) {
      const result = connect.call(this, to, ...args)
      if (to === this.context.destination && this.context instanceof AudioContext) {
        const tap = window.roadAudio ??= this.context.createMediaStreamDestination()
        connect.call(this, tap)
      }
      return result
    }
  })
  const errors = []
  page.on('pageerror', error => errors.push(String(error)))
  page.on('console', message => {
    if (message.type() === 'error' || /SCRIPT ERROR|SHADER ERROR|INVALID_OPERATION/.test(message.text()))
      errors.push(message.text().slice(0, 240))
  })
  const say = cmd => page.evaluate(cmd => window.__storyCmds.push(cmd), cmd)
  const info = () => page.evaluate(() => {
    const { activeScene, stretch, hour, view, x, z, station, drivenMetres, speed, itself } = window.storyState
    return { activeScene, stretch, hour, view, x, z, station, drivenMetres, speed, itself }
  })
  try {
    const url = new URL(address)
    url.searchParams.set('drive', shot.drive)
    await page.goto(url.href, { waitUntil: 'commit' })
    await page.waitForFunction(() => window.curtain === 'open' && window.storyState?.ready &&
      window.storyState.seated && !window.storyState.changing, null, { timeout: 180000 })
    if (shot.point) {
      const [id, x, z] = shot.point
      if (id === (await info()).stretch) {
        await say('point:' + [x, z].join(':'))
      } else {
        await say('stretch:' + shot.point.join(':'))
        await page.waitForFunction(id => !window.storyState.changing && window.storyState.stretch === id,
          id, { timeout: 140000 })
      }
    }
    await say('hour:' + shot.hour)
    await say('plain:1')
    await page.waitForTimeout(2800)
    if (shot.view) {
      for (let i = 0; i < 4 && (await info()).view !== shot.view; i++) {
        await page.keyboard.press('KeyC')
        await page.waitForTimeout(410)
      }
      if ((await info()).view !== shot.view) throw new Error('Camera did not settle')
    }
    await page.keyboard.press('KeyG')
    await page.waitForFunction(() => window.storyState.itself && window.storyState.speed > 3, null, { timeout: 35000 })
    await page.waitForTimeout(shot.wait ?? 1050)
    const start = await info()
    const { mimeType, b64, elapsed, bytes } = await page.evaluate(async ({ duration, sound }) => {
      const canvas = document.querySelector('canvas')
      const lines = canvas.captureStream(30)
      if (sound) {
        const tap = window.roadAudio
        if (!tap || tap.context.state !== 'running') throw new Error('Game audio has not started')
        lines.addTrack(tap.stream.getAudioTracks()[0])
      }
      const formats = sound
        ? ['video/mp4;codecs=avc1.4D401F,mp4a.40.2', 'video/webm;codecs=vp9,opus', 'video/webm;codecs=vp8,opus']
        : ['video/mp4;codecs=avc1.4D401F', 'video/webm;codecs=vp9', 'video/webm;codecs=vp8']
      const mimeType = formats.find(mime => MediaRecorder.isTypeSupported(mime))
      if (!mimeType) throw new Error('No video encoder')
      const writer = new MediaRecorder(lines, { mimeType, videoBitsPerSecond: 12500000 })
      const data = []
      const done = new Promise((resolve, reject) => {
        writer.ondataavailable = e => { if (e.data.size) data.push(e.data) }
        writer.onstop = resolve
        writer.onerror = e => reject(e.error)
      })
      const began = performance.now()
      writer.start()
      await new Promise(resolve => setTimeout(resolve, duration * 1000))
      writer.stop()
      await done
      const elapsed = (performance.now() - began) / 1000
      lines.getTracks().forEach(t => t.stop())
      const reader = new FileReader()
      const clip = new Blob(data, { type: mimeType })
      const b64 = await new Promise((resolve, reject) => {
        // A MIME type with both video and audio codecs already contains a comma.
        reader.onload = () => resolve(reader.result.slice(reader.result.lastIndexOf(',') + 1))
        reader.onerror = () => reject(reader.error)
        reader.readAsDataURL(clip)
      })
      return { mimeType, b64, elapsed, bytes: clip.size }
    }, { duration: shot.duration, sound })
    const end = await info()
    const content = Buffer.from(b64, 'base64')
    const file = shot.name + (mimeType.startsWith('video/mp4') ? '.mp4' : '.webm')
    if (content.length !== bytes) throw new Error('Incomplete camera recording')
    if (!content.length || end.drivenMetres <= start.drivenMetres) throw new Error('No moving picture')
    writeFileSync(join(output, file), content)
    const record = { file, bytes: content.length, mimeType, elapsed, start, end, errors }
    writeFileSync(join(output, shot.name + '.json'), JSON.stringify(record, null, 2) + '\n')
    console.log(file, content.length, Math.round(end.drivenMetres - start.drivenMetres), 'metres', errors.length, 'errors')
    if (errors.length) throw new Error(errors[0])
  } finally {
    await context.close()
  }
}

try {
  for (const shot of shots) {
    if (only.length && !only.includes(shot.name)) continue
    try { await take(shot) }
    catch (error) { console.error(shot.name, error.message); process.exitCode = 1 }
  }
} finally { await browser.close() }
