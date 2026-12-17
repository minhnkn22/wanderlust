// Render the in-game soundtrack with a moving
// on-foot listener. No library samples, mastering or added music.
import { createServer } from 'vite'
import { chromium } from 'playwright'
import { existsSync, writeFileSync } from 'node:fs'
import assert from 'node:assert/strict'
const server = await createServer({
  server: { host: '127.0.0.1', port: 5251 },
  logLevel: 'error',
})
await server.listen()
const browser = await chromium.launch({
  executablePath:
    process.env.CHROMIUM_PATH ||
    (existsSync('/usr/bin/chromium') ? '/usr/bin/chromium' : undefined),
})
try {
  const page = await browser.newPage()
  page.on('pageerror', (e) => console.error(e.message))
  await page.route('**/src/play.js*', async (r) =>
    r.fulfill({
      contentType: 'text/javascript',
      body: `
    import {sound,toggle,cue} from './sound.js'
    import {surfMix} from './swell'
    window.renderWaves=async()=>{
      let seed=484
      Math.random=()=>((seed=(Math.imul(seed,1664525)+1013904223)>>>0)/4294967296)
      toggle()
      for(let j=0;j<900;j++){
        window.clock=j/60
        const room=clock>7, pace=clock<4?3.6:clock<8.6?1.37:0
        const bob=Math.min(clock,4)*7.5+Math.min(4.6,Math.max(clock-4,0))*5.9
        if(j===420)cue('arrive')
        if(j===548)cue('steam')
        if(j===612)cue('cups')
        if(j===685)cue('tab')
        if(j===745)cue('swallow')
        if(j===799)cue('cups')
        sound(0,j>878,false,.9,true,{pace,room,wood:room,run:pace>2?1:0,bob,pass:Math.exp(-((clock-5)**2)*4),pan:Math.tanh((clock-5)*3),surf:surfMix(-13992,-2979,clock,0,2),seaPan:-.72,sand:clock<4,model:3})
      }
      const result=await window.studio.startRendering()
      const bytes=new Int16Array(result.length*2)
      let rms=0,peak=0
      for(let ch=0;ch<2;ch++){
        const samples=result.getChannelData(ch)
        for(let j=0;j<samples.length;j++){
          rms+=samples[j]**2
          peak=Math.max(peak,Math.abs(samples[j]))
          bytes[j*2+ch]=Math.round(samples[j]*32767)
        }
      }
      const buf=new Uint8Array(bytes.buffer)
      let binary=''
      for(let k=0;k<buf.length;k+=8192)binary+=String.fromCharCode(...buf.subarray(k,k+8192))
      return {data:btoa(binary),peak,rms:Math.sqrt(rms/bytes.length)}
    }`,
    }),
  )
  await page.route('**/src/sound*', async (r) => {
    const response = await r.fetch()
    await r.fulfill({
      response,
      body: (await response.text())
        .replace(
          'new AudioContext()',
          '(window.studio=new OfflineAudioContext(2,44100*15,44100))',
        )
        .replaceAll('ctx.currentTime', 'window.clock')
        .replace('ctx.resume()', 'void 0'),
    })
  })
  await page.goto(server.resolvedUrls.local[0])
  const { peak, rms, data } = await page.evaluate(() => window.renderWaves())
  console.log({ peak, rms })
  assert.ok(peak < 1 && rms > 0.002)
  const pcm = Buffer.from(data, 'base64'),
    head = Buffer.alloc(44)
  head.write('RIFF')
  head.writeUInt32LE(pcm.length + 36, 4)
  head.write('WAVEfmt ', 8)
  head.writeUInt32LE(16, 16)
  head.writeUInt16LE(1, 20)
  head.writeUInt16LE(2, 22)
  head.writeUInt32LE(44100, 24)
  head.writeUInt32LE(44100 * 4, 28)
  head.writeUInt16LE(4, 32)
  head.writeUInt16LE(16, 34)
  head.write('data', 36)
  head.writeUInt32LE(pcm.length, 40)
  writeFileSync(process.argv[2] || 'walk.wav', Buffer.concat([head, pcm]))
} finally {
  await browser.close()
  await server.close()
}
