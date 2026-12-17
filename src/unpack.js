import { unzlibSync } from 'three/addons/libs/fflate.module.js'

// Inline in both the web build and the portable edition. See art/bake.py.
export function unpack(uri) {
  const base64 = uri.slice(uri.indexOf(',') + 1)
  return unzlibSync(
    Uint8Array.fromBase64
      ? Uint8Array.fromBase64(base64)
      : Uint8Array.from(atob(base64), (c) => c.charCodeAt(0)),
  )
}
