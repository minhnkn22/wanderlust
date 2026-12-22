import * as T from 'three'
import { GLTFExporter } from 'three/addons/exporters/GLTFExporter.js'
import { highwayWorld, along } from '/src/coast.js'
import { car, streetCar } from '/src/cars.js'
import { striping, highwayAsphalt, buildings } from '/src/environment.js'
import { panes } from '/src/glazing.js'
import { brush } from '/src/chaparral.js'
import { surf } from '/src/tide.js'
import reefNormal from '/src/assets/coast_rocks_02_n.webp?inline'
const save = async (name, body) => {
  const r = await fetch('/bake/' + name, { method: 'POST', body })
  if (!r.ok) throw Error(name)
}
const prefix = location.pathname === '/fixture' ? '' : 'cab'
const images = new Map(),
  materials = new Map(),
  specs = {},
  parts = []
const vehiclePaint = new WeakSet()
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
  // The headlands reef has no vertex tint or custom UV transform. Identify
  // the actual scan, independent of placement and material numbering.
  const reef = kind === 'solid' && m.normalMap?.image?.src === reefNormal
  if (reef) kind = 'coastalRock'
  const map =
    kind === 'stripe' || kind === 'apron'
      ? null
      : await texture(m.map, canopy || reef)
  specs[mat.name] = {
    kind: canopy ? 'canopy' : kind,
    map,
    alpha: m.alphaTest || 0,
    opacity: m.transparent ? m.opacity : 1,
    vertex,
    transparent: !!m.transparent,
    unlit: !!m.isMeshBasicMaterial,
    // glTF has no blend mode. Night-only light spill must not import as paint.
    additive: m.blending === T.AdditiveBlending,
    emission: m.emissive?.getHexString() || '000000',
    power: m.emissiveIntensity ?? 1,
  }
  if ((prefix === 'cab' || reef) && map && m.normalMap) {
    // Upholstery, fascia and the coastal rocks use a single UV set.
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
  if (reef && (!map || !specs[mat.name].normalMap))
    throw Error('Missing coastal rock scan on ' + mat.name)
  return mat
}
async function exportGroup(id, source, base, vehicle = false) {
  const group = new T.Group(),
    items = []
  source.updateWorldMatrix(true, true)
  source.traverseVisible((o) => {
    if (
      o.isMesh &&
      !o.isSkinnedMesh &&
      !o.geometry.attributes.skinIndex &&
      !o.geometry.attributes.lid &&
      o.material?.opacity > 0.035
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
    if (id === 'vehicle') {
      // The glTF core cannot preserve the custom optical shaders.
      const key = m.customProgramCacheKey()
      specs[mat.name].coachwork =
        vehiclePaint.has(m) ? 'lacquer' : ['windscreen', 'sideGlass'].includes(key) ? key : ''
    }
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
export async function bake() {
  const world = highwayWorld()
  const seen = new Set()
  const player = car(3, 0xf6f7f8)
  vehiclePaint.add(player.coat)
  player.update(false, 0, 0, {
    driveGear: 'P',
    tanks: [0, 0, 0, 78],
    limit: 85,
  })
  for (const wheel of player.wheels)
    tag(wheel, 'wheel', {
      pivot: wheel.position.toArray(),
      radius: wheel.userData.radius,
    })
  for (const door of player.spec.doors)
    tag(player.root.getObjectByName(door.id), 'door', {
      pivot: door.pivot,
      angle: door.angle,
    })
  tag(player.root.getObjectByName('roof'), 'roof', {})
  player.root.getObjectByName('cabin').traverse((o) => {
    if (o.geometry?.type === 'TorusGeometry')
      tag(o, 'steering', { pivot: o.position.toArray() })
    if (o.material?.map?.image?.width === 480) tag(o, 'screen', {})
  })
  const npc = streetCar(0, 0x385471)
  await pause(1200)
  await exportGroup('vehicle', player.root, new T.Matrix4(), true)
  await exportGroup('traffic', npc.root ?? npc, new T.Matrix4(), true)
  for (const station of [15444, 17698, 16500, 15100, 18000, 15950, 17100]) {
    const point = along(station)
    world.update(point)
    for (const [key, c] of world.exportTiles) {
      if (!key.startsWith('r') || seen.has(key)) continue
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
      seen.add(k)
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
  console.log('Malibu baked', parts.length, images.size)
}

// The production driver sees a separate high-detail cabin, not the exterior
// Model Y's simplified dashboard. Keep its real local pivots and optics.
export async function cockpit(inside) {
  const { driverOptics } = await import('/src/cabinSystems.js')
  const root = inside.root.children[0]
  const base = inside.root.matrixWorld.clone().invert()
  root.traverse((o) => {
    if (
      o.isGroup &&
      Math.abs(o.position.x + 0.398) < 0.0001 &&
      Math.abs(o.position.y - 1.031) < 0.0001
    )
      tag(o, 'steering', { pivot: o.position.toArray() })
    const id = o.userData.control?.id
    if (typeof id === 'string' && id.startsWith('mirror:'))
      tag(o, 'mirror', { lens: driverOptics.mirrors[id.slice(7)] })
    if (id === 'display') tag(o, 'display', {})
  })
  await exportGroup('cockpit', root, base, true)
  await save('cabin.json', JSON.stringify({ specs, rig }))
}
