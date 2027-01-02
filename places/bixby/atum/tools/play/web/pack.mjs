// node pack.mjs FOLDER [--mobile] [--volumes FILE] [--lighten] [--no-lighten] [--lean]
//                      [--plain-scripts] [--budget MB] [--vram-budget MB] [--coverage FILE] [--min-texture PX]
// Cuts packs into BOM-safe pieces (16 MiB desktop, 1 MiB --mobile), optionally unpacks
// compressed .gdc scripts when that makes Brotli smaller (--plain-scripts), optionally shrinks
// textures least-coverage-first to fit transfer/VRAM budgets (--budget/--vram-budget/--coverage),
// optionally splits chapter volumes and lightens mobile textures (regions.mjs / lighten.mjs),
// patches Godot 4.7.2's index.js (own.mjs, heap.mjs, trackFailures, connectAudio, serializeSync), prepends
// bridge.js to the audio worklet, and incrementally writes Brotli (.br) copies.
import { readdirSync, readFileSync, statSync, utimesSync, writeFileSync, rmSync, existsSync } from 'node:fs'
import { open } from 'node:fs/promises'
import { join, resolve } from 'node:path'
import { pathToFileURL } from 'node:url'
import { brotliCompress, constants as z } from 'node:zlib'
import { promisify } from 'node:util'
import { own, owned } from './own.mjs'
import { NEW_HEAP_STEP, patchHeap } from './heap.mjs'
import { fitPackBudget, plainScripts as unpackPlainScripts } from './lighten.mjs'
import { blocks, loadConfig, volumes as splitVolumes } from './regions.mjs'

const squeeze = promisify(brotliCompress)
export const LARGE = 16 << 20
export const MOBILE_CHUNK = 1 << 20

const PROGRESS = '\n\t\t\t\tonloadprogress(reader, controller).then('
const PROGRESS_FIXED = '\n\t\t\t\treturn onloadprogress(reader, controller).then('
const AUDIO = 'GodotAudio.ctx=ctx;'
const AUDIO_HOOK = 'window.atumAudio?.(ctx);'
const SYNC = 'sync:function(){if(GodotFS._syncing){GodotRuntime.error("Already syncing!");return Promise.resolve()}GodotFS._syncing=true;return new Promise(function(resolve,reject){FS.syncfs(false,function(error){if(error){GodotRuntime.error(`Failed to save IDB file system: ${error.message}`)}GodotFS._syncing=false;resolve(error)})})}'
// A synchronous callback (no mounts) or exception must also release the queue.
// All callers wait for the drain and see the first failure, even if a retry succeeds.
const SYNC_FIXED = `sync:function(){
  if(GodotFS._syncing){GodotFS._again=true;return GodotFS._pending}
  GodotFS._syncing=true;
  let finish,failed;
  const pending=GodotFS._pending=new Promise(resolve=>{finish=resolve});
  function done(error){
    if(error){
      failed=failed||error;
      GodotRuntime.error("Failed to save IDB file system: "+(error.message||error))
    }
    if(GodotFS._again){GodotFS._again=false;run();return}
    GodotFS._syncing=false;
    GodotFS._pending=null;
    finish(failed||error)
  }
  function run(){try{FS.syncfs(false,done)}catch(error){done(error)}}
  run();
  return pending
}`
const COPY_FS = 'Module["copyToFS"]=GodotFS.copy_to_fs;'
const COPY_FS_FIXED = 'Module["copyToFS"]=GodotFS.copy_to_fs;if(typeof window!=="undefined")window.atumSyncFS=()=>GodotFS.sync();'

// shelf.js reads a piece synchronously as x-user-defined text. Browsers take a leading
// UTF-16 or UTF-8 BOM for another encoding regardless of MIME type and corrupt the piece.
export const hasBom = (b) =>
  (b.length >= 2 && ((b[0] === 0xff && b[1] === 0xfe) || (b[0] === 0xfe && b[1] === 0xff))) ||
  (b.length >= 3 && b[0] === 0xef && b[1] === 0xbb && b[2] === 0xbf)

// Shrink the piece size in 4 KiB steps until no piece starts with a BOM.
// Keeping every piece except the last the same size lets shelf.js seek by division.
export function chooseChunk(bytes, startChunk = LARGE) {
  for (let chunk = startChunk; chunk >= 4096; chunk -= 4096) {
    let bad = false
    for (let at = 0; at < bytes.length; at += chunk) {
      if (hasBom(bytes.subarray(at, Math.min(bytes.length, at + 3)))) { bad = true; break }
    }
    if (!bad) return chunk
  }
  throw new Error('Could not find a BOM-free piece size')
}

export const tracked = (js) => js.includes(PROGRESS_FIXED)

// Godot 4.7.2's progress wrapper discards the read promise, leaving startGame pending
// forever when a stream breaks. Returning it lets ReadableStream propagate failures.
export function trackFailures(js) {
  if (js.split(PROGRESS).length !== 2) throw new Error('Check the Godot Web progress wrapper for this template')
  return js.replace(PROGRESS, PROGRESS_FIXED)
}

export const connectedAudio = (js) => js.includes(AUDIO + AUDIO_HOOK)

// Hand the shell Godot's AudioContext so it can unlock sound inside a user gesture
// on phones and desktops without opening a second context.
export function connectAudio(js) {
  if (js.split(AUDIO).length !== 2) throw new Error('Check the Godot Web AudioContext setup for this template')
  return js.replace(AUDIO, AUDIO + AUDIO_HOOK)
}

export const syncedFS = (js) => js.includes(SYNC_FIXED) && js.includes(COPY_FS_FIXED)

// Godot 4.7.2 drops a second GodotFS.sync() while one is running ("Already syncing!")
// and hides GodotFS inside its closure. Queue one follow-up sync and expose window.atumSyncFS.
export function serializeSync(js) {
  if (syncedFS(js)) return js
  if (js.split(SYNC).length !== 2) throw new Error('Check GodotFS.sync for this Web template')
  js = js.replace(SYNC, SYNC_FIXED)
  if (js.split(COPY_FS).length !== 2) throw new Error('Check Module["copyToFS"] for this Web template')
  return js.replace(COPY_FS, COPY_FS_FIXED)
}

export function patchEngine(js, { names = ['index.pck', 'boot.pck'], temporary = null } = {}) {
  if (js.includes('GodotFS') && !owned(js)) js = own(js, names, temporary)
  if (js.includes('GodotFS') && /\bFS\.syncfs\(/.test(js)) js = serializeSync(js)
  if (js.includes('onloadprogress(') && !tracked(js)) js = trackFailures(js)
  if (js.includes('GodotAudio') && !connectedAudio(js)) js = connectAudio(js)
  if (js.includes('_emscripten_resize_heap') && !js.includes(NEW_HEAP_STEP)) js = patchHeap(js)
  return js
}

function escapeRe(s) { return s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&') }

async function writeVolumePieces(folder, file, volume, startChunk) {
  const esc = escapeRe(`${volume.id}.pck`)
  for (const f of readdirSync(folder)) if (new RegExp(`^${esc}\\.\\d+(\\.br)?$`).test(f)) rmSync(join(folder, f))
  for (let chunk = startChunk; chunk >= 4096; chunk -= 4096) {
    const pieces = []
    let again = false
    for await (const buf of blocks(file, volume, chunk)) {
      if (hasBom(buf)) { again = true; break }
      const name = `${volume.id}.pck.${String(pieces.length).padStart(2, '0')}`
      writeFileSync(join(folder, name), buf)
      pieces.push([name, buf.length])
    }
    if (!again) return pieces
    for (const [name] of pieces) rmSync(join(folder, name), { force: true })
  }
  throw new Error(`Could not find a BOM-free piece size for ${volume.id}.pck`)
}

function parseByteBudget(val) {
  if (val === null || val === undefined || val === false) return 0
  if (typeof val === 'number') return val
  const s = String(val).trim()
  const m = /^(\d+(?:\.\d+)?)\s*(b|kb|mb|mib)?$/i.exec(s)
  if (!m) throw new Error(`Invalid byte budget: ${val}`)
  const n = Number(m[1])
  const unit = (m[2] || 'mb').toLowerCase()
  if (unit === 'b') return Math.round(n)
  if (unit === 'kb') return Math.round(n * 1e3)
  if (unit === 'mib') return Math.round(n * (1 << 20))
  return Math.round(n * 1e6)
}

export async function pack(folder, options = {}) {
  // A lean export has no originals. The stale .br cleanup below would erase the game.
  if (existsSync(join(folder, 'pieces.js.br')) && !existsSync(join(folder, 'pieces.js')) && !existsSync(join(folder, 'index.pck'))) {
    throw new Error('Cannot repack a lean export. Export the game again first.')
  }
  const mobile = !!options.mobile
  const lean = !!options.lean
  const chunk = options.chunk ?? (mobile ? MOBILE_CHUNK : LARGE)
  const loaded = options.volumesConfig ? loadConfig(options.volumesConfig) : null
  const config = options.config ?? loaded?.config ?? null
  const baseDir = options.baseDir ?? loaded?.baseDir ?? process.cwd()
  const lightenOpt = options.lighten !== undefined ? options.lighten : (mobile ? (config?.lighten ?? true) : false)
  const wantPlainScripts = !!options.plainScripts
  const transferBudget = parseByteBudget(options.budget)
  const vramBudget = parseByteBudget(options.vramBudget)
  const coverage = typeof options.coverage === 'string'
    ? JSON.parse(readFileSync(resolve(options.coverage), 'utf8'))
    : (options.coverage ?? null)
  const minTexture = options.minTexture ?? 64
  const brQuality = options.brotliQuality ?? (mobile ? 5 : 9)
  const compressBinary = (buf) => squeeze(buf, {
    params: {
      [z.BROTLI_PARAM_QUALITY]: brQuality,
      [z.BROTLI_PARAM_LGWIN]: 24,
      [z.BROTLI_PARAM_SIZE_HINT]: buf.length,
    },
  })
  const list = {}
  const volumeMap = {}
  let plainScriptStats = null
  let budgetStats = null

  const indexPath = join(folder, 'index.pck')
  if (existsSync(indexPath) && (wantPlainScripts || transferBudget > 0 || vramBudget > 0)) {
    let pckBuf = readFileSync(indexPath)
    let dirty = false
    if (wantPlainScripts) {
      const unpacked = unpackPlainScripts(pckBuf)
      if (unpacked.count > 0) {
        const [origBr, plainBr] = await Promise.all([compressBinary(pckBuf), compressBinary(unpacked.buffer)])
        const kept = plainBr.length < origBr.length
        plainScriptStats = {
          tried: true,
          kept,
          scripts: unpacked.count,
          beforeBr: origBr.length,
          afterBr: plainBr.length,
          savedBr: origBr.length - plainBr.length,
        }
        if (kept) { pckBuf = unpacked.buffer; dirty = true }
      } else {
        plainScriptStats = { tried: true, kept: false, scripts: 0, beforeBr: 0, afterBr: 0, savedBr: 0 }
      }
    }
    if (transferBudget > 0 || vramBudget > 0) {
      const fit = await fitPackBudget(pckBuf, {
        transferBudget,
        vramBudget,
        coverage,
        minSize: minTexture,
        keep: options.keepTextures ?? [],
        compress: compressBinary,
        label: 'index.pck',
      })
      budgetStats = { brSize: fit.brSize, vram: fit.vram, shrunk: fit.shrunk }
      if (fit.shrunk.length > 0) { pckBuf = fit.buffer; dirty = true }
    }
    if (dirty) writeFileSync(indexPath, pckBuf)
  }
  const useRegions = existsSync(indexPath) && (config || options.classify || lightenOpt)
  if (useRegions) {
    const size = statSync(indexPath).size
    const file = await open(indexPath)
    try {
      const vols = await splitVolumes(file, size, { config, classify: options.classify, lighten: lightenOpt, baseDir })
      for (const vol of vols) {
        const pieces = await writeVolumePieces(folder, file, vol, chunk)
        if (vol.id === 'index') list['index.pck'] = pieces
        else volumeMap[vol.id] = pieces
      }
    } finally { await file.close() }
    rmSync(indexPath)
  }

  for (const name of (useRegions ? ['boot.pck'] : ['index.pck', 'boot.pck'])) {
    const esc = name.replace('.', '\\.')
    if (existsSync(join(folder, name))) {
      for (const f of readdirSync(folder)) if (new RegExp(`^${esc}\\.\\d+(\\.br)?$`).test(f)) rmSync(join(folder, f))
      const all = readFileSync(join(folder, name))
      const step = chooseChunk(all, chunk)
      for (let i = 0; i * step < all.length; i++) {
        writeFileSync(join(folder, `${name}.${String(i).padStart(2, '0')}`), all.subarray(i * step, (i + 1) * step))
      }
      rmSync(join(folder, name))
    }
    const cut = readdirSync(folder).filter((f) => new RegExp(`^${esc}\\.\\d+$`).test(f))
      .sort((a, b) => Number(a.slice(name.length + 1)) - Number(b.slice(name.length + 1)))
    if (cut.length) list[name] = cut.map((f) => [f, statSync(join(folder, f)).size])
  }

  const volumeIds = Object.keys(volumeMap)
  const volPrefix = config?.volumePrefix ?? options.volumePrefix ?? '/tmp/atum-'
  const temporary = options.temporary ?? (volumeIds.length || config ? new RegExp(`^${escapeRe(volPrefix)}[\\w-]+\\.pck$`) : null)

  // Patch Godot's engine wrapper once; leave unchanged files untouched so .br mtimes hold.
  const engine = join(folder, 'index.js')
  if (existsSync(engine)) {
    const before = readFileSync(engine, 'utf8')
    const after = patchEngine(before, { temporary })
    if (after !== before) writeFileSync(engine, after)
  }
  // The sound that goes on when a picture comes late.
  const player = join(folder, 'index.audio.worklet.js')
  if (existsSync(player)) {
    const bridge = readFileSync(new URL('bridge.js', import.meta.url), 'utf8'), existing = readFileSync(player, 'utf8')
    if (!existing.startsWith(bridge)) writeFileSync(player, bridge + existing)
  }
  for (const f of ['index.wasm', 'programs.json']) if (existsSync(join(folder, f))) list[f] = [[f, statSync(join(folder, f)).size]]
  const piecesLines = [`window.atumPieces = ${JSON.stringify(list)}`]
  if (volumeIds.length) piecesLines.push(`window.atumVolumes = ${JSON.stringify(volumeMap)}`)
  writeFileSync(join(folder, 'pieces.js'), piecesLines.join('\n') + '\n')

  const files = readdirSync(folder, { recursive: true, withFileTypes: true }).filter((f) => f.isFile()).map((f) => join(f.parentPath, f.name))
  for (const f of files) if (f.endsWith('.br') && !existsSync(f.slice(0, -3))) rmSync(f)
  let plain = 0, packed = 0
  const one = async (file) => {
    const { size, mtime } = statSync(file)
    plain += size
    const to = file + '.br'
    if (!existsSync(to) || statSync(to).mtimeMs !== mtime.getTime()) {
      // Nine for scripts/WASM, five for large binary pieces when --mobile.
      const isText = file.endsWith('.js') || file.endsWith('.html') || file.endsWith('.json') || file.endsWith('.txt')
      const highRatio = !mobile || isText || file.endsWith('.wasm')
      const out = await squeeze(readFileSync(file), {
        params: {
          [z.BROTLI_PARAM_QUALITY]: highRatio ? 9 : 5,
          [z.BROTLI_PARAM_LGWIN]: 24,
          [z.BROTLI_PARAM_SIZE_HINT]: size,
          ...(isText ? { [z.BROTLI_PARAM_MODE]: z.BROTLI_MODE_TEXT } : {}),
        },
      })
      writeFileSync(to, out)
      utimesSync(to, mtime, mtime)
    }
    const less = statSync(to).size
    packed += Math.min(size, less)
    if (lean && !file.endsWith('index.html')) rmSync(file)
    return [file.slice(folder.length + 1), less]
  }
  const todo = files.filter((f) => !f.endsWith('.br'))
  const rows = []
  await Promise.all([0, 1, 2].map(async () => { while (todo.length) rows.push(await one(todo.pop())) }))
  const first = rows.filter(([name]) => !name.startsWith('parts/')).reduce((a, [, n]) => a + n, 0)
  return { list, volumes: volumeMap, plain, packed, first, plainScripts: plainScriptStats, budget: budgetStats }
}

if (process.argv[1] && import.meta.url === pathToFileURL(resolve(process.argv[1])).href) {
  const args = process.argv.slice(2)
  const folder = args.find((a) => !a.startsWith('--'))
  const opt = (flag) => (args.includes(flag) ? args[args.indexOf(flag) + 1] : null)
  const mobile = args.includes('--mobile')
  const lighten = args.includes('--no-lighten') ? false : args.includes('--lighten') ? true : undefined
  const { plain, packed, first, plainScripts: ps, budget: bs } = await pack(folder, {
    mobile,
    lean: args.includes('--lean'),
    volumesConfig: opt('--volumes'),
    lighten,
    plainScripts: args.includes('--plain-scripts'),
    budget: opt('--budget'),
    vramBudget: opt('--vram-budget'),
    coverage: opt('--coverage'),
    minTexture: opt('--min-texture') ? Number(opt('--min-texture')) : undefined,
  })
  if (ps?.tried) console.log(`plain-scripts: ${ps.scripts} script(s), ${ps.kept ? `kept (-${ps.savedBr} B .br)` : `original smaller (${ps.beforeBr} <= ${ps.afterBr} B .br)`}`)
  if (bs?.shrunk?.length) console.log(`budget: shrunk ${bs.shrunk.length} texture step(s) to fit (${(bs.brSize / 1e6).toFixed(2)} MB .br)`)
  console.log(`${(plain / 1e6).toFixed(0)} MB travel as ${(packed / 1e6).toFixed(0)}: ${(first / 1e6).toFixed(0)} before the game begins, the rest on the way`)
}
