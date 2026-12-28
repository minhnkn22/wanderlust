// node publish.mjs PAGE PLACE [--days 30] [--lean]: lays a finished page (pack.mjs) where a server hands it out, beside the ones before.
//
//   PLACE/index.html            says which version counts now, and is written last
//   PLACE/v-1a2b3c4d5e6f/       the game: everything of the page but its parts
//   PLACE/part-5e6f7a8b9c0d/    each folder (or .pck) of what comes while somebody plays
//
// A folder is named after what is in it and never changes. So who has a page open goes on with its own parts while a newer version is laid beside it, and who comes again fetches only the
// folders that actually changed — unchanged stretches, scans and parcels keep their exact address and stay cached. serve.mjs tells a browser that it need not ask for these files a second time.
//
// A version is taken away only so many days after a newer one took its place, because nobody can know who still has it open: they would drive to where the road is and find it gone. What two
// versions have in common is one file with two names and takes its room once. What else lies in PLACE is left alone.
//
// --lean leaves out every file that lies there packed too: about a third of the room, for a place that is far away or nearly full. serve.mjs hands such a page out, an ordinary file server does not.
import { constants, cpSync, existsSync, linkSync, mkdirSync, readdirSync, readFileSync, renameSync, rmSync, statSync, writeFileSync } from 'node:fs'
import { createHash } from 'node:crypto'
import { dirname, join, relative, resolve, sep } from 'node:path'
import { pathToFileURL } from 'node:url'
import { brotliCompressSync } from 'node:zlib'

export const VERSION = /^(?:v|parts|part)-[0-9a-f]{12}$/

function mark(folder, names) {
  const all = createHash('sha256')
  for (const name of names) all.update(name + '\0').update(createHash('sha256').update(readFileSync(join(folder, name))).digest())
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

export function publish(page, place, days = 30, today = Date.now(), lean = false) {
  if (!(days >= 0)) throw new Error('--days: a number, please')
  page = resolve(page)
  place = resolve(place)
  const found = files(page), packed = new Set(found.filter((f) => f.endsWith('.br')))
  const all = lean ? found.filter((f) => !packed.has(f + '.br')) : found, parts = all.filter((f) => f.startsWith('parts/')), rest = all.filter((f) => !f.startsWith('parts/') && !f.startsWith('index.html'))
  const html = readFileSync(join(page, 'index.html'), 'utf8')
  if (html.split('<head>').length !== 2) throw new Error('index.html: no head, or two')
  mkdirSync(place, { recursive: true })
  const book = join(place, 'versions.json')
  const before = existsSync(book) ? JSON.parse(readFileSync(book, 'utf8')) : []

  const layPage = (name) => {
    if (existsSync(join(place, name))) return false
    const half = join(place, '.half-' + name)
    rmSync(half, { recursive: true, force: true })
    const prevPage = before.length && before[0].page
    for (const f of rest) {
      const to = join(half, f), whole = join(page, f)
      const old = prevPage && join(place, prevPage, f)
      mkdirSync(dirname(to), { recursive: true })
      if (old && existsSync(old) && statSync(old).size === statSync(whole).size && readFileSync(old).equals(readFileSync(whole))) linkSync(old, to)
      else cpSync(whole, to, { mode: constants.COPYFILE_FICLONE, preserveTimestamps: true })
    }
    renameSync(half, join(place, name))
    return true
  }

  const pageName = 'v-' + mark(page, rest)
  const freshPage = layPage(pageName)

  const groups = groupParts(parts)
  const partsFolders = {}
  const partsScript = {}
  let freshParts = false
  const prevParts = before.length ? before[0].parts : null
  for (const key of [...groups.keys()].sort()) {
    const items = groups.get(key).sort((a, b) => a.local.localeCompare(b.local))
    const hash = createHash('sha256')
    for (const item of items) hash.update(item.local + '\0').update(createHash('sha256').update(readFileSync(join(page, item.src))).digest())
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

  const now = { page: pageName, parts: parts.length ? partsFolders : null }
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
  return { now, fresh, gone }
}

if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  const args = process.argv.slice(2), at = args.indexOf('--days')
  const { now, fresh, gone } = publish(args[0], args[1], at < 0 ? 30 : Number(args[at + 1]), Date.now(), args.includes('--lean'))
  const nParts = now.parts ? Object.keys(now.parts).length : 0
  console.log(`${now.page}${fresh[0] ? ' is new' : ''}, ${nParts ? `${nParts} part groups` : 'no parts'}${fresh[1] ? ' (updated)' : ''}${gone.length ? `; taken away: ${gone.join(' ')}` : ''}`)
}
