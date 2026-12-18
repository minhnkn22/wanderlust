import { GLTFExporter } from 'three/addons/exporters/GLTFExporter.js'
import { Batch, rand } from '../../src/geometry'
import { panes } from '../../src/glazing'
import asphalt from '../../src/assets/asphalt.webp?inline'
import { fabric, jeans } from '../../src/identity'
import room from '../../src/assets/kiara_interior.webp?inline'

const save = (file, body) => fetch('/bake/' + file, { method: 'POST', body })
async function write(name, root, animations = []) {
  const bytes = await new GLTFExporter().parseAsync(root, {
    binary: true,
    maxTextureSize: 1024,
    animations,
  })
  const len = new DataView(bytes).getUint32(12, true)
  const json = JSON.parse(
    new TextDecoder().decode(new Uint8Array(bytes, 20, len)),
  )
  for (const { min = [], max = [] } of json.accessors)
    if (![...min, ...max].every(Number.isFinite))
      throw Error('Non-finite ' + name + ' geometry')
  console.log(name, bytes.byteLength)
  await save(name + '.glb', bytes)
}

export async function bake({ T, area, v, car, model, avatar }) {
  const { curb, grade, axis, bays, trees, fronts } = v.terrace
  const local = new T.Matrix4().makeTranslation(
    -v.x,
    -area.height(v.x, v.z),
    -v.z,
  )
  const [road, inside] = await Promise.all(
    [asphalt, room].map(async (url) => {
      const texture = await new T.TextureLoader().loadAsync(url)
      texture.colorSpace = T.SRGBColorSpace
      texture.wrapS = texture.wrapT = T.RepeatWrapping
      return texture
    }),
  )
  const street = new T.Group(),
    vehicle = new T.Group(),
    cache = new Map()
  function convert(mat) {
    if (cache.has(mat)) return cache.get(mat)
    const glass = mat === panes
    const surface = new T.MeshStandardMaterial({
      color: glass ? 0xddd5cf : mat.color,
      map: glass ? inside : mat.map || null,
      vertexColors: mat.vertexColors,
      side: mat.side,
      roughness: mat.roughness ?? 0.85,
      metalness: Math.min(mat.metalness || 0, 0.23),
      transparent: mat.transparent,
      opacity: mat.opacity,
      alphaTest: mat.alphaTest,
      emissive: mat.emissive ?? 0,
      emissiveIntensity: Math.min(1, mat.emissiveIntensity ?? 1),
    })
    if (mat.isMeshBasicMaterial && mat.map) {
      surface.emissive.set(0x8f8f8f)
      surface.emissiveMap = mat.map
    }
    cache.set(mat, surface)
    return surface
  }
  function add(parent, root, mat) {
    root.traverseVisible((c) => {
      if (!c.isMesh || c.isSkinnedMesh || c.material.opacity < 0.04) return
      const geometry = c.geometry.clone()
      const mesh = new T.Mesh(geometry, convert(c.material))
      if (parent === vehicle && mesh.material.transparent && !mesh.material.map)
        mesh.material.opacity = 0.77
      const matrix = new T.Matrix4().multiplyMatrices(mat, c.matrixWorld)
      // Flatten transforms, keeping the origin close to the street.
      geometry.applyMatrix4(matrix)
      if (matrix.determinant() < 0) {
        const index =
          geometry.index?.array.slice() ||
          Array.from(
            { length: geometry.attributes.position.count },
            (_, i) => i,
          )
        for (let i = 0; i < index.length; i += 3)
          [index[i], index[i + 1]] = [index[i + 1], index[i]]
        geometry.setIndex(Array.from(index))
      }
      if (c.material === panes) {
        const { color, position } = geometry.attributes,
          uv = [],
          random = rand(558)
        for (let i = 0; i < position.count; i += 6) {
          const offset = random(),
            warm = random() > 0.54
          for (const [s, t] of [
            [0, 0],
            [1, 0],
            [1, 1],
            [0, 0],
            [1, 1],
            [0, 1],
          ]) {
            uv.push(offset + s * 0.195, 0.315 + 0.34 * t)
            color.setXYZ(
              i + ((uv.length / 2 - 1) % 6),
              ...(warm ? [1, 0.72, 0.44] : [0.41, 0.56, 0.77]),
            )
          }
        }
        geometry.setAttribute('uv', new T.Float32BufferAttribute(uv, 2))
      }
      parent.add(mesh)
    })
  }
  let count = 0
  for (const child of area.group.children) {
    const { x, z } = child.position
    if (
      (x === v.offset && z === 0) ||
      (x === v.x && z === v.z) ||
      (Math.abs(x - v.parking[0]) < 0.01 &&
        bays.some((d) => Math.abs(z - v.z - d) < 0.01))
    ) {
      add(street, child, local)
      count++
    }
  }
  if (count < 2 + bays.length) throw Error('Missing frontage')
  add(vehicle, car, car.matrixWorld.clone().invert())
  const extent = 74
  const streetBed = new T.Group(),
    b = new Batch(),
    r = rand(706)
  streetBed.rotation.x = -Math.atan(grade)
  street.add(streetBed)
  const g = new T.PlaneGeometry(2 * axis, extent * 2 + 44)
  const uv = g.attributes.uv
  for (let i = 0; i < uv.count; i++)
    uv.setXY(i, uv.getX(i) * 2.15, uv.getY(i) * 23)
  const surface = new T.Mesh(
    g,
    new T.MeshStandardMaterial({ map: road, color: 0xb8c4da }),
  )
  surface.rotation.x = -Math.PI / 2
  surface.position.set(-axis, -0.018, 0)
  streetBed.add(surface)
  // Surrounding massing beyond the authored terrace is a test fixture.
  const row = new Batch()
  for (const side of [-1, 1]) {
    const edge = side === 1 ? 0 : -2 * axis
    for (let i = -48; i < 48; i++) {
      b.box(edge - (side * curb) / 2, -0.05, i * 2, curb, 0.32, 1.985, 0xb5afa6)
      b.box(edge - side * curb, 0.025, i * 2, 0.2, 0.21, 1.994, 0xccc5bd)
    }
    for (let i = -7; i <= 7; i++) {
      const z = i * 13
      if (side === 1 && z >= fronts[0][1] - 6.5 && z <= fronts.at(-1)[2] + 6.5)
        continue
      const base = z * grade,
        n = 3 + Math.floor(4 * r()),
        h = n * 3.2
      const box = (x, y, d, w, a, l, col) =>
        row.box(edge + side * x, y + base, z + d, w, a, l, col)
      box(
        5,
        h / 2 - 0.45,
        0,
        10,
        h + 1.1,
        12.98,
        [0xb2735a, 0xac9785, 0xddc4a4, 0x828891, 0x8c675e][Math.floor(r() * 5)],
      )
      for (const y of [3.32, h, h + 0.32])
        box(-0.14, y, 0, 0.57, 0.18, 13, 0xe1ceb6)
      for (let k = 0; k < n; k++)
        for (const d of [-4.7, -2.4, 0, 2.4, 4.7]) {
          const y = k * 3.2 + 1.85
          box(-0.09, y, d, 0.3, 2.02, 1.64, 0x514540)
          box(-0.25, y, d, 0.05, 1.85, 1.46, r() < 0.2 ? 0xe6b982 : 0x425565)
          box(-0.3, y + 0.32, d, 0.08, 0.07, 1.5, 0xbeb5a9)
          box(-0.23, y - 1, d, 0.57, 0.11, 1.85, 0xe7d0b1)
        }
    }
    for (let z = -66; z < 70; z += 7)
      b.box(-axis + side * 1.94, 0.001, z, 0.1, 0.014, 2.72, 0xe6dfc8)
  }
  for (let z = -69; z < 70; z += 6)
    for (const x of [-axis * 2 + curb + 0.34, -curb - 0.34])
      b.box(x, 0, z, 0.6, 0.015, 0.086, 0xc6bda9)
  // Cross streets, stop lines and a stepped skyline close the finite test block.
  for (const s of [-1, 1]) {
    const end = s * extent
    b.box(-axis, 0, end, 2 * (axis - curb), 0.012, 0.28, 0xd7d2cc)
    for (let i = -6; i <= 6; i++)
      b.box(-axis + i * 0.8, 0, end + s * 2.1, 0.42, 0.015, 2.9, 0xdcd8cd)
    for (let i = -6; i <= 6; i++) {
      const h = 8 + r() * 22,
        x = i * 10 - axis,
        z = s * (extent + 18 + r() * 4)
      const base = z * grade
      const col = [0xbbad9a, 0x9e9996, 0x817d7b, 0xcab89b][Math.floor(r() * 4)]
      row.box(x, base + h / 2 - 2, z, 10, h + 4, 8, col)
      row.box(x, base + h, z, 10.2, 0.5, 8.3, 0xd3c6b7)
      for (let j = 2; j < h - 1; j += 3)
        for (let k = -3; k <= 3; k += 2)
          row.box(x + k, base + j, z - s * 4, 1.35, 1.8, 0.12, 0x525968)
    }
  }
  b.mesh(streetBed)
  row.mesh(street)
  await save(
    'layout.json',
    JSON.stringify({
      version: 1,
      id: v.uid,
      grade,
      curb,
      axis,
      bays,
      trees,
      extent,
      parking: [v.parking[0] - v.x, v.parking[1] - v.z],
      model,
    }),
  )
  await write('street', street)
  await write('vehicle', vehicle)
  await actor(T, avatar, convert)
}

// Sample the production gait on its original skeleton into an engine-neutral clip.
async function actor(T, avatar, convert) {
  const root = avatar.root
  root.position.set(0, 0, 0)
  root.rotation.set(0, 0, 0)
  const joints = []
  root.traverseVisible((c) => {
    if (c.isMesh) {
      c.material = convert(c.material)
      const { piece, position } = c.geometry.attributes
      if (piece) {
        // The game dyes the garment in a fragment shader. Bake its panel colors here.
        const colors = []
        for (let i = 0; i < position.count; i++) {
          const part = piece.getX(i),
            x = Math.abs(position.getX(i))
          const tint =
            part > 3.5 || (part === 1 && x > 0.503)
              ? new T.Color(0xfff4e6)
              : part < 1.5
                ? fabric
                : jeans
          colors.push(...tint.toArray())
        }
        c.geometry.setAttribute(
          'color',
          new T.Float32BufferAttribute(colors, 3),
        )
        c.material.vertexColors = true
      }
    }
    if (c.isBone) {
      c.name = 'Joint' + joints.length
      joints.push({ bone: c, rot: [], pos: [] })
    }
  })
  console.log('bones', joints.length)
  const times = []
  for (let i = 0; i <= 24; i++) {
    times.push(i / 24)
    avatar.pose(
      i / 24,
      (i / 24) * Math.PI * 2,
      1,
      0,
      null,
      null,
      false,
      0,
      0,
      0,
    )
    root.updateMatrixWorld(true)
    for (const { bone, rot, pos } of joints) {
      rot.push(...bone.quaternion.toArray())
      pos.push(...bone.position.toArray())
    }
  }
  const tracks = joints.flatMap(({ bone, rot, pos }) => [
    new T.QuaternionKeyframeTrack(bone.name + '.quaternion', times, rot),
    new T.VectorKeyframeTrack(bone.name + '.position', times, pos),
  ])
  avatar.pose(0, 1.55, 0, 0, null, null, false, 0, 0, 0)
  root.updateMatrixWorld(true)
  await write('walker', root, [new T.AnimationClip('Walk', 1, tracks)])
}
