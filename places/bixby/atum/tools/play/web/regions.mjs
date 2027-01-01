// Godot 4.7.2 pack v4 (unencrypted, standalone, relative offsets) splitter and optional
// texture lightener. Off by default: without a volume config or lighten option, the pack
// passes through untouched as a single `index` volume.
//
// Volume config JSON schema (all fields optional):
//   {
//     "keep": ["^art/shared/"],                          // regexes forced into "index"
//     "volumes": [
//       { "id": "act2", "match": ["^art/act2/"], "imported": ["^\\.godot/imported/hero"], "excludeJson": false }
//     ],
//     "plans": [
//       { "id": "town_a", "file": "places/a/plan.json", "key": "buildings", "field": "type", "shared": "shared", "keepFirst": true }
//     ],
//     "meshFallback": "town_a",                          // fallback volume for .glb-*.scn meshes
//     "volumePrefix": "/tmp/atum-",                      // MEMFS mount prefix for own.mjs / shell.html
//     "lighten": { "defaultCap": 512, "largeAt": 4096, "largeCap": 1024, "rules": [] }
//   }
import { readFileSync } from 'node:fs'
import { dirname, resolve } from 'node:path'
import { lighten, md5 } from './lighten.mjs'

export function loadConfig(configPath) {
  const full = resolve(configPath)
  const data = JSON.parse(readFileSync(full, 'utf8'))
  return { config: data, baseDir: dirname(full) }
}

const toRegexes = (list = []) => list.map((r) => (r instanceof RegExp ? r : new RegExp(r)))

function buildClassifier(config, impMap, baseDir) {
  const keep = toRegexes(config?.keep)
  const rules = (config?.volumes ?? []).map((v) => ({
    id: v.id,
    match: toRegexes(v.match),
    imported: toRegexes(v.imported),
    excludeJson: !!v.excludeJson,
  }))
  const byMesh = new Map()
  let firstId = null
  for (const p of config?.plans ?? []) {
    if (p.keepFirst && !firstId) firstId = p.id
    const json = JSON.parse(readFileSync(resolve(baseDir, p.file), 'utf8'))
    const rows = p.key ? json[p.key] : json
    const field = p.field ?? 'type'
    const shared = p.shared ?? 'shared'
    for (const row of rows ?? []) {
      const name = typeof row === 'string' ? row : row?.[field]
      if (!name) continue
      const prev = byMesh.get(name)
      if (!prev) byMesh.set(name, p.id)
      else if (prev !== firstId && prev !== p.id) byMesh.set(name, shared)
    }
  }
  const meshFallback = config?.meshFallback ?? null

  return (name) => {
    if (name.endsWith('.import') || name.endsWith('.remap')) return 'index'
    const src = impMap.get(name) || name
    if (keep.some((re) => re.test(src) || re.test(name))) return 'index'
    for (const rule of rules) {
      if (rule.imported.some((re) => re.test(name))) return rule.id
      if ((!rule.excludeJson || !src.endsWith('.json')) && rule.match.some((re) => re.test(src))) return rule.id
    }
    if (byMesh.size || meshFallback) {
      const mesh = /^\.godot\/imported\/([^/]+)\.glb-[a-f0-9]+\.scn$/.exec(name)
      if (mesh) return byMesh.get(mesh[1]) || meshFallback || 'index'
    }
    return 'index'
  }
}

async function read(file, buf, dest, length, start) {
  while (length) {
    const { bytesRead } = await file.read(buf, dest, length, start)
    if (!bytesRead) throw new Error('Truncated game pack')
    length -= bytesRead
    dest += bytesRead
    start += bytesRead
  }
}

export async function volumes(file, size, options = {}) {
  const { config = null, classify = null, lighten: lightenOpt = false, baseDir = process.cwd() } = options
  const header = Buffer.alloc(112)
  await read(file, header, 0, Math.min(size, header.length), 0)
  const hasSplit = !!(classify || config?.volumes?.length || config?.plans?.length || config?.meshFallback)
  if (header.toString('ascii', 0, 4) !== 'GDPC' || (!hasSplit && !lightenOpt)) {
    return [{ id: 'index', size, ranges: [{ start: 0, size }] }]
  }
  if (header.readUInt32LE(4) !== 4 || header.readUInt32LE(20) !== 2 || header.readBigUInt64LE(24) !== 112n) {
    throw new Error('Check the Godot Web PCK version and flags before splitting')
  }
  const offset = Number(header.readBigUInt64LE(32))
  if (offset < 112 || offset > size - 4 || size - offset > 16777216) throw new Error('Invalid PCK directory')
  const dir = Buffer.alloc(size - offset)
  await read(file, dir, 0, dir.length, offset)
  const items = [], impMap = new Map()
  let at = 4
  for (let i = 0; i < dir.readUInt32LE(0); i++) {
    const nameSize = dir.readUInt32LE(at)
    const field = at + 4 + nameSize
    const name = dir.toString('utf8', at + 4, field).replace(/\0+$/, '')
    const start = Number(dir.readBigUInt64LE(field)) + 112
    const length = Number(dir.readBigUInt64LE(field + 8))
    if (start < 112 || start + length > offset || dir.readUInt32LE(field + 32) !== 0) {
      throw new Error('Unexpected PCK entry: ' + name)
    }
    items.push({ name, start, length, entry: dir.subarray(at, field + 36), field: field - at })
    at = field + 36
  }
  if (at !== dir.length) throw new Error('Unexpected PCK directory length')
  for (const item of items) {
    if (!item.name.endsWith('.import') || item.length === 0 || item.length > 65536) continue
    const buf = Buffer.allocUnsafe(item.length)
    await read(file, buf, 0, item.length, item.start)
    const src = item.name.slice(0, -7)
    for (const m of buf.toString('utf8').matchAll(/"res:\/\/(\.godot\/imported\/[^"]+)"/g)) {
      impMap.set(m[1], src)
    }
  }
  if (lightenOpt) {
    const capCfg = typeof lightenOpt === 'object' || typeof lightenOpt === 'function' ? lightenOpt : config?.lighten
    for (const item of items) {
      const part = async (pos, length) => {
        const buf = Buffer.allocUnsafe(length)
        await read(file, buf, 0, length, item.start + pos)
        return buf
      }
      const src = impMap.get(item.name) || item.name
      const less = await lighten(item.name, item.length, part, capCfg, src)
      if (!less) continue
      item.length = less.size
      item.parts = less.parts.map((p) => (p.bytes ? { bytes: p.bytes, size: p.bytes.length } : { start: item.start + p.start, size: p.size }))
      item.entry.writeBigUInt64LE(BigInt(less.size), item.field + 8)
      ;(await md5(less.parts, part)).copy(item.entry, item.field + 16)
    }
  }
  const group = classify
    ? (name) => classify(name, impMap.get(name) || name, impMap)
    : hasSplit ? buildClassifier(config, impMap, baseDir) : () => 'index'
  const groups = new Map()
  for (const item of items) {
    const id = group(item.name)
    if (!groups.has(id)) groups.set(id, [])
    groups.get(id).push(item)
  }
  if (!groups.has('index')) throw new Error('PCK split left index volume empty')
  return [...groups].map(([id, files]) => {
    const h = Buffer.from(header), count = Buffer.alloc(4)
    count.writeUInt32LE(files.length)
    const ranges = [{ bytes: h, size: h.length }]
    let position = h.length
    // Preserve export order within each volume and coalesce adjacent reads.
    for (const item of [...files].sort((a, b) => a.start - b.start)) {
      item.entry.writeBigUInt64LE(BigInt(position - h.length), item.field)
      const padded = Math.ceil(item.length / 16) * 16
      const prev = ranges.at(-1)
      if (item.parts) ranges.push(...item.parts, { bytes: Buffer.alloc(padded - item.length), size: padded - item.length })
      else if (prev.start !== undefined && prev.start + prev.size === item.start) prev.size += padded
      else if (padded) ranges.push({ start: item.start, size: padded })
      position += padded
    }
    h.writeBigUInt64LE(BigInt(position), 32)
    const bytes = Buffer.concat([count, ...files.map((f) => f.entry)])
    ranges.push({ bytes, size: bytes.length })
    return { id, size: position + bytes.length, ranges }
  })
}

export async function* blocks(file, volume, chunk) {
  let i = 0, used = 0
  for (let offset = 0; offset < volume.size; offset += chunk) {
    const data = Buffer.allocUnsafe(Math.min(chunk, volume.size - offset))
    for (let dest = 0; dest < data.length;) {
      const r = volume.ranges[i]
      const n = Math.min(data.length - dest, r.size - used)
      if (r.bytes) r.bytes.copy(data, dest, used, used + n)
      else await read(file, data, dest, n, r.start + used)
      used += n
      dest += n
      if (used === r.size) { i++; used = 0 }
    }
    yield data
  }
}
