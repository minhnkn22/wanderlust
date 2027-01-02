// node publish.mjs PAGE PLACE [--days 30] [--lean] [--shared] [--budget MB]: lays a finished page (pack.mjs) where a server hands it out, beside the ones before.
//
//   PLACE/index.html            says which version counts now, and is written last
//   PLACE/v-1a2b3c4d5e6f/       the game: everything of the page but its parts (and shared pieces)
//   PLACE/part-5e6f7a8b9c0d/    each folder (or .pck) of what comes while somebody plays
//   PLACE/p/<20-hex>(.br)       (--shared) content-addressed pack pieces shared across versions
//
// A folder or piece is named after what is in it and never changes. So who has a page open goes on with its own parts while a newer version is laid beside it, and who comes again fetches only
// what actually changed. serve.mjs marks v-*, part-* and p/<hash> immutable.
//
// A version is taken away only so many days after a newer one took its place, and shared pieces in p/ are removed only when no kept version in versions.json still references them.
// What two versions have in common is one file with two names and takes its room once. What else lies in PLACE is left alone.
//
// --lean leaves out every file that lies there packed too: about a third of the room, for a place that is far away or nearly full. serve.mjs hands such a page out, an ordinary file server does not.
import { constants, copyFileSync, cpSync, existsSync, linkSync, mkdirSync, readdirSync, readFileSync, renameSync, rmSync, statSync, writeFileSync } from 'node:fs'
import { createHash } from 'node:crypto'
import { dirname, join, relative, resolve, sep } from 'node:path'
import { pathToFileURL } from 'node:url'
import { brotliCompressSync, brotliDecompressSync } from 'node:zlib'

export const VERSION = /^(?:v|parts|part)-[0-9a-f]{12}$/
export const PIECE = /^[0-9a-f]{20}$/
const PIECE_FILE = /^([a-z0-9_.-]+\.pck\.\d+)(\.br)?$/i

const sha = (bytes) => createHash('sha256').update(bytes).digest()

function mark(folder, names, extra = '') {
  const all = createHash('sha256')
  for (const name of names) all.update(name + '\0').update(sha(readFileSync(join(folder, name))))
  if (extra) all.update(extra)
  return all.digest('hex').slice(0, 12)
}

const files = (folder) => readdirSync(folder, { recursive: true, withFileTypes: true }).filter((f) => f.isFile()).map((f) => relative(folder, join(f.parentPath, f.name)).split(sep).join('/')).sort()

const encodePath = (p) => p.split('/').map((s) => (s ? encodeURIComponent(s) : '')).join('/')

// Group parts/ into immutable content-addressed units: each .pck parcel (with its .br) on its own, and each folder's direct files together.
function groupParts(parts) {
  const groups = new Map()
  for (const f of parts) {
    const rel = f.slice(6) // strip 'parts/'
    const base = rel.endsWith('.br') ? rel.slice(0, -3) : rel
    const isPck = base.endsWith('.pck')
    const slash = rel.lastIndexOf('/')
    const key = isPck ? base : (slash < 0 ? '' : rel.slice(0, slash + 1))
    const local = slash < 0 ? rel : rel.slice(slash + 1)
    let list = groups.get(key)
    if (!list) { list = []; groups.set(key, list) }
    list.push({ src: f, local, isPck })
  }
  return groups
}

function sameParts(a, b) {
  if (a === b) return true
  if (!a || !b || typeof a !== 'object' || typeof b !== 'object') return false
  const ka = Object.keys(a), kb = Object.keys(b)
  return ka.length === kb.length && ka.every((k) => a[k] === b[k])
}

function partFolders(parts) {
  if (!parts) return []
  if (typeof parts === 'string') return [parts]
  return [...new Set(Object.values(parts))]
}

// Move pack pieces into PLACE/p/<20-hex>(.br) keyed by uncompressed content hash so lean
// and full publishes share identical IDs, and rewrite pieces.js to point at ../p/<20-hex>.
function sharePieces(page, place, rest) {
  const byName = new Map()
  for (const f of rest) {
    const m = PIECE_FILE.exec(f)
    if (!m) continue
    const [, name, br] = m
    let entry = byName.get(name)
    if (!entry) { entry = { raw: null, br: null }; byName.set(name, entry) }
    if (br) entry.br = f
    else entry.raw = f
  }
  const shelf = join(place, 'p')
  mkdirSync(shelf, { recursive: true })
  const names = new Map()
  const ids = new Set()
  const copyVerified = (src, dest, expectRawId = null) => {
    const check = () => {
      if (!existsSync(dest)) return false
      if (!expectRawId) return true
      return sha(readFileSync(dest)).toString('hex').startsWith(expectRawId)
    }
    if (!check()) {
      copyFileSync(src, dest + '.new', constants.COPYFILE_FICLONE)
      renameSync(dest + '.new', dest)
      if (!check()) throw new Error(`The copy of ${src} is damaged`)
    }
  }
  for (const [name, entry] of byName) {
    const rawBytes = entry.raw
      ? readFileSync(join(page, entry.raw))
      : brotliDecompressSync(readFileSync(join(page, entry.br)))
    const id = sha(rawBytes).toString('hex').slice(0, 20)
    if (entry.raw) copyVerified(join(page, entry.raw), join(shelf, id), id)
    if (entry.br) copyVerified(join(page, entry.br), join(shelf, id + '.br'))
    names.set(name, '../p/' + id)
    ids.add(id)
  }
  const rawPiecesPath = join(page, 'pieces.js')
  const brPiecesPath = join(page, 'pieces.js.br')
  const listText = existsSync(rawPiecesPath)
    ? readFileSync(rawPiecesPath, 'utf8')
    : existsSync(brPiecesPath)
    ? brotliDecompressSync(readFileSync(brPiecesPath)).toString('utf8')
    : null
  const rewritten = listText === null ? null : listText.replace(/"([a-z0-9_.-]+\.pck\.\d+)"/gi, (_, name) => {
    if (!names.has(name)) throw new Error(`Missing piece ${name}`)
    return JSON.stringify(names.get(name))
  })
  return { rewritten, ids: [...ids].sort() }
}

function parseBudgetBytes(val) {
  if (!val) return 0
  if (typeof val === 'number') return val
  const m = /^(\d+(?:\.\d+)?)\s*(b|kb|mb|mib)?$/i.exec(String(val).trim())
  if (!m) throw new Error(`--budget: expected a byte or MB number, got ${val}`)
  const n = Number(m[1]), u = (m[2] || 'mb').toLowerCase()
  return Math.round(n * (u === 'b' ? 1 : u === 'kb' ? 1e3 : u === 'mib' ? (1 << 20) : 1e6))
}

export function publish(page, place, days = 30, today = Date.now(), lean = false, shared = false, budget = 0) {
  if (!(days >= 0)) throw new Error('--days: a number, please')
  const maxBytes = parseBudgetBytes(budget)
  page = resolve(page)
  place = resolve(place)
  const found = files(page), packed = new Set(found.filter((f) => f.endsWith('.br')))
  const all = lean ? found.filter((f) => !packed.has(f + '.br')) : found
  const parts = all.filter((f) => f.startsWith('parts/'))
  const rest = all.filter((f) => !f.startsWith('parts/') && !f.startsWith('index.html'))
  const html = readFileSync(join(page, 'index.html'), 'utf8')
  if (html.split('<head>').length !== 2) throw new Error('index.html: no head, or two')
  if (maxBytes > 0) {
    // Check first-visit transfer size (preferring .br when present) before writing anything to PLACE.
    const counted = new Set()
    let transfer = brotliCompressSync(html).length
    for (const f of rest) {
      const base = f.endsWith('.br') ? f.slice(0, -3) : f
      if (counted.has(base)) continue
      counted.add(base)
      const pick = packed.has(base + '.br') ? base + '.br' : base
      transfer += statSync(join(page, pick)).size
    }
    if (transfer > maxBytes) {
      throw new Error(`Publish refused: first visit transfers ${(transfer / 1e6).toFixed(2)} MB (budget ${(maxBytes / 1e6).toFixed(2)} MB, ${((transfer - maxBytes) / 1e6).toFixed(2)} MB over)`)
    }
  }
  mkdirSync(place, { recursive: true })
  const book = join(place, 'versions.json')
  const before = existsSync(book) ? JSON.parse(readFileSync(book, 'utf8')) : []

  let sharedInfo = null
  if (shared) sharedInfo = sharePieces(page, place, rest)

  const pageName = 'v-' + mark(page, rest, shared ? 'shared' : '')
  const layPage = (name) => {
    if (existsSync(join(place, name))) return false
    const half = join(place, '.half-' + name)
    rmSync(half, { recursive: true, force: true })
    mkdirSync(half, { recursive: true })
    const prevPage = before.length && before[0].page
    const ownFiles = shared ? rest.filter((f) => !PIECE_FILE.test(f) && !/^pieces\.js(\.br)?$/.test(f)) : rest
    for (const f of ownFiles) {
      const to = join(half, f), whole = join(page, f)
      const old = prevPage && join(place, prevPage, f)
      mkdirSync(dirname(to), { recursive: true })
      if (old && existsSync(old) && statSync(old).size === statSync(whole).size && readFileSync(old).equals(readFileSync(whole))) linkSync(old, to)
      else cpSync(whole, to, { mode: constants.COPYFILE_FICLONE, preserveTimestamps: true })
    }
    if (shared && sharedInfo.rewritten !== null) {
      if (!lean) writeFileSync(join(half, 'pieces.js'), sharedInfo.rewritten)
      if (packed.has('pieces.js.br') || lean) writeFileSync(join(half, 'pieces.js.br'), brotliCompressSync(sharedInfo.rewritten))
    }
    renameSync(half, join(place, name))
    return true
  }

  const freshPage = layPage(pageName)

  const groups = groupParts(parts)
  const partsFolders = {}
  const partsScript = {}
  let freshParts = false
  const prevParts = before.length ? before[0].parts : null
  for (const key of [...groups.keys()].sort()) {
    const items = groups.get(key).sort((a, b) => a.local.localeCompare(b.local))
    const hash = createHash('sha256')
    for (const item of items) hash.update(item.local + '\0').update(sha(readFileSync(join(page, item.src))))
    const folder = 'part-' + hash.digest('hex').slice(0, 12)
    const isPck = items[0].isPck
    partsFolders[key] = folder
    const encKey = encodePath(key)
    const encFile = encodeURIComponent(items[0].local.replace(/\.br$/, ''))
    partsScript[encKey] = isPck ? `../${folder}/${encFile}` : `../${folder}/`
    if (!existsSync(join(place, folder))) {
      freshParts = true
      const half = join(place, '.half-' + folder)
      rmSync(half, { recursive: true, force: true })
      const prevDir = typeof prevParts === 'string' ? join(place, prevParts, isPck ? dirname(key) : key) : (prevParts && prevParts[key] ? join(place, prevParts[key]) : null)
      for (const item of items) {
        const to = join(half, item.local), whole = join(page, item.src)
        const old = prevDir && join(prevDir, item.local)
        mkdirSync(dirname(to), { recursive: true })
        if (old && existsSync(old) && statSync(old).size === statSync(whole).size && readFileSync(old).equals(readFileSync(whole))) linkSync(old, to)
        else cpSync(whole, to, { mode: constants.COPYFILE_FICLONE, preserveTimestamps: true })
      }
      renameSync(half, join(place, folder))
    }
  }

  const now = {
    page: pageName,
    parts: parts.length ? partsFolders : null,
    ...(shared ? { pieces: sharedInfo.ids } : {}),
  }
  const fresh = [freshPage, freshParts]
  const rows = [now, ...before.filter((v) => v.page !== now.page || !sameParts(v.parts, now.parts)).map((v) => ({ ...v, until: v.until ?? new Date(today).toISOString() }))]
  const versions = rows.filter((v) => !v.until || today - Date.parse(v.until) < days * 86400e3)
  const words = html.replace('<head>', `<head>\n<base href="${now.page}/">${now.parts ? `\n<script>window.atumParts = ${JSON.stringify(partsScript)}</script>` : ''}`)
  for (const [name, bytes] of [['versions.json', JSON.stringify(versions, null, 1)], ['index.html.br', brotliCompressSync(words)], ['index.html', words]]) {
    writeFileSync(join(place, '.half-' + name), bytes)
    renameSync(join(place, '.half-' + name), join(place, name))
  }
  const wanted = new Set(versions.flatMap((v) => [v.page, ...partFolders(v.parts)]))
  const gone = readdirSync(place).filter((name) => VERSION.test(name) && !wanted.has(name))
  for (const name of gone) rmSync(join(place, name), { recursive: true })

  // Remove shared pieces from p/ only when no kept version in versions.json references them.
  const pool = join(place, 'p')
  if (existsSync(pool)) {
    const wantedPieces = new Set(versions.flatMap((v) => v.pieces ?? []))
    for (const name of readdirSync(pool)) {
      const base = name.endsWith('.br') ? name.slice(0, -3) : name
      if (!PIECE.test(base) || wantedPieces.has(base)) continue
      rmSync(join(pool, name))
      gone.push('p/' + name)
    }
  }
  return { now, fresh, gone }
}

if (process.argv[1] && import.meta.url === pathToFileURL(resolve(process.argv[1])).href) {
  const args = process.argv.slice(2), at = args.indexOf('--days'), bat = args.indexOf('--budget')
  const { now, fresh, gone } = publish(
    args[0],
    args[1],
    at < 0 ? 30 : Number(args[at + 1]),
    Date.now(),
    args.includes('--lean'),
    args.includes('--shared'),
    bat < 0 ? 0 : args[bat + 1],
  )
  const nParts = now.parts ? Object.keys(now.parts).length : 0
  console.log(`${now.page}${fresh[0] ? ' is new' : ''}, ${nParts ? `${nParts} part groups` : 'no parts'}${fresh[1] ? ' (updated)' : ''}${now.pieces ? `, ${now.pieces.length} shared pieces` : ''}${gone.length ? `; taken away: ${gone.join(' ')}` : ''}`)
}
