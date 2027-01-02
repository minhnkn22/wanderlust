// A phone has neither the screen nor the memory for the largest mip of each texture.
// Strip the top mip(s) of compressed textures inside an exported PCK without re-importing:
// the smaller mip levels are already stored sequentially in Godot 4.7.2's .ctex / .ctexarray.
// Godot 4.7.2 files have a 36-byte header, then per image a 16-byte header and its mip chain.
// Also provides PCK v4 inspection, plain-script unpacking (.gdc Zstd -> plain binary tokens),
// and coverage-ordered texture budget fitting for `pack.mjs`.
import { createHash } from 'node:crypto'
import { zstdDecompressSync } from 'node:zlib'

const OWN = 36, IMAGE = 16
// Default mobile mip-strip formats (16 bytes per 4x4 block): ETC2_RG11 (28), ASTC_4x4 (35).
const BLOCKS = new Set([28, 35])

// Godot 4.7.2 Image::Format tables (VRAM bytes counted at 4 B for RGB8, matching GPU drivers).
export const PIXEL_FORMATS = {
  0: { name: 'L8', bpp: 1 },
  1: { name: 'LA8', bpp: 2 },
  2: { name: 'R8', bpp: 1 },
  3: { name: 'RG8', bpp: 2 },
  4: { name: 'RGB8', bpp: 4, packedBpp: 3 },
  5: { name: 'RGBA8', bpp: 4 },
}
export const BLOCK_FORMATS = {
  17: { name: 'DXT1', bw: 4, bh: 4, bytes: 8, family: 's3tc' },
  18: { name: 'DXT3', bw: 4, bh: 4, bytes: 16, family: 's3tc' },
  19: { name: 'DXT5', bw: 4, bh: 4, bytes: 16, family: 's3tc' },
  20: { name: 'RGTC_R', bw: 4, bh: 4, bytes: 8, family: 'rgtc' },
  21: { name: 'RGTC_RG', bw: 4, bh: 4, bytes: 16, family: 'rgtc' },
  22: { name: 'BPTC_RGBA', bw: 4, bh: 4, bytes: 16, family: 'bptc' },
  23: { name: 'BPTC_RGBF', bw: 4, bh: 4, bytes: 16, family: 'bptc' },
  24: { name: 'BPTC_RGBFU', bw: 4, bh: 4, bytes: 16, family: 'bptc' },
  25: { name: 'ETC', bw: 4, bh: 4, bytes: 8, family: 'etc2' },
  26: { name: 'ETC2_R11', bw: 4, bh: 4, bytes: 8, family: 'etc2' },
  27: { name: 'ETC2_R11S', bw: 4, bh: 4, bytes: 8, family: 'etc2' },
  28: { name: 'ETC2_RG11', bw: 4, bh: 4, bytes: 16, family: 'etc2' },
  29: { name: 'ETC2_RG11S', bw: 4, bh: 4, bytes: 16, family: 'etc2' },
  30: { name: 'ETC2_RGB8', bw: 4, bh: 4, bytes: 8, family: 'etc2' },
  31: { name: 'ETC2_RGBA8', bw: 4, bh: 4, bytes: 16, family: 'etc2' },
  32: { name: 'ETC2_RGB8A1', bw: 4, bh: 4, bytes: 8, family: 'etc2' },
  33: { name: 'ETC2_RA_AS_RG', bw: 4, bh: 4, bytes: 16, family: 'etc2' },
  34: { name: 'DXT5_RA_AS_RG', bw: 4, bh: 4, bytes: 16, family: 's3tc' },
  35: { name: 'ASTC_4x4', bw: 4, bh: 4, bytes: 16, family: 'astc' },
  36: { name: 'ASTC_4x4_HDR', bw: 4, bh: 4, bytes: 16, family: 'astc' },
  37: { name: 'ASTC_8x8', bw: 8, bh: 8, bytes: 16, family: 'astc' },
  38: { name: 'ASTC_8x8_HDR', bw: 8, bh: 8, bytes: 16, family: 'astc' },
}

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

export function levelBytes(formatId, w, h, stored = false) {
  const b = BLOCK_FORMATS[formatId]
  if (b) return Math.ceil(w / b.bw) * Math.ceil(h / b.bh) * b.bytes
  const p = PIXEL_FORMATS[formatId]
  if (p) return w * h * (stored && p.packedBpp ? p.packedBpp : p.bpp)
  return null
}

// Inspect a Godot 4.7.2 GST2/GSTL .ctex / .ctexarray buffer (at least 52 bytes).
// For texture arrays (GSTL), sums VRAM across every layer in the file (falling back to the
// GSTL header's layer_count when only a header slice is provided).
export function textureInfo(buf) {
  if (!buf || buf.length < OWN + IMAGE) return null
  const magic = buf.toString('ascii', 0, 4)
  if (magic !== 'GST2' && magic !== 'GSTL') return null
  const kind = buf.readUInt32LE(36)
  const width = buf.readUInt16LE(40)
  const height = buf.readUInt16LE(42)
  const mipSteps = buf.readUInt32LE(44)
  const formatId = buf.readUInt32LE(48)
  const blk = BLOCK_FORMATS[formatId]
  const pix = PIXEL_FORMATS[formatId]
  if (!blk && !pix) return null

  const layerVram = (fmt, w0, h0, steps) => {
    let bytes = 0
    for (let i = 0, w = w0, h = h0; i <= steps; i++, w = Math.max(1, w >> 1), h = Math.max(1, h >> 1)) {
      const lvl = levelBytes(fmt, w, h, false)
      if (lvl === null) return null
      bytes += lvl
    }
    return bytes
  }

  let layers = 1
  let vram = layerVram(formatId, width, height, mipSteps)
  if (vram === null) return null

  if (magic === 'GSTL') {
    let at = OWN, walked = 0, walkedVram = 0
    while (at + IMAGE <= buf.length) {
      const k = buf.readUInt32LE(at)
      const w = buf.readUInt16LE(at + 4)
      const h = buf.readUInt16LE(at + 6)
      const steps = buf.readUInt32LE(at + 8)
      const fmt = buf.readUInt32LE(at + 12)
      const lv = layerVram(fmt, w, h, steps)
      if (lv === null) break
      walked++
      walkedVram += lv
      at += IMAGE
      if (k === 0) {
        let stored = 0
        for (let i = 0, a = w, b = h; i <= steps; i++, a = Math.max(1, a >> 1), b = Math.max(1, b >> 1)) {
          stored += levelBytes(fmt, a, b, true)
        }
        if (at + stored > buf.length) break
        at += stored
      } else if (k === 1 || k === 2) {
        let ok = true
        for (let i = 0; i <= steps; i++) {
          if (at + 4 > buf.length) { ok = false; break }
          const len = buf.readUInt32LE(at)
          at += 4
          if (at + len > buf.length) { ok = false; break }
          at += len
        }
        if (!ok) break
      } else {
        break
      }
    }
    const headerLayers = buf.readUInt32LE(8)
    if (walked > 1) {
      layers = walked
      vram = walkedVram
    } else if (headerLayers > 1) {
      layers = headerLayers
      vram = vram * headerLayers
    }
  }

  return {
    magic,
    kind,
    width,
    height,
    mips: mipSteps + 1,
    layers,
    formatId,
    format: blk ? blk.name : pix.name,
    family: blk ? blk.family : null,
    vram,
    lossless: kind === 1 || kind === 2,
  }
}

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

// Strip `dropLevels` top mips from an in-memory GST2/GSTL texture buffer across all raw mip-chained
// formats (block-compressed S3TC/RGTC/BPTC/ETC2/ASTC and raw pixel formats with mips).
// Returns `{ buffer, from: [w0, h0], to: [w1, h1], format }` or null if it cannot shrink further.
export function stripTopMips(buf, dropLevels = 1, { minSize = 64 } = {}) {
  if (!buf || buf.length < OWN + IMAGE || dropLevels <= 0) return null
  const magic = buf.toString('ascii', 0, 4)
  if (magic !== 'GST2' && magic !== 'GSTL') return null
  const chunks = [buf.subarray(0, OWN)]
  let at = OWN, cut = 0, firstFrom = null, firstTo = null, fmtName = ''
  while (at < buf.length) {
    if (buf.length - at < IMAGE) return null
    const head = Buffer.from(buf.subarray(at, at + IMAGE))
    const kind = head.readUInt32LE(0)
    let w = head.readUInt16LE(4), h = head.readUInt16LE(6), steps = head.readUInt32LE(8)
    const fmt = head.readUInt32LE(12)
    if (kind !== 0) return null
    const blk = BLOCK_FORMATS[fmt], pix = PIXEL_FORMATS[fmt]
    if (!blk && !pix) return null
    fmtName = blk ? blk.name : pix.name
    at += IMAGE
    let all = 0
    for (let i = 0, a = w, b = h; i <= steps; i++, a = Math.max(1, a >> 1), b = Math.max(1, b >> 1)) {
      all += levelBytes(fmt, a, b, true)
    }
    if (at + all > buf.length) return null
    const w0 = w, h0 = h
    const alignW = blk ? blk.bw * 2 : 2
    const alignH = blk ? blk.bh * 2 : 2
    let off = 0, dropped = 0
    while (dropped < dropLevels && steps > 0 && Math.max(w, h) > minSize && w % alignW === 0 && h % alignH === 0) {
      off += levelBytes(fmt, w, h, true)
      w >>= 1; h >>= 1; steps--; dropped++
    }
    if (dropped < dropLevels) return null
    if (firstFrom === null) { firstFrom = [w0, h0]; firstTo = [w, h] }
    head.writeUInt16LE(w, 4); head.writeUInt16LE(h, 6); head.writeUInt32LE(steps, 8)
    chunks.push(head, buf.subarray(at + off, at + all))
    cut += off
    at += all
  }
  return cut ? { buffer: Buffer.concat(chunks), from: firstFrom, to: firstTo, format: fmtName } : null
}

// Parse an unencrypted Godot 4.7.2 PCK v4 buffer and verify entry MD5 digests.
export function parsePck(buf) {
  if (!buf || buf.length < 112 || buf.toString('ascii', 0, 4) !== 'GDPC') {
    throw new Error('Unexpected Godot PCK header')
  }
  const version = buf.readUInt32LE(4)
  if (version !== 4) throw new Error(`Unsupported PCK version ${version} (expected 4)`)
  const flags = buf.readUInt32LE(20)
  const base = Number(buf.readBigUInt64LE(24))
  const dirOffset = Number(buf.readBigUInt64LE(32))
  if (dirOffset < 112 || dirOffset > buf.length - 4) throw new Error('Invalid PCK directory offset')
  const count = buf.readUInt32LE(dirOffset)
  let at = dirOffset + 4
  const items = []
  const impMap = new Map()
  for (let i = 0; i < count; i++) {
    const nameSize = buf.readUInt32LE(at)
    const field = at + 4 + nameSize
    const rawName = buf.toString('utf8', at + 4, field).replace(/\0+$/, '')
    const name = rawName.replace(/^res:\/\//, '')
    const relOff = Number(buf.readBigUInt64LE(field))
    const length = Number(buf.readBigUInt64LE(field + 8))
    const digest = buf.subarray(field + 16, field + 32)
    const entryFlags = buf.readUInt32LE(field + 32)
    const start = ((flags & 2) ? base : 0) + relOff
    if (start < 112 || start + length > dirOffset) throw new Error(`Unexpected PCK entry bounds: ${name}`)
    const data = buf.subarray(start, start + length)
    if (!createHash('md5').update(data).digest().equals(digest)) {
      throw new Error(`Damaged file in PCK: ${name}`)
    }
    items.push({ rawName, name, data, flags: entryFlags })
    at = field + 36
  }
  for (const item of items) {
    if (!item.name.endsWith('.import') || item.data.length === 0 || item.data.length > 65536) continue
    const src = item.name.slice(0, -7)
    for (const m of item.data.toString('utf8').matchAll(/"res:\/\/(\.godot\/imported\/[^"]+)"/g)) {
      impMap.set(m[1], src)
    }
  }
  return { header: Buffer.from(buf.subarray(0, 112)), items, impMap }
}

// Serialize parsed PCK items back into a valid Godot 4.7.2 PCK v4 buffer with updated MD5s.
export function writePck(header, items) {
  const h = Buffer.from(header)
  const flags = h.readUInt32LE(20)
  const base = Number(h.readBigUInt64LE(24))
  const dataChunks = []
  const dirEntries = []
  let pos = 0
  for (const item of items) {
    const payload = item.data
    const padded = Math.ceil(payload.length / 16) * 16
    dataChunks.push(payload)
    if (padded > payload.length) dataChunks.push(Buffer.alloc(padded - payload.length))
    const nameBytes = Buffer.from(item.rawName ?? item.name, 'utf8')
    const namePad = Math.ceil(nameBytes.length / 4) * 4
    const entry = Buffer.alloc(4 + namePad + 36)
    entry.writeUInt32LE(namePad, 0)
    nameBytes.copy(entry, 4)
    const storedOff = (flags & 2) ? pos : base + pos
    entry.writeBigUInt64LE(BigInt(storedOff), 4 + namePad)
    entry.writeBigUInt64LE(BigInt(payload.length), 4 + namePad + 8)
    createHash('md5').update(payload).digest().copy(entry, 4 + namePad + 16)
    entry.writeUInt32LE(item.flags ?? 0, 4 + namePad + 32)
    dirEntries.push(entry)
    pos += padded
  }
  h.writeBigUInt64LE(BigInt(base + pos), 32)
  const count = Buffer.alloc(4)
  count.writeUInt32LE(items.length)
  return Buffer.concat([h, ...dataChunks, count, ...dirEntries])
}

// Inspect every texture in a PCK and return their formats, mip counts and GPU VRAM bytes.
export function inspectPack(buf) {
  const { items, impMap } = parsePck(buf)
  const textures = {}
  let totalVram = 0
  for (const item of items) {
    if (!/\.(?:ctex|ctexarray)$/.test(item.name)) continue
    const info = textureInfo(item.data)
    if (!info) continue
    const source = impMap.get(item.name) || item.name
    textures[item.name] = { ...info, source, bytes: item.data.length }
    totalVram += info.vram
  }
  return { entries: items.length, textures, totalVram }
}

// Unpack Zstd-compressed GDScript binary token files (.gdc, script_export_mode=2) into plain
// uncompressed binary tokens (script_export_mode=1) so outer Brotli can compress across scripts.
export function plainScripts(pckBuf) {
  const { header, items } = parsePck(pckBuf)
  let count = 0, rawDelta = 0
  const next = items.map((item) => {
    if (!item.name.endsWith('.gdc') || item.data.length < 16) return item
    if (item.data.toString('ascii', 0, 4) !== 'GDSC') return item
    const decompressedSize = item.data.readUInt32LE(8)
    if (decompressedSize === 0) return item
    const rawTokens = zstdDecompressSync(item.data.subarray(12))
    if (rawTokens.length !== decompressedSize) {
      throw new Error(`Unexpected .gdc token size for ${item.name}: got ${rawTokens.length}, expected ${decompressedSize}`)
    }
    const out = Buffer.allocUnsafe(12 + rawTokens.length)
    item.data.copy(out, 0, 0, 8)
    out.writeUInt32LE(0, 8)
    rawTokens.copy(out, 12)
    count++
    rawDelta += out.length - item.data.length
    return { ...item, data: out }
  })
  if (!count) return { buffer: pckBuf, count: 0, rawDelta: 0 }
  return { buffer: writePck(header, next), count, rawDelta }
}

function lookupCoverage(name, source, coverage) {
  if (!coverage || typeof coverage !== 'object') return null
  const table = coverage.maps && typeof coverage.maps === 'object' ? coverage.maps : coverage
  const stripCtex = (p) => p.replace(/^.*\//, '').replace(/-[0-9a-f]{32}(?:\.[^.]+)?\.ctex(?:array)?$/, '').replace(/\.[^.]+$/, '')
  const candidates = [
    source,
    name,
    source.replace(/^.*\//, ''),
    source.replace(/^.*\//, '').replace(/\.[^.]+$/, ''),
    stripCtex(name),
    stripCtex(name).replace(/(?:N|ORM)$/, ''),
  ]
  for (const key of candidates) {
    if (key in table) {
      const val = table[key]
      if (typeof val === 'number') return val
      if (val && typeof val === 'object' && typeof val.area === 'number') return val.area
    }
  }
  return null
}

// Shrink textures inside `pckBuf`, lowest-coverage first, until the pack fits `transferBudget`
// (Brotli bytes) and/or `vramBudget` (GPU bytes). Throws a plain Error when it cannot fit.
export async function fitPackBudget(pckBuf, options = {}) {
  const {
    transferBudget = 0,
    vramBudget = 0,
    coverage = null,
    minSize = 64,
    keep = [],
    compress,
    label = 'index.pck',
  } = options
  if (transferBudget <= 0 && vramBudget <= 0) {
    return { buffer: pckBuf, brBuffer: null, brSize: 0, vram: inspectPack(pckBuf).totalVram, shrunk: [] }
  }
  if (transferBudget > 0 && typeof compress !== 'function') {
    throw new Error('fitPackBudget requires a compress(buf) function when transferBudget is set')
  }
  const keepRes = keep.map((r) => (r instanceof RegExp ? r : new RegExp(r)))
  const { header, items, impMap } = parsePck(pckBuf)
  const working = items.map((item) => ({ ...item }))

  const candidates = []
  for (let i = 0; i < working.length; i++) {
    const item = working[i]
    if (!/\.(?:ctex|ctexarray)$/.test(item.name)) continue
    const info = textureInfo(item.data)
    if (!info || info.kind !== 0 || info.mips <= 1) continue
    const source = impMap.get(item.name) || item.name
    if (keepRes.some((re) => re.test(source) || re.test(item.name))) continue
    const area = lookupCoverage(item.name, source, coverage)
    candidates.push({
      index: i,
      name: item.name,
      source,
      coverage: area === null ? Number.POSITIVE_INFINITY : area,
      drops: 0,
      origData: item.data,
    })
  }
  // Least coverage first; deterministic tie-break by source name.
  candidates.sort((a, b) => (a.coverage - b.coverage) || a.source.localeCompare(b.source))

  const shrunk = []
  let currentBuf = pckBuf
  const measure = async (buf) => {
    const br = transferBudget > 0 ? await compress(buf) : null
    const vram = vramBudget > 0 ? inspectPack(buf).totalVram : 0
    return { br, brSize: br ? br.length : 0, vram }
  }
  let state = await measure(currentBuf)

  while ((transferBudget > 0 && state.brSize > transferBudget) || (vramBudget > 0 && state.vram > vramBudget)) {
    // Pick the candidate with fewest prior drops first, and among those the least coverage first,
    // so all low-coverage maps step down cleanly before any map is crushed to minSize.
    let picked = null
    let res = null
    const ordered = [...candidates].sort((a, b) => (a.drops - b.drops) || (a.coverage - b.coverage) || a.source.localeCompare(b.source))
    for (const c of ordered) {
      const nextRes = stripTopMips(c.origData, c.drops + 1, { minSize })
      if (nextRes) {
        picked = c
        res = nextRes
        break
      }
    }
    if (!picked) {
      const parts = []
      if (transferBudget > 0 && state.brSize > transferBudget) {
        parts.push(`transfers ${(state.brSize / 1e6).toFixed(2)} MB (budget ${(transferBudget / 1e6).toFixed(2)} MB, ${((state.brSize - transferBudget) / 1e6).toFixed(2)} MB over)`)
      }
      if (vramBudget > 0 && state.vram > vramBudget) {
        parts.push(`uses ${(state.vram / 1e6).toFixed(2)} MB VRAM (budget ${(vramBudget / 1e6).toFixed(2)} MB)`)
      }
      throw new Error(`Pack ${label} cannot fit its budget after shrinking ${shrunk.length} texture step(s): ${parts.join('; ')}`)
    }
    picked.drops++
    working[picked.index].data = res.buffer
    shrunk.push({
      name: picked.name,
      source: picked.source,
      coverage: Number.isFinite(picked.coverage) ? picked.coverage : null,
      from: res.from,
      to: res.to,
      format: res.format,
    })
    currentBuf = writePck(header, working)
    state = await measure(currentBuf)
  }
  return { buffer: currentBuf, brBuffer: state.br, brSize: state.brSize, vram: state.vram, shrunk }
}

export async function md5(parts, read) {
  const sum = createHash('md5')
  for (const p of parts) sum.update(p.bytes ?? await read(p.start, p.size))
  return sum.digest()
}
