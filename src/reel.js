// A clean game render only. Never request screen, camera or microphone access.
export function reel(canvas, audio, toast) {
  const button = document.getElementById('recordTrip')
  const clock = document.createElement('button')
  clock.style.cssText =
    'position:fixed;right:18px;top:74px;border:0;border-radius:32px;background:#25121ecd;color:white;padding:8px 14px;z-index:99;font:600 13px Inter,sans-serif;font-variant-numeric:tabular-nums'
  clock.title = 'Stop and save clip'
  let rec
  function toggle() {
    if (rec) {
      if (rec.state === 'recording') rec.stop()
      return
    }
    if (!window.MediaRecorder || !canvas.captureStream)
      return toast('Recording unavailable in this browser')
    const mimeType = [
      'video/webm;codecs=vp9,opus',
      'video/webm;codecs=vp8,opus',
      'video/webm',
      'video/mp4',
    ].find((t) => MediaRecorder.isTypeSupported(t))
    if (!mimeType) return toast('Video encoding unavailable')
    let stream,
      bus,
      timer,
      failed = false
    const cleanup = () => {
      clearInterval(timer)
      stream?.getTracks().forEach((t) => t.stop())
      bus?.release()
      rec = null
      clock.remove()
      button.textContent = 'Record drive · 5 min'
    }
    try {
      stream = canvas.captureStream(30)
      bus = audio()
      stream.addTrack(bus.track)
      rec = new MediaRecorder(stream, { mimeType, videoBitsPerSecond: 8000000 })
      const parts = []
      rec.ondataavailable = (e) => {
        if (e.data.size) parts.push(e.data)
      }
      rec.onerror = () => {
        failed = true
        toast('Recording interrupted')
      }
      rec.onstop = () => {
        cleanup()
        if (!parts.length) return toast('No frames recorded')
        const link = document.createElement('a')
        link.href = URL.createObjectURL(new Blob(parts, { type: mimeType }))
        link.download =
          'Wanderlust-' +
          Date.now() +
          (mimeType.includes('mp4') ? '.mp4' : '.webm')
        link.click()
        setTimeout(() => URL.revokeObjectURL(link.href), 60000)
        toast(failed ? 'Partial clip exported' : 'Drive exported')
      }
      rec.start(1000)
      const start = performance.now()
      const update = () => {
        const elapsed = Math.floor((performance.now() - start) / 1000)
        clock.textContent =
          '🔴 ' +
          Math.floor(elapsed / 60) +
          ':' +
          String(elapsed % 60).padStart(2, '0') +
          '  ■'
        if (elapsed >= 300 && rec.state === 'recording') rec.stop()
      }
      document.body.appendChild(clock)
      button.textContent = 'Stop and save clip'
      timer = setInterval(update, 250)
      update()
    } catch (e) {
      cleanup()
      toast('Recording unavailable · ' + e.name)
    }
  }
  clock.onclick = toggle
  return toggle
}
