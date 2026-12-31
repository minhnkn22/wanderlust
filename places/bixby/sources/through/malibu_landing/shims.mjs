// Lets Node run the original browser pier (src/pier.js and what it draws with) unchanged and without a browser.
// Only what moves, swims, streams pictures or needs a page is stood in for. Every solid, sign and shop front is the source's own.
import { registerHooks, createRequire } from 'node:module'
import { existsSync, readFileSync } from 'node:fs'
import { fileURLToPath, pathToFileURL } from 'node:url'
import { join, resolve } from 'node:path'

export const ROOT = resolve(fileURLToPath(import.meta.url), '../../../../../..')
const SRC = pathToFileURL(join(ROOT, 'src/')).href
// Resolve before installing the hook. Node 24 also sends require.resolve
// through it, which would otherwise recurse on this same specifier.
const from = createRequire(join(process.env.NODE_ROOT || ROOT, 'package.json'))
const threeURL = pathToFileURL(from.resolve('three')).href.replace('.cjs', '.module.js')

const anything = `const any = new Proxy(function () {}, { get: (_, k) => (k === Symbol.toPrimitive ? () => 0 : any), set: () => true, apply: () => any });`
const stand = {
  environment: `export const buildings = { name: 'paint', clone: () => ({ name: 'paint' }), onBeforeCompile() {} }; export const nighttime = { value: 0 }`,
  weather: `export const seaWind = { value: 0 }`,
  glazing: `export const panes = { name: 'glass' }`,
  coastProps: `import * as T from 'three'; import { tape } from './tape'
    export const surface = (name) => ({ name, clone: () => ({ name }) })
    export const placeProps = (group, slot, poses) => { tape.props.push({ slot, poses, group }); const mesh = new T.Mesh(); mesh.visible = false; mesh.material.name = 'skip'; group.add(mesh); return mesh }`,
  world: `export const sign = () => {}`,
  outings: `export const lure = {}`,
  pod: `export const dolphins = () => () => {}`,
  lineup: `export const lineup = () => () => {}`,
  regulars: `export const dressLocal = () => {}`,
  crowdDetail: `export const crowdDetail = () => () => {}`,
  gait: `export const phaseRate = () => 0`,
  walker: `import * as T from 'three'; ${anything} export const walker = () => ({ root: new T.Group(), bones: any, pose() {}, grip() {} })`,
  tape: `export const tape = { batches: [], props: [], papers: [] }`,
  // The source's own Batch, which also remembers what it was asked for.
  geometry: `export * from './geometry.js?plain'
    import * as T from 'three'; import { Batch as Plain } from './geometry.js?plain'; import { tape } from './tape'
    export class Batch extends Plain {
      asked = []; deep = 0
      note(what, args) { if (!this.deep) this.asked.push([what, args]) }
      within(what, args, work) { this.note(what, args); this.deep++; work(); this.deep-- }
      tri(...a) { this.within('tri', a, () => {}) }
      quad(...a) { this.within('quad', a, () => {}) }
      box(...a) { this.within('box', a, () => {}) }
      pole(...a) { this.within('pole', a, () => {}) }
      mesh(group, mat) {
        const mesh = new T.Mesh(new T.BufferGeometry(), new T.MeshBasicMaterial()); mesh.material.name = 'skip'
        group.add(mesh); tape.batches.push({ asked: this.asked, group, mat, mesh }); this.asked = []; return mesh
      }
    }
    export const paint = (w, h, draw) => {
      const calls = []
      const put = (name) => (...a) => { calls.push([name, ...a]) }
      const c = new Proxy({}, {
        get: (_, k) => k.startsWith('create') ? (...a) => { const g = { gradient: k, at: a, stops: [] }; return Object.assign(g, { addColorStop: (t, v) => g.stops.push([t, v]) }) } : put(k),
        set: (_, k, v) => { calls.push(['=', k, v && v.gradient ? { gradient: v.gradient, at: v.at, stops: v.stops } : v]); return true },
      })
      draw(c, w, h)
      const map = new T.Texture(); map.userData = { paper: tape.papers.push({ w, h, calls }) - 1 }; return map
    }`,
}
registerHooks({
  resolve(name, context, next) {
    if (name.startsWith(SRC + 'stand/')) return { url: name, shortCircuit: true }
    if (name === 'three') return { url: threeURL, shortCircuit: true }
    if (context.parentURL?.startsWith(SRC) && name.startsWith('./')) {
      const key = name.slice(2).replace(/\.js$/, '')
      if (stand[key] !== undefined) return { url: SRC + 'stand/' + key, shortCircuit: true }
      if (name.endsWith('?plain')) return { url: SRC + 'geometry.js', shortCircuit: true }
      if (name.endsWith('.json')) return { url: SRC + name.slice(2) + '?told', shortCircuit: true }
      const at = new URL(name, SRC)
      if (!existsSync(at) && existsSync(new URL(name + '.js', SRC))) return { url: SRC + name.slice(2) + '.js', shortCircuit: true }
    }
    return next(name, context)
  },
  load(url, context, next) {
    if (url.startsWith(SRC + 'stand/')) return { format: 'module', source: stand[url.slice((SRC + 'stand/').length)], shortCircuit: true }
    if (url.endsWith('.json?told')) {
      const told = JSON.parse(readFileSync(new URL(url.replace('?told', ''))))
      if (told.locals) told.locals = [] // nobody walks in a bake
      return { format: 'module', source: 'export default ' + JSON.stringify(told), shortCircuit: true }
    }
    return next(url, context)
  },
})
export const source = (name) => import(SRC + name)
