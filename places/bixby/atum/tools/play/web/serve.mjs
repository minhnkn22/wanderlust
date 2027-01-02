// node serve.mjs FOLDER [--port 8020] [--host 127.0.0.1]: hands out a page that Godot exported for the browser, packed files first (pack.mjs). The game runs on the visitor's computer:
// this only sends files. It listens on this computer alone unless told otherwise; `tailscale serve --bg --https=8450 http://127.0.0.1:8020` shows it to a private network.
import { createServer } from 'node:http'
import { closeSync, createReadStream, existsSync, fstatSync, openSync, realpathSync, statSync } from 'node:fs'
import { extname, join, resolve, sep } from 'node:path'
import { pipeline } from 'node:stream'
import { pathToFileURL } from 'node:url'
import { createBrotliDecompress } from 'node:zlib'
import { PIECE, VERSION } from './publish.mjs'

const STREAM_HIGH_WATER_MARK = 256 * 1024
const KINDS = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.wasm': 'application/wasm', '.png': 'image/png', '.json': 'application/json', '.txt': 'text/plain; charset=utf-8', '.css': 'text/css; charset=utf-8', '.woff2': 'font/woff2', '.webp': 'image/webp', '.jpg': 'image/jpeg', '.mp4': 'video/mp4' }

// "gzip, br;q=0" names br to refuse it, and * stands for whatever is not named.
export function takes(said = '', kind) {
  const all = new Map(said.toLowerCase().split(',').map((one) => { const [name, ...more] = one.split(';').map((w) => w.trim()); return [name, Number(more.find((w) => w.startsWith('q='))?.slice(2) ?? 1)] }))
  return (all.get(kind) ?? all.get('*') ?? 0) > 0
}

// "bytes=0-99", "bytes=100-" or "bytes=-50" of so many bytes, as [first, last]. null: all of it, false: nothing there. A film is asked for like this, and Safari plays none without.
export function part(said, size) {
  const [, a, b] = /^bytes=(\d*)-(\d*)$/.exec(said ?? '') ?? []
  if (a === undefined || (!a && !b)) return null
  const first = a ? Number(a) : Math.max(size - Number(b), 0), last = a && b ? Math.min(Number(b), size - 1) : size - 1
  if (a && b && Number(b) < Number(a)) return null
  return first <= last && first < size ? [first, last] : false
}

function isImmutable(relPath) {
  const parts = relPath.split(sep)
  if (parts.slice(0, -1).some((one) => VERSION.test(one))) return true
  return parts.length >= 2 && parts.at(-2) === 'p' && PIECE.test(parts.at(-1))
}

export function handler(folder) {
  const root = realpathSync(folder)
  return (ask, answer) => {
    if (ask.method !== 'GET' && ask.method !== 'HEAD') return answer.writeHead(405).end()
    let file
    try {
      const { pathname, search } = new URL(ask.url, 'http://x')
      file = join(root, decodeURIComponent(pathname))
      // A page laid with --lean has the packed file alone.
      file = existsSync(file) || !existsSync(file + '.br') ? realpathSync(file) : realpathSync(file + '.br').slice(0, -3)
      // More than one game may lie in the place, each in a folder with a page of its own.
      if ((file === root || file.startsWith(root + sep)) && existsSync(file) && statSync(file).isDirectory()) {
        file = realpathSync(join(file, 'index.html'))
        // Without the stroke at its end a page looks for its files one folder too high.
        if (!pathname.endsWith('/')) return answer.writeHead(302, { location: `./${pathname.split('/').at(-1)}/${search}` }).end()
      }
      if (!file.startsWith(root + sep)) throw 0
    } catch { return answer.writeHead(404).end() }
    // Opened once: what is told about a file and what is sent of it are one and the same, even if a new page takes its name meanwhile.
    const open = (name) => {
      try {
        const path = realpathSync(name)
        return path.startsWith(root + sep) && statSync(path).isFile() ? openSync(path) : null
      } catch { return null }
    }
    let from = takes(ask.headers['accept-encoding'], 'br') ? open(file + '.br') : null
    const packed = from !== null
    from ??= open(file)
    // Who does not take packed files, where nothing else lies, gets it unpacked on the way.
    const unpack = from === null && (from = open(file + '.br')) !== null
    if (from === null) return answer.writeHead(404).end()
    const { size, mtimeMs } = fstatSync(from)
    // The names stay the same from one build to the next, so a browser asks each time whether its copy still holds, and gets no bytes if it does. Versioned folders and shared p/<hash> pieces never change.
    const mark = `"${unpack ? 'u' : ''}${size.toString(36)}-${Math.floor(mtimeMs).toString(36)}"`
    const heads = {
      'content-type': KINDS[extname(file)] ?? 'application/octet-stream',
      'cache-control': isImmutable(file.slice(root.length + 1)) ? 'public, max-age=31536000, immutable' : 'no-cache',
      etag: mark,
      vary: 'accept-encoding',
      'x-content-type-options': 'nosniff',
    }
    if (ask.headers['if-none-match'] === mark) { closeSync(from); return answer.writeHead(304, heads).end() }
    // Parts are only of files that lie there as they are.
    const plain = !unpack && !packed
    const some = plain && ask.method === 'GET' && (ask.headers['if-range'] ?? mark) === mark ? part(ask.headers.range, size) : null
    if (plain) heads['accept-ranges'] = 'bytes'
    if (some === false) { closeSync(from); return answer.writeHead(416, { ...heads, 'content-range': `bytes */${size}` }).end() }
    if (some) {
      const [start, end] = some
      answer.writeHead(206, { ...heads, 'content-length': end - start + 1, 'content-range': `bytes ${start}-${end}/${size}` })
      return pipeline(createReadStream(null, { fd: from, start, end }), answer, () => {})
    }
    answer.writeHead(200, { ...heads, ...(unpack ? {} : { 'content-length': size }), ...(packed ? { 'content-encoding': 'br' } : {}) })
    if (ask.method === 'HEAD') { closeSync(from); return answer.end() }
    pipeline([createReadStream(null, { fd: from, highWaterMark: STREAM_HIGH_WATER_MARK }), ...(unpack ? [createBrotliDecompress()] : []), answer], () => {})
  }
}

if (process.argv[1] && import.meta.url === pathToFileURL(resolve(process.argv[1])).href) {
  const args = process.argv.slice(2)
  const told = (name, otherwise) => (args.includes(name) ? args[args.indexOf(name) + 1] : otherwise)
  const port = Number(told('--port', 8020)), host = told('--host', '127.0.0.1')
  const server = createServer(handler(args[0]))
  server.keepAliveTimeout = 30000
  server.listen(port, host, () => console.log(`http://${host}:${port}/`))
}
