// Opt-in wall-clock instrumentation. Count all passes from the start
// of a frame, including the mirror, shadow and photography passes.
export function frameMeter(renderer) {
  const readout = document.createElement('output')
  readout.style.cssText =
    'position:fixed;left:16px;top:75px;padding:11px 14px;border-radius:12px;z-index:5;white-space:pre;background:#07141ee6;color:#fcfcfc;font:500 12px/1.65 monospace;pointer-events:none'
  let samples = [],
    last = 0,
    report = 0,
    auto
  function toggle() {
    if (readout.isConnected) {
      renderer.info.autoReset = auto
      readout.remove()
    } else {
      document.body.append(readout)
      readout.textContent = 'Sampling frame time…'
      auto = renderer.info.autoReset
      renderer.info.autoReset = false
      samples = []
      last = 0
      report = 0
    }
  }
  if (new URLSearchParams(location.search).has('perf')) toggle()
  function begin(paused) {
    if (!readout.isConnected) return
    if (paused || document.hidden) {
      last = 0
      return
    }
    const now = performance.now()
    if (last) samples.push(now - last)
    if (samples.length > 180) samples.shift()
    last = now
    if (samples.length > 2 && now - report > 650) {
      report = now
      const avg = samples.reduce((a, b) => a + b) / samples.length
      const p95 = samples.slice().sort((a, b) => a - b)[
        Math.ceil(samples.length * 0.95) - 1
      ]
      const r = renderer.info.render,
        screen = renderer.domElement
      readout.style.color = p95 > 33.34 ? '#ffcd87' : '#a6ffd9'
      readout.textContent = [
        'WANDERLUST  /  LIVE     9  ×',
        (1000 / avg).toFixed(1) +
          ' fps  ·  ' +
          screen.width +
          ' × ' +
          screen.height,
        'P95  ' + p95.toFixed(1) + ' ms  /  33.3 ms',
        r.calls +
          ' draws  ·  ' +
          (r.triangles / 1e6).toFixed(2) +
          'M triangles',
      ].join('\n')
    }
    renderer.info.reset()
  }
  return { begin, toggle }
}
