import * as T from 'three'
import { GLTFExporter } from 'three/addons/exporters/GLTFExporter.js'
import { highwayWorld, along } from '/src/coast.js'
import { car, streetCar } from '/src/cars.js'
import { striping, highwayAsphalt, buildings } from '/src/environment.js'
import { panes } from '/src/glazing.js'
import { brush } from '/src/chaparral.js'
import { surf } from '/src/tide.js'
const save = async (name, body) => {
  const r = await fetch('/bake/' + name, { method: 'POST', body })
  if (!r.ok) throw Error(name)
}
const prefix = location.pathname === '/fixture' ? '' : 'cab'
const images = new Map(),
  materials = new Map(),
  specs = {},
  parts = []
const rig = {},
  stations = [],
  partsByName = new Map()
function tag(source, role, meta) {
  const name = prefix + 'moving' + partsByName.size
  partsByName.set(source, name)
  rig[name] = { role, ...meta }
}
const local = new T.Matrix4().makeTranslation(15000, 0, 3000)
const pause = (ms) => new Promise((resolve) => setTimeout(resolve, ms))
async function texture(t, verbatim = false) {
  if (!t || t.isRenderTargetTexture || t.isDataTexture) return null
  const image = t.image
  if (!image) return null
  if (images.has(image)) return images.get(image)
  if (image.decode) await image.decode().catch(() => {})
  if (!image.width || !image.height) return null
  // Canvas discards RGB under zero alpha and can colour-convert linear scans.
  if (verbatim && image.src?.startsWith('data:image/webp;')) {
    const name = prefix + 'map' + images.size + '.webp'
    await save(name, await (await fetch(image.src)).blob())
    images.set(image, name)
    return name
  }
  const c = document.createElement('canvas')
  c.width = image.width
  c.height = image.height
  c.getContext('2d').drawImage(image, 0, 0)
  const name = prefix + 'map' + images.size + '.png'
  await save(name, await new Promise((r) => c.toBlob(r, 'image/png')))
  images.set(image, name)
  return name
}
async function material(m, kind, vertex) {
  const key = m.uuid + kind + vertex
  if (materials.has(key)) return materials.get(key)
  const mat = new T.MeshStandardMaterial({
    side: T.DoubleSide,
    color: m.color || 0xffffff,
    metalness: m.metalness ?? 0,
    roughness: m.roughness ?? 0.88,
    vertexColors: vertex,
  })
  if (kind === 'terrain' || kind === 'apron' || kind === 'stripe')
    mat.color.set(0xffffff)
  if (kind === 'glass') mat.color.set(0x6995ad)
  if (kind === 'road') mat.color.set(0xa1a4a5)
  mat.name = prefix + 'surface' + materials.size
  materials.set(key, mat)
  // The short-range clone shares the atlas and the rounded canopy normals.
  const canopy = vertex && m.map === brush.map
  const map =
    kind === 'stripe' || kind === 'apron'
      ? null
      : await texture(m.map, canopy)
  specs[mat.name] = {
    kind: canopy ? 'canopy' : kind,
    map,
    alpha: m.alphaTest || 0,
    opacity: m.transparent ? m.opacity : 1,
    vertex,
    transparent: !!m.transparent,
    unlit: !!m.isMeshBasicMaterial,
    // Lettering that would read backwards from behind.
    front:
      !!m.map &&
      m.side === T.FrontSide &&
      (!!m.isMeshBasicMaterial || !!m.userData.sign),
    // glTF has no blend mode. Night-only light spill must not import as paint.
    additive: m.blending === T.AdditiveBlending,
    emission: m.emissive?.getHexString() || '000000',
    power: m.emissiveIntensity ?? 1,
  }
  if (prefix === 'cab' && map && m.normalMap) {
    // Upholstery and fascia use a single UV set.
    // Flip V in geometry so Godot generates the binormal along Three’s +V.
    m.map.updateMatrix()
    for (const scan of [m.normalMap, m.roughnessMap].filter(Boolean)) {
      scan.updateMatrix()
      if (scan.flipY !== m.map.flipY || !scan.matrix.equals(m.map.matrix))
        throw Error('Mismatched scan UVs on ' + mat.name)
    }
    Object.assign(specs[mat.name], {
      normalMap: await texture(m.normalMap, true),
      normalScale: m.normalScale.x,
      roughnessMap: await texture(m.roughnessMap, true),
    })
  }
  return mat
}
// Ground that the native game lays itself (godot/lot.mjs). What would show in it goes and the sand goes under it. Triangles are cut small along
// its outline first, or the ground beside it would go as well. What lies deeper stays, such as the pier's legs.
const MARGIN = 0.4
const FINE = 0.12
let clearing = null
function cleared(x, z) {
  let inside = false
  for (const ring of clearing.rings)
    for (let i = 0, j = ring.length - 1; i < ring.length; j = i++) {
      const [ax, az] = ring[i],
        [bx, bz] = ring[j]
      if (az > z !== bz > z && x < ((bx - ax) * (z - az)) / (bz - az) + ax) inside = !inside
    }
  return inside
}
// Metres to the outline.
function toEdge(x, z) {
  let near = Infinity
  for (const ring of clearing.rings)
    for (let i = 0, j = ring.length - 1; i < ring.length; j = i++) {
      const [ax, az] = ring[j],
        dx = ring[i][0] - ax,
        dz = ring[i][1] - az,
        t = Math.min(1, Math.max(0, ((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz || 1)))
      near = Math.min(near, Math.hypot(ax + dx * t - x, az + dz * t - z))
    }
  return near
}
// The lowest of its ground within a metre or so, which on a kerb is the foot of it. 
function floorAt(x, z) {
  let low = Infinity
  for (let i = -1; i < 2; i++)
    for (let j = -1; j < 2; j++)
      for (const y of clearing.cells.get(Math.floor(x) + i + ',' + (Math.floor(z) + j)) ?? []) low = Math.min(low, y)
  // Beside it nothing is buried.
  return low === Infinity ? -Infinity : low
}
// Metres along the line and out from it, for a point near it.
function beside(x, z) {
  const { line, side } = clearing
  let near = Infinity,
    found = [0, 0]
  for (let i = 1; i < line.length; i++) {
    const [ax, az] = line[i - 1],
      dx = line[i][0] - ax,
      dz = line[i][1] - az,
      long = Math.hypot(dx, dz),
      t = ((x - ax) * dx + (z - az) * dz) / long ** 2,
      on = Math.min(i === line.length - 1 ? Infinity : 1, Math.max(i === 1 ? -Infinity : 0, t)),
      d = Math.hypot(ax + dx * on - x, az + dz * on - z)
    if (d < near) [near, found] = [d, [i - 1 + on, (((x - ax) * dz - (z - az) * dx) / long) * side]]
  }
  return found
}
function makeRoom(geo, kind) {
  geo.computeBoundingBox()
  const { min, max } = geo.boundingBox,
    { box } = clearing
  if (max.x < box[0] || min.x > box[2] || max.z < box[1] || min.z > box[3]) return true
  if (kind === 'road' || kind === 'stripe') return true
  const names = Object.keys(geo.attributes)
  const count = geo.attributes.position.count
  const added = []
  const read = (name, i, k) => (i < count ? geo.attributes[name].getComponent(i, k) : added[i - count][name][k])
  const at = (i) => [0, 1, 2].map((k) => read('position', i, k))
  const halves = new Map()
  const half = (a, b) => {
    const key = Math.min(a, b) + ',' + Math.max(a, b)
    if (!halves.has(key)) {
      const one = {}
      for (const name of names)
        one[name] = Array.from({ length: geo.attributes[name].itemSize }, (_, k) => (read(name, a, k) + read(name, b, k)) / 2)
      halves.set(key, count + added.push(one) - 1)
    }
    return halves.get(key)
  }
  const from = geo.index ? Array.from(geo.index.array) : Array.from({ length: count }, (_, k) => k)
  const kept = []
  let gone = false
  const look = (three) => {
    const p = three.map(at)
    const [x, y, z] = [0, 1, 2].map((k) => (p[0][k] + p[1][k] + p[2][k]) / 3)
    const reach = Math.max(...p.map((q) => Math.hypot(q[0] - x, q[2] - z)))
    if (x < box[0] - reach || x > box[2] + reach || z < box[1] - reach || z > box[3] + reach) return kept.push(...three)
    const top = Math.max(...p.map((q) => q[1]))
    if ((kind === 'terrain' || top < 0.25) && toEdge(x, z) < reach) {
      const sides = [0, 1, 2].map((k) => Math.hypot(...[0, 1, 2].map((i) => p[k][i] - p[(k + 1) % 3][i])))
      const k = sides.indexOf(Math.max(...sides))
      if (sides[k] > FINE) {
        const [a, b, c] = [three[k], three[(k + 1) % 3], three[(k + 2) % 3]],
          m = half(a, b)
        look([a, m, c])
        look([m, b, c])
        return
      }
    }
    if (kind === 'terrain') return kept.push(...three)
    const [along, out] = beside(x, z)
    const whole =
      along >= clearing.whole[0] &&
      along <= clearing.whole[1] &&
      out < clearing.deep &&
      // The kerb's edge lies on the road's side of it, and a lamp hangs over the lanes.
      out > (y > 4 ? 2.5 : 6.2)
    const strip = along >= clearing.whole[0] && along <= clearing.end && out > 6.2 && out < 6.5
    if (top > floorAt(x, z) - 0.1 && (whole || (top < 0.25 && (strip || cleared(x, z))))) gone = true
    else kept.push(...three)
  }
  for (let k = 0; k < from.length; k += 3) look(from.slice(k, k + 3))
  if (kind !== 'terrain' && !gone) return true
  if (kind === 'terrain') {
    const sunk = (x, y, z) => (cleared(x, z) ? Math.min(y, floorAt(x, z) - Math.min(MARGIN, 0.03 + 0.5 * toEdge(x, z))) : y)
    const p = geo.attributes.position
    for (let i = 0; i < count; i++) {
      const [x, y, z] = at(i)
      if (x > box[0] && x < box[2] && z > box[1] && z < box[3]) p.setY(i, sunk(x, y, z))
    }
    for (const one of added) one.position[1] = sunk(...one.position)
  }
  // Later steps tell a plain list of triangles from an indexed mesh, so each stays what it is.
  const order = geo.index ? Array.from({ length: count + added.length }, (_, k) => k) : kept
  if (geo.index) geo.setIndex(kept)
  if (added.length || !geo.index)
    for (const name of names) {
      const all = geo.attributes[name]
      const some = new T.BufferAttribute(new all.array.constructor(order.length * all.itemSize), all.itemSize, all.normalized)
      order.forEach((from, to) => {
        for (let k = 0; k < all.itemSize; k++) some.setComponent(to, k, read(name, from, k))
      })
      // `read` still needs the old ones.
      some.name = name
      halves.set(name, some)
    }
  for (const name of names) if (halves.has(name)) geo.setAttribute(name, halves.get(name))
  if (kind === 'terrain' && !Number.isFinite(added.reduce((sum, one) => sum + one.position[1], 0))) throw Error('The car park has no ground somewhere')
  return kept.length > 0
}
async function exportGroup(id, source, base, vehicle = false, keep = () => true) {
  const group = new T.Group(),
    items = []
  source.updateWorldMatrix(true, true)
  source.traverseVisible((o) => {
    if (
      o.isMesh &&
      !o.isSkinnedMesh &&
      !o.geometry.attributes.skinIndex &&
      !o.geometry.attributes.lid &&
      o.material?.opacity > 0.035 &&
      keep(o)
    )
      items.push(o)
  })
  let vertices = 0
  for (const o of items) {
    const g = o.geometry,
      m = o.material
    // portraitRig carries unskinned teeth, eyes and hair below Driver.
    // Animated residents are imported separately, never into fixed scenery.
    if (!vehicle) {
      let portrait = false
      for (let parent = o.parent; parent; parent = parent.parent) {
        if (parent.name === 'Driver' && typeof parent.userData.look === 'function') {
          portrait = true
          break
        }
        if (parent === source) break
      }
      if (portrait) continue
    }
    if (!g.attributes.position.count || o.parent?.isBone || m.isShaderMaterial)
      continue
    const kind =
      o.name === 'Terrain surface'
        ? 'terrain'
        : m === highwayAsphalt
          ? 'road'
          : m === striping
            ? 'stripe'
            : m === panes
              ? 'glass'
              : m === buildings
                ? 'wall'
                : m.onBeforeCompile?.toString().includes('stationP=position') &&
                    g.attributes.position.count === 48
                  ? 'apron'
                  : 'solid'
    const vertex = !!(m.vertexColors && g.attributes.color) && kind !== 'apron'
    const mat = await material(m, kind, vertex)
    for (let j = 0; j < (o.isInstancedMesh ? o.count : 1); j++) {
      const transform = new T.Matrix4().multiplyMatrices(base, o.matrixWorld)
      if (o.isInstancedMesh) {
        const t = new T.Matrix4()
        o.getMatrixAt(j, t)
        transform.multiply(t)
      }
      const geo = new T.BufferGeometry()
      for (const attr of ['position', 'normal', 'color', 'uv']) {
        if (attr === 'color' && !vertex) continue
        if (g.attributes[attr])
          geo.setAttribute(attr, g.attributes[attr].clone())
      }
      if (g.index) geo.setIndex(g.index.clone())
      const fleet = id === 'traffic' && g.attributes.part
      if (fleet) {
        // The untextured fleet body stores the production part ID and
        // travel-relative side in its unused UV channel. Keep a single draw.
        const uv = new Float32Array(fleet.count * 2)
        for (let k = 0; k < fleet.count; k++) {
          uv[2 * k] = fleet.getX(k)
          uv[2 * k + 1] = Math.sign(g.attributes.position.getX(k))
        }
        geo.setAttribute('uv', new T.BufferAttribute(uv, 2))
      } else if (kind === 'terrain') {
        // In the terrain shader UV.x is signed distance to the road, UV.y to the surf.
        const p = g.attributes.position,
          reg = g.attributes.region,
          data = new Float32Array(p.count * 2)
        for (let k = 0; k < p.count; k++) {
          const pt = new T.Vector3()
            .fromBufferAttribute(p, k)
            .applyMatrix4(o.matrixWorld)
          data[k * 2] = reg.getX(k)
          data[k * 2 + 1] =
            pt.x > -18990 && pt.x < -12530 && pt.z > -3970 && pt.z < -2110
              ? surf(pt.x, pt.z)
              : -100
        }
        geo.setAttribute('uv', new T.BufferAttribute(data, 2))
      } else if (kind === 'apron') {
        const p = g.attributes.position,
          uv = []
        for (let k = 0; k < p.count; k++) uv.push(p.getX(k), p.getZ(k))
        geo.setAttribute('uv', new T.Float32BufferAttribute(uv, 2))
      } else if (geo.attributes.uv && m.map) {
        const uv = geo.attributes.uv
        const flip = m.map.flipY
        m.map.updateMatrix()
        for (let k = 0; k < uv.count; k++) {
          const v = new T.Vector2()
            .fromBufferAttribute(uv, k)
            .applyMatrix3(m.map.matrix)
          uv.setXY(k, v.x, flip ? 1 - v.y : v.y)
        }
      }
      geo.applyMatrix4(transform)
      if (transform.determinant() < 0) {
        const ix = geo.index
          ? Array.from(geo.index.array)
          : Array.from({ length: geo.attributes.position.count }, (_, k) => k)
        for (let k = 0; k < ix.length; k += 3)
          [ix[k], ix[k + 1]] = [ix[k + 1], ix[k]]
        geo.setIndex(ix)
      }
      if (!geo.attributes.normal) geo.computeVertexNormals()
      if (clearing && !vehicle && !makeRoom(geo, kind)) continue
      vertices += geo.attributes.position.count
      const node = new T.Mesh(geo, mat)
      node.name = fleet ? 'FleetBody' : o.name || mat.name
      for (let ancestor = o; ancestor; ancestor = ancestor.parent) {
        const tag = partsByName.get(ancestor)
        if (tag) {
          node.name = tag + '_' + group.children.length
          break
        }
      }
      group.add(node)
    }
  }
  if (!vertices) return
  const box = new T.Box3().setFromObject(group)
  if (!Number.isFinite(box.min.x + box.max.z)) throw Error('Bad bounds ' + id)
  const bytes = await new GLTFExporter().parseAsync(group, {
    binary: true,
    onlyVisible: true,
  })
  await save(id + '.glb', bytes)
  if (!vehicle)
    parts.push({ id, min: box.min.toArray(), max: box.max.toArray(), vertices })
  for (const c of group.children) c.geometry.dispose()
  console.log(id, vertices, bytes.byteLength)
}
export async function bake(room) {
  const xs = room.floor.map((p) => p[0]),
    zs = room.floor.map((p) => p[2])
  const cells = new Map()
  for (const [x, y, z] of room.floor) {
    const key = Math.floor(x) + ',' + Math.floor(z)
    if (!cells.has(key)) cells.set(key, [])
    cells.get(key).push(y)
  }
  clearing = { ...room, cells, box: [Math.min(...xs) - 5, Math.min(...zs) - 5, Math.max(...xs) + 5, Math.max(...zs) + 5] }
  const world = highwayWorld()
  const seen = new Set(),
    served = new Set(),
    waiting = new Map()
  const player = car(3, 0xf6f7f8)
  const npc = streetCar(0, 0x385471)
  await pause(1200)
  // The car is the measured asset in godot/vehicles. Take only the contact
  // shadows from the browser's: the drawn planes that lie flat.
  await exportGroup(
    'vehicle',
    player.root,
    new T.Matrix4(),
    true,
    (o) => o.material.map && o.rotation.x !== 0,
  )
  await exportGroup('traffic', npc.root ?? npc, new T.Matrix4(), true)
  const visit = async (station, last) => {
    const point = along(station)
    world.update(point)
    for (const [key, c] of world.exportTiles) {
      if (!key.startsWith('r') || served.has(key)) continue
      served.add(key)
      for (const shop of c.children.filter((q) => q.userData.station)) {
        const base = shop.position.clone().applyMatrix4(local)
        const location = { position: base.toArray(), angle: shop.rotation.y }
        stations.push(location)
        shop.userData.animate(1, 10, shop.position, 0.1)
        for (const leaf of shop.children.filter((o) => o.userData.nativeLeaf)) {
          const [side, center, width] = leaf.userData.nativeLeaf
          tag(leaf, 'slider', { ...location, side, center, width })
        }
      }
    }
    await pause(1000)
    world.group.updateMatrixWorld(true)
    const tiles = [...world.exportTiles].filter(
      ([k]) => /^r\d+$/.test(k) || /^-?\d+:-?\d+$/.test(k),
    )
    tiles.push(
      ...[...world.group.userData.sectors]
        .filter(([, slot]) => slot.node)
        .map(([k, slot]) => ['sector' + k, slot.node]),
    )
    for (const [k, c] of tiles) {
      if (seen.has(k)) continue
      if (k.includes(':')) {
        const [i, j] = k.split(':').map(Number)
        if (
          Math.abs(i * 160 + 80 - point.x) > 440 ||
          Math.abs(j * 160 + 80 - point.z) > 485
        )
          continue
      }
      // Umbrellas stand on the sand and get their towels when somebody comes
      // near. Nobody walks here, so visit each. The road reaches further than
      // the sand that is loaded: such a piece waits for a later stop. Past the
      // ends of the drive no stop is near enough. Umbrellas that stand without
      // a visit go without towels there.
      const fits = c.userData.canopies || []
      const loaded = ({ at }) =>
        [-40, 40].every((dx) =>
          [-40, 40].every((dz) =>
            world.exportTiles.has(
              [at.x + dx, at.z + dz].map((v) => Math.floor(v / 160)).join(':'),
            ),
          ),
        )
      if (!last && !fits.every(loaded)) {
        if (c.children.some((q) => q.userData.station))
          throw Error('A shop would be tagged twice in ' + k)
        waiting.set(k, station)
        continue
      }
      waiting.delete(k)
      seen.add(k)
      for (const fit of fits)
        if (loaded(fit)) fit(fit.at, world.height)
        else if (!fit.stands) throw Error('No sand under an umbrella of ' + k)
        else console.log('No towels in', k)
      c.updateMatrixWorld(true)
      await exportGroup(k.replace(':', '_'), c, local)
    }
    await save(
      'world.json',
      JSON.stringify({
        version: 1,
        excludesPortraits: true,
        origin: [-15000, 0, -3000],
        parts,
        specs,
        rig,
        stations,
      }),
    )
  }
  for (const station of [15444, 17698, 16500, 15100, 18000, 15950, 17100])
    await visit(station, false)
  for (const station of new Set(waiting.values())) await visit(station, true)
  if (waiting.size) throw Error('Not baked: ' + [...waiting.keys()])
  const tufts = [...(window.sandPlants?.values() ?? [])]
    .map(([x, y, z, size]) => [...new T.Vector3(x, y, z).applyMatrix4(local).toArray(), size].map((v) => +v.toFixed(3)))
    .sort((a, b) => a[0] - b[0] || a[2] - b[2])
  if (!tufts.length) throw Error('No plants on the dunes')
  await save('sand_plants.json', JSON.stringify(tufts))
  console.log('Malibu baked', parts.length, images.size)
}
