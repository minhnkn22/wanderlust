// Only inside Godot's own iframe. Static file hosts need no Content-Encoding
// configuration. Preserve streaming compilation and the original byte count.
const request = window.fetch.bind(window)
window.fetch = async (file, ...args) => {
  if (file !== 'godot.wasm' || !window.DecompressionStream)
    return request(file, ...args)
  const packed = await request('godot.wasm.bin', ...args)
  if (!packed.ok) return request(file, ...args)
  return new Response(
    packed.body.pipeThrough(new DecompressionStream('gzip')),
    {
      headers: { 'Content-Type': 'application/wasm' },
    },
  )
}
window.addEventListener('error', (event) =>
  parent.fail?.('godot', event.message),
)
window.addEventListener('unhandledrejection', (event) =>
  parent.fail?.('godot', String(event.reason)),
)
