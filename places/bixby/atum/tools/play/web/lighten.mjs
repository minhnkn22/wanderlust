// A phone has neither the screen nor the memory for the largest mip of each texture.
// Strip the top mip(s) of compressed textures inside an exported PCK without re-importing:
// the smaller mip levels are already stored sequentially in Godot 4.7.2's .ctex / .ctexarray.
// Godot 4.7.2 files have a 36-byte header, then per image a 16-byte header and its mip chain.
import { createHash } from 'node:crypto'

const OWN = 36, IMAGE = 16
// Block formats with 16 bytes per 4x4 block: ETC2_RG11 (28), ASTC_4x4 (35).
const BLOCKS = new Set([28, 35])

export const DEFAULT_CAP = { defaultCap: 512, largeAt: 4096, largeCap: 1024, rules: [] }

function compileRules(rules = []) {
  return rules.map((r) => ({
    match: r.match instanceof RegExp ? r.match : new RegExp(r.match),
    cap: r.cap,
  }))
}

// Maximum pixel side length allowed for a texture, driven by game-supplied rules.
// `config` may be `{ defaultCap, largeAt, largeCap, rules: [{ match, cap }] }` or a function `(name, longest) => cap`.
export function cap(name, longest, config = DEFAULT_CAP) {
  if (typeof config === 'function') return config(name, longest)
  const opts = config && typeof config === 'object' ? config : DEFAULT_CAP
  if (opts.rules?.length) {
    const compiled = opts._compiled ?? (opts._compiled = compileRules(opts.rules))
    for (const rule of compiled) if (rule.match.test(name)) return rule.cap
  }
  const largeAt = opts.largeAt ?? DEFAULT_CAP.largeAt
  if (largeAt && longest >= largeAt) return opts.largeCap ?? DEFAULT_CAP.largeCap
  return opts.defaultCap ?? DEFAULT_CAP.defaultCap
}

const step = (w, h) => Math.ceil(w / 4) * Math.ceil(h / 4) * 16

// Return the parts of the texture file to keep: [{bytes} | {start, size}], or null to leave unchanged.
// `read(at, length)` reads a slice of the original file. `matchName` lets rules match source paths too.
export async function lighten(name, size, read, config = DEFAULT_CAP, matchName = name) {
  if (!/\.(?:ctex|ctexarray)$/.test(name) || size < OWN + IMAGE) return null
  const own = await read(0, OWN), magic = own.toString('ascii', 0, 4)
  if (magic !== 'GST2' && magic !== 'GSTL') return null
  const parts = [{ bytes: own }]
  let at = OWN, cut = 0
  while (at < size) {
    if (size - at < IMAGE) return null
    const head = Buffer.from(await read(at, IMAGE))
    let w = head.readUInt16LE(4), h = head.readUInt16LE(6), steps = head.readUInt32LE(8)
    if (head.readUInt32LE(0) !== 0 || !BLOCKS.has(head.readUInt32LE(12))) return null
    at += IMAGE
    let all = 0
    for (let i = 0, a = w, b = h; i <= steps; i++, a = Math.max(1, a >> 1), b = Math.max(1, b >> 1)) all += step(a, b)
    const longest = Math.max(w, h)
    const limit = matchName !== name ? Math.max(cap(name, longest, config), cap(matchName, longest, config)) : cap(name, longest, config)
    let off = 0
    // Only strip where dimensions halve cleanly on 4x4 block boundaries.
    while (steps > 0 && Math.max(w, h) > limit && w % 8 === 0 && h % 8 === 0) {
      off += step(w, h)
      w >>= 1; h >>= 1; steps--
    }
    if (at + all > size) return null
    head.writeUInt16LE(w, 4); head.writeUInt16LE(h, 6); head.writeUInt32LE(steps, 8)
    parts.push({ bytes: head }, { start: at + off, size: all - off })
    cut += off
    at += all
  }
  return cut ? { parts, size: size - cut } : null
}

export async function md5(parts, read) {
  const sum = createHash('md5')
  for (const p of parts) sum.update(p.bytes ?? await read(p.start, p.size))
  return sum.digest()
}
