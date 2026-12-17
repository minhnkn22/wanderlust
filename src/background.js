// Hidden tabs normally lose animation frames. Keep simulation on the same
// clock, without rendering, and bound catch-up after a browser freeze.
export function background(read, step, doc = document, clock = window) {
  let timer
  function pump() {
    const now = clock.performance.now()
    let t = Math.max(read(), now - 2000)
    while (t < now) {
      t = Math.min(t + 100, now)
      step(t, true)
    }
  }
  function changed() {
    if (doc.hidden) {
      if (timer == null) timer = clock.setInterval(pump, 200)
    } else if (timer != null) {
      clock.clearInterval(timer)
      timer = null
      pump()
    }
  }
  doc.addEventListener('visibilitychange', changed)
  changed()
}
