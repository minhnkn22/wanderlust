// Bake a full-detail tree into a browser tree: simplified trunk, foliage
// cluster cards with colour and normal atlases, and a far stand-in.
//
//   node art/trees/bake.mjs jacaranda [--source DIR] [--keep]
//
// Inputs are pinned in art/trees/inputs.json and verified by SHA-256. They
// are fetched into DIR (default: a new directory under the system temp
// directory, removed afterwards unless --keep). Needs npm dependencies,
// Chromium for Playwright (CHROMIUM_PATH) and Python 3 with Pillow.
import { chromium } from 'playwright'
import { createServer } from 'node:http'
import { createHash } from 'node:crypto'
import { deflateSync } from 'node:zlib'
import { execFileSync } from 'node:child_process'
import {
  createReadStream,
  createWriteStream,
  existsSync,
  mkdirSync,
  mkdtempSync,
  readFileSync,
  rmSync,
  statSync,
  writeFileSync,
} from 'node:fs'
import { tmpdir } from 'node:os'
import { dirname, join, normalize, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import { pipeline } from 'node:stream/promises'
import { Readable } from 'node:stream'

const here = dirname(fileURLToPath(import.meta.url)),
  root = resolve(here, '../..')
const inputs = JSON.parse(readFileSync(join(here, 'inputs.json'), 'utf8'))
const args = process.argv.slice(2),
  id = args.find((a) => !a.startsWith('--')),
  tree = inputs.trees[id]
if (!tree) throw Error('Usage: node art/trees/bake.mjs <' + Object.keys(inputs.trees).join('|') + '>')
const given = args.includes('--source') && args[args.indexOf('--source') + 1]
const source = given ? resolve(given) : mkdtempSync(join(tmpdir(), 'wanderlust-tree-'))
const keep = args.includes('--keep') || !!given
if (source.startsWith(root + '/')) throw Error('Keep sources outside the repository')
const work = mkdtempSync(join(tmpdir(), 'wanderlust-bake-'))
// Scratch never outlives the run, whether it ends well or not.
process.on('exit', () => {
  rmSync(work, { recursive: true, force: true })
  if (!keep) rmSync(source, { recursive: true, force: true })
})

const sha = (file) =>
  new Promise((ok, fail) => {
    const h = createHash('sha256')
    createReadStream(file)
      .on('data', (d) => h.update(d))
      .on('end', () => ok(h.digest('hex')))
      .on('error', fail)
  })
for (const f of tree.files) {
  const file = join(source, f.path)
  if (!existsSync(file)) {
    mkdirSync(dirname(file), { recursive: true })
    console.log('fetch', f.url)
    const res = await fetch(f.url)
    if (!res.ok) throw Error(res.status + ' ' + f.url)
    await pipeline(Readable.fromWeb(res.body), createWriteStream(file))
  }
  const got = await sha(file)
  if (got !== f.sha256 || statSync(file).size !== f.bytes)
    throw Error('Pinned input changed: ' + f.path + ' ' + got)
}

const types = { js: 'text/javascript', json: 'application/json', gltf: 'model/gltf+json', jpg: 'image/jpeg', wasm: 'application/wasm' }
const mounts = [
  ['/three/', join(root, 'node_modules/three/')],
  ['/meshopt/', join(root, 'node_modules/meshoptimizer/')],
  ['/art/', here + '/'],
  ['/src/', source + '/'],
]
const html = `<!doctype html><script type="importmap">{"imports":{
  "three":"/three/build/three.module.js","three/addons/":"/three/examples/jsm/","meshopt/":"/meshopt/"}}</script>
  <body><script type="module" src="/art/page.js"></script>`
const server = createServer((req, res) => {
  const url = decodeURIComponent(req.url.split('?')[0])
  if (req.method === 'POST' && url.startsWith('/out/')) {
    const name = url.slice(5)
    if (!/^[\w.]+$/.test(name)) return res.writeHead(400).end()
    return pipeline(req, createWriteStream(join(work, name))).then(
      () => res.writeHead(200).end('ok'),
      () => res.writeHead(500).end(),
    )
  }
  if (url === '/') return res.writeHead(200, { 'Content-Type': 'text/html' }).end(html)
  for (const [prefix, dir] of mounts)
    if (url.startsWith(prefix)) {
      const file = normalize(join(dir, url.slice(prefix.length)))
      if (!file.startsWith(dir) || !existsSync(file)) break
      res.writeHead(200, {
        'Content-Type': types[file.split('.').pop()] || 'application/octet-stream',
        'Content-Length': statSync(file).size,
      })
      return createReadStream(file).pipe(res)
    }
  res.writeHead(404).end()
})
await new Promise((ok) => server.listen(0, '127.0.0.1', ok))
const origin = 'http://127.0.0.1:' + server.address().port

const browser = await chromium.launch({
  executablePath: process.env.CHROMIUM_PATH || (existsSync('/opt/pw-browsers/chromium') ? '/opt/pw-browsers/chromium' : undefined),
  args: ['--enable-unsafe-swiftshader', '--no-sandbox', '--disable-dev-shm-usage', '--js-flags=--max-old-space-size=8192'],
})
let meta
try {
  console.log('baking', id)
  const page = await browser.newPage()
  page.setDefaultTimeout(0)
  page.on('pageerror', (e) => console.error(e.stack))
  // The glTF also names roughness and normal maps the bake does not use.
  page.on('console', (m) => m.type() === 'error' && !/404|Couldn't load texture/.test(m.text()) && console.error(m.text()))
  await page.goto(origin + '/')
  await page.waitForFunction(() => window.bake)
  const s = tree.settings
  meta = await page.evaluate((cfg) => window.bake(cfg), {
    ...s,
    gltf: '/src/' + tree.gltf,
    alpha: '/src/' + tree.alpha,
    leaves: tree.leaves && '/src/' + tree.leaves,
    roles: tree.roles,
  })
  if (process.env.REVIEW) {
    mkdirSync(process.env.REVIEW, { recursive: true })
    const h = meta.bounds.max[1]
    const shots = await page.evaluate(
      ([v, n]) => window.reference(v, n),
      [
        [
          [[0, h * 0.45, h * 2.1], [0, h * 0.5, 0]],
          [[h * 1.5, h * 0.3, h * 1.5], [0, h * 0.5, 0]],
          [[h * 0.35, h * 0.12, h * 0.5], [0, h * 0.55, 0]],
        ],
        900,
      ],
    )
    shots.forEach((d, i) =>
      writeFileSync(join(process.env.REVIEW, id + '-source-' + i + '.png'), Buffer.from(d.split(',')[1], 'base64')),
    )
  }
} finally {
  await browser.close()
  server.close()
}

if (process.env.REVIEW) writeFileSync(join(process.env.REVIEW, id + '-meta.json'), JSON.stringify(meta))
// Geometry in the project's mesh-kit layout (src/meshkit.js, scale 600):
// 32-byte header, then int16 position, normal and UV per vertex, uint16 indices.
const f32 = (name) => {
  const b = readFileSync(join(work, name))
  return new Float32Array(b.buffer, b.byteOffset, b.length / 4)
}
function block(role, position, normal, uv, index) {
  const n = position.length / 3
  if (n > 65535) throw Error(role + ' has too many vertices')
  const out = Buffer.alloc(32 + n * 16 + index.length * 2)
  out.write(role, 0, 'ascii')
  out.writeUInt32LE(n, 24)
  out.writeUInt32LE(index.length, 28)
  let p = 32
  const i16 = (v) => {
    const q = Math.round(v)
    if (q < -32768 || q > 32767) throw Error(role + ' overflows the mesh kit range: ' + v + ' at ' + (p - 32))
    out.writeInt16LE(q, p)
    p += 2
  }
  for (let i = 0; i < n; i++) {
    for (let k = 0; k < 3; k++) i16(position[i * 3 + k] * 600)
    for (let k = 0; k < 3; k++) i16(normal[i * 3 + k] * 31000)
    for (let k = 0; k < 2; k++) i16(uv[i * 2 + k] * 15000)
  }
  for (const i of index) {
    out.writeUInt16LE(i, p)
    p += 2
  }
  return out
}
// Put the trunk foot on the origin so a placement is the planting point.
const [ox, oy, oz] = meta.foot.centre
const shift = (p) => p.map((v, i) => v - [ox, oy, oz][i % 3])
const { grid, width } = meta.atlas,
  inset = 1.5 / width
// Wood UVs move into a bark cell on the atlas's top row: trunk, then boughs.
const wood = (name, slot) => {
  const u0 = (grid - 2 + slot) / grid + 2 * inset,
    v0 = 1 - 1 / grid + 2 * inset,
    span = 1 / grid - 4 * inset
  const position = shift(f32(name + '.position'))
  // Bough UVs tile far outside the unit square and cannot sit in an atlas
  // cell, so boughs take an invented mirrored mapping from their position.
  const uv = slot
    ? Array.from({ length: (position.length / 3) * 2 }, (_, i) => {
        const p = (i >> 1) * 3
        return 0.5 + 0.45 * Math.sin(i % 2 ? position[p + 1] * 1.3 : (position[p] + position[p + 2]) * 1.7)
      })
    : f32(name + '.uv').map((v, i) => (i % 2 ? 1 - v : v))
  return {
    position,
    normal: f32(name + '.normal'),
    uv: uv.map((v, i) => (i % 2 ? v0 + v * span : u0 + v * span)),
    index: new Uint32Array(readFileSync(join(work, name + '.index')).buffer.slice(0)),
  }
}
const trunk = wood('trunk', 0),
  boughs = wood('boughs', 1)
const quad = (centre, right, up, hw, hh, normal, u0, v0, u1, v1) => {
  const position = [], uv = [], normals = []
  for (const [a, b] of [[-1, -1], [1, -1], [-1, 1], [1, 1]]) {
    for (let k = 0; k < 3; k++) position.push(centre[k] + a * hw * right[k] + b * hh * up[k])
    uv.push(a < 0 ? u0 : u1, b < 0 ? v0 : v1)
    normals.push(...normal)
  }
  return { position, uv, normals }
}
function quads(list) {
  const position = [], uv = [], normal = [], index = []
  for (const q of list) {
    const b = position.length / 3
    position.push(...q.position)
    uv.push(...q.uv)
    normal.push(...q.normals)
    index.push(b, b + 1, b + 2, b + 2, b + 1, b + 3)
  }
  return [shift(position), normal, uv, index]
}
const cards = quads(meta.cards.map((c) => {
  const u = [c.cell[0] / grid + inset, (c.cell[0] + 1) / grid - inset]
  if (c.mirror) u.reverse()
  return quad(c.centre, c.right, c.up, c.hw, c.hh, c.normal,
    u[0], c.cell[1] / grid + inset, u[1], (c.cell[1] + 1) / grid - inset)
}))
// One mesh for the card model: trunk and bough vertices first, then cards.
const b1 = trunk.position.length / 3,
  woodVertices = b1 + boughs.position.length / 3
const blocks = [
  block('near',
    [...trunk.position, ...boughs.position, ...cards[0]],
    [...trunk.normal, ...boughs.normal, ...cards[1]],
    [...trunk.uv, ...boughs.uv, ...cards[2]],
    [...trunk.index, ...Array.from(boughs.index, (i) => i + b1), ...cards[3].map((i) => i + woodVertices)]),
  block('far', ...quads(meta.far.map((f, i) =>
    quad(f.centre, f.right, [0, 1, 0], f.hw, f.hh, [0, 1, 0],
      i * 0.5 + 0.002, 0.002, (i + 1) * 0.5 - 0.002, 0.998)))),
]
const out = join(root, 'src/assets/trees')
mkdirSync(out, { recursive: true })
writeFileSync(join(out, id + '.bin'), deflateSync(Buffer.concat(blocks), { level: 9 }))
execFileSync('python3', [join(here, 'pack.py'), work, out, id, JSON.stringify(tree.settings), join(source, tree.bark), join(source, tree.boughBark)], { stdio: 'inherit' })

const round = (v, n = 3) => (Array.isArray(v) ? v.map((x) => round(x, n)) : +v.toFixed(n))
const outputs = {}
for (const name of [id + '.bin', id + '.webp', id + '_n.webp', id + '_far.webp']) {
  const file = join(out, name)
  outputs[name] = { bytes: statSync(file).size, sha256: await sha(file) }
}
const record = {
  id,
  version: 1,
  generator: 'art/trees/bake.mjs',
  frame: 'metres, +Y up, trunk foot at the origin, as modelled',
  license: tree.license,
  source: { page: tree.page, authors: tree.authors, triangles: Object.values(meta.source).reduce((a, p) => a + p.triangles, 0), parts: meta.source },
  height: round(meta.bounds.max[1] - oy),
  bounds: { min: round(shift(meta.bounds.min)), max: round(shift(meta.bounds.max)) },
  crown: { centre: round(shift(meta.crown.centre)), radii: round(meta.crown.radii) },
  footRadius: round(meta.foot.radius),
  stemRadius: round(meta.foot.stem),
  wood: { triangles: meta.trunk.triangles + meta.boughs.triangles, vertices: woodVertices, trunk: meta.trunk.triangles, boughs: meta.boughs.triangles, trunkError: round(meta.trunk.error, 5), boughError: round(meta.boughs.error, 5) },
  cards: { count: meta.cards.length, triangles: meta.cards.length * 2, clusters: new Set(meta.cards.map((c) => c.cluster)).size, textures: meta.textures.length, coverage: round(meta.textures.map((t) => t.coverage)) },
  far: { triangles: 4, coverage: round(meta.far.map((f) => f.coverage)) },
  triangles: meta.trunk.triangles + meta.boughs.triangles + meta.cards.length * 2,
  atlas: { colour: [width, width], normal: [width * tree.settings.normalScale, width * tree.settings.normalScale], far: [meta.farAtlas.width, meta.farAtlas.height] },
  outputs,
}
// One generated register for every baked tree; other entries are kept.
const register = join(root, 'src/data/trees.json')
const all = existsSync(register) ? JSON.parse(readFileSync(register, 'utf8')) : {}
all[id] = record
writeFileSync(register, JSON.stringify(all, null, 1) + '\n')
console.log(id, record.triangles, 'triangles,', Object.values(outputs).reduce((a, o) => a + o.bytes, 0), 'bytes')
