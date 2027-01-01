// node pack.mjs FOLDER: lays a Brotli copy (.br) beside every file of a page that gets smaller by it, for serve.mjs or any server that knows them. Files that have not changed keep theirs.
// The game itself is cut into pieces before that, and pieces.js tells steady.js which: over a line that breaks a file of a hundred megabytes never arrives.
import { readdirSync, readFileSync, statSync, utimesSync, writeFileSync, rmSync, existsSync } from 'node:fs'
import { join } from 'node:path'
import { brotliCompress, constants as z } from 'node:zlib'
import { promisify } from 'node:util'
import { own, owned } from './own.mjs'

const folder = process.argv[2]
const squeeze = promisify(brotliCompress)
const LARGE = 16 << 20
const list = {}
for (const pack of ['index.pck', 'boot.pck']) {
  const esc = pack.replace('.', '\\.')
  if (existsSync(join(folder, pack))) {
    for (const f of readdirSync(folder)) if (new RegExp(`^${esc}\\.\\d\\d(\\.br)?$`).test(f)) rmSync(join(folder, f))
    const all = readFileSync(join(folder, pack))
    for (let i = 0; i * LARGE < all.length; i++) writeFileSync(join(folder, `${pack}.${String(i).padStart(2, '0')}`), all.subarray(i * LARGE, (i + 1) * LARGE))
    rmSync(join(folder, pack))
  }
  const cut = readdirSync(folder).filter((f) => new RegExp(`^${esc}\\.\\d\\d$`).test(f)).sort()
  if (cut.length) list[pack] = cut.map((f) => [f, statSync(join(folder, f)).size])
}
// The packs are not held twice while the game starts.
const engine = join(folder, 'index.js')
if (existsSync(engine)) {
  const before = readFileSync(engine, 'utf8')
  if (before.includes('GodotFS') && !owned(before)) writeFileSync(engine, own(before, ['index.pck', 'boot.pck']))
}
// The sound that goes on when a picture comes late.
const player = join(folder, 'index.audio.worklet.js')
if (existsSync(player)) {
  const bridge = readFileSync(new URL('bridge.js', import.meta.url), 'utf8'), own = readFileSync(player, 'utf8')
  if (!own.startsWith(bridge)) writeFileSync(player, bridge + own)
}
for (const f of ['index.wasm', 'programs.json']) if (existsSync(join(folder, f))) list[f] = [[f, statSync(join(folder, f)).size]]
writeFileSync(join(folder, 'pieces.js'), `window.atumPieces = ${JSON.stringify(list)}\n`)
const files = readdirSync(folder, { recursive: true, withFileTypes: true }).filter((f) => f.isFile()).map((f) => join(f.parentPath, f.name))
for (const f of files) if (f.endsWith('.br') && !existsSync(f.slice(0, -3))) rmSync(f)
let plain = 0, packed = 0
const one = async (file) => {
  const { size, mtime } = statSync(file)
  plain += size
  const to = file + '.br'
  if (!existsSync(to) || statSync(to).mtimeMs !== mtime.getTime()) {
    // Nine is within some hundredths of the best and thirty times as fast.
    const out = await squeeze(readFileSync(file), { params: { [z.BROTLI_PARAM_QUALITY]: 9, [z.BROTLI_PARAM_LGWIN]: 24, [z.BROTLI_PARAM_SIZE_HINT]: size } })
    writeFileSync(to, out)
    utimesSync(to, mtime, mtime)
  }
  const less = statSync(to).size
  packed += Math.min(size, less)
  return [file.slice(folder.length + 1), less]
}
const todo = files.filter((f) => !f.endsWith('.br'))
const rows = []
await Promise.all([0, 1, 2].map(async () => { while (todo.length) rows.push(await one(todo.pop())) }))
const first = rows.filter(([name]) => !name.startsWith('parts/')).reduce((a, [, n]) => a + n, 0)
console.log(`${(plain / 1e6).toFixed(0)} MB travel as ${(packed / 1e6).toFixed(0)}: ${(first / 1e6).toFixed(0)} before the game begins, the rest on the way`)
