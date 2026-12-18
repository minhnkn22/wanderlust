// Runs inside headless Chromium, driven by bake.mjs. Turns a full-detail
// tree into: a simplified trunk, foliage cluster cards with a colour and a
// tangent-space normal atlas, and two whole-tree far views.
// Source frame: metres, +Y up, as exported. Nothing is rescaled here.
import * as T from 'three'
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js'
import { MeshoptSimplifier } from 'meshopt/meshopt_simplifier.js'

const renderer = new T.WebGLRenderer({ antialias: false, alpha: true })
renderer.setClearColor(0, 0)
document.body.appendChild(renderer.domElement)

function rng(seed) {
  let a = seed >>> 0
  return () => {
    a = (a + 0x6d2b79f5) >>> 0
    let t = a
    t = Math.imul(t ^ (t >>> 15), t | 1)
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61)
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296
  }
}

// Symmetric 3 x 3 eigenvectors by Jacobi rotation, largest first.
function axes(c) {
  const a = [
    [c[0], c[1], c[2]],
    [c[1], c[3], c[4]],
    [c[2], c[4], c[5]],
  ]
  const v = [
    [1, 0, 0],
    [0, 1, 0],
    [0, 0, 1],
  ]
  for (let sweep = 0; sweep < 24; sweep++)
    for (const [p, q] of [
      [0, 1],
      [0, 2],
      [1, 2],
    ]) {
      if (Math.abs(a[p][q]) < 1e-12) continue
      const th = 0.5 * Math.atan2(2 * a[p][q], a[q][q] - a[p][p])
      const cs = Math.cos(th),
        sn = Math.sin(th)
      for (let k = 0; k < 3; k++) {
        const x = a[k][p],
          y = a[k][q]
        a[k][p] = cs * x - sn * y
        a[k][q] = sn * x + cs * y
      }
      for (let k = 0; k < 3; k++) {
        const x = a[p][k],
          y = a[q][k]
        a[p][k] = cs * x - sn * y
        a[q][k] = sn * x + cs * y
      }
      for (let k = 0; k < 3; k++) {
        const x = v[k][p],
          y = v[k][q]
        v[k][p] = cs * x - sn * y
        v[k][q] = sn * x + cs * y
      }
    }
  return [0, 1, 2]
    .sort((i, j) => a[j][j] - a[i][i])
    .map((i) => new T.Vector3(v[0][i], v[1][i], v[2][i]).normalize())
}

function centroids(g) {
  const p = g.attributes.position.array,
    ix = g.index.array,
    n = ix.length / 3,
    out = new Float32Array(n * 3)
  for (let t = 0; t < n; t++)
    for (let k = 0; k < 3; k++)
      out[t * 3 + k] =
        (p[ix[t * 3] * 3 + k] +
          p[ix[t * 3 + 1] * 3 + k] +
          p[ix[t * 3 + 2] * 3 + k]) /
        3
  return out
}

function nearest(c, i, centres, k) {
  let best = 0,
    bd = Infinity
  for (let j = 0; j < k; j++) {
    const dx = c[i] - centres[j * 3],
      dy = c[i + 1] - centres[j * 3 + 1],
      dz = c[i + 2] - centres[j * 3 + 2],
      d = dx * dx + dy * dy + dz * dz
    if (d < bd) {
      bd = d
      best = j
    }
  }
  return best
}

// Seeded k-means on a sample of leaf triangle centroids.
function cluster(c, k, seed) {
  const r = rng(seed),
    n = c.length / 3,
    m = Math.min(n, 240000),
    sample = new Float32Array(m * 3)
  for (let i = 0; i < m; i++) {
    const j = Math.floor(r() * n)
    sample.set(c.subarray(j * 3, j * 3 + 3), i * 3)
  }
  const centres = new Float32Array(k * 3),
    far = new Float32Array(m).fill(Infinity)
  let pick = 0
  for (let j = 0; j < k; j++) {
    centres.set(sample.subarray(pick * 3, pick * 3 + 3), j * 3)
    let best = -1
    for (let i = 0; i < m; i++) {
      const dx = sample[i * 3] - centres[j * 3],
        dy = sample[i * 3 + 1] - centres[j * 3 + 1],
        dz = sample[i * 3 + 2] - centres[j * 3 + 2]
      far[i] = Math.min(far[i], dx * dx + dy * dy + dz * dz)
      if (far[i] > best) {
        best = far[i]
        pick = i
      }
    }
  }
  for (let it = 0; it < 16; it++) {
    const sum = new Float64Array(k * 4)
    for (let i = 0; i < m; i++) {
      const j = nearest(sample, i * 3, centres, k)
      sum[j * 4] += sample[i * 3]
      sum[j * 4 + 1] += sample[i * 3 + 1]
      sum[j * 4 + 2] += sample[i * 3 + 2]
      sum[j * 4 + 3]++
    }
    for (let j = 0; j < k; j++)
      if (sum[j * 4 + 3])
        for (let a = 0; a < 3; a++)
          centres[j * 3 + a] = sum[j * 4 + a] / sum[j * 4 + 3]
  }
  return centres
}

const bakeMaterial = (map, alphaMap) =>
  new T.ShaderMaterial({
    side: T.DoubleSide,
    uniforms: {
      map: { value: map },
      alphaMap: { value: alphaMap },
      cut: { value: alphaMap ? 1 : 0 },
      mode: { value: 0 },
      centre: { value: new T.Vector3() },
      radii: { value: new T.Vector3(1, 1, 1) },
      shade: { value: 0 },
    },
    vertexShader: `
      varying vec2 vUv; varying vec3 vN; varying vec3 vW;
      void main(){
        vUv=uv; vN=normalMatrix*normal; vW=position;
        gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);
      }`,
    fragmentShader: `
      uniform sampler2D map, alphaMap; uniform float cut, shade; uniform int mode;
      uniform vec3 centre, radii;
      varying vec2 vUv; varying vec3 vN; varying vec3 vW;
      void main(){
        if(cut>.5 && texture2D(alphaMap,vUv).g<.5) discard;
        if(mode==0){
          // Invented occlusion: darker toward the middle of the crown.
          float depth=length((vW-centre)/radii);
          float ao=mix(1.-shade,1.,smoothstep(.3,.95,depth));
          gl_FragColor=vec4(texture2D(map,vUv).rgb*ao,1.);
        } else {
          vec3 n=normalize(vN); if(n.z<0.) n=-n;
          gl_FragColor=vec4(n*.5+.5,1.);
        }
      }`,
  })

// Render a list of meshes through an orthographic frame and return the
// box-filtered colour (straight alpha) and normal cells, rows bottom-up.
function shoot(meshes, frame, size, ss) {
  const { centre, right, up, normal, hw, hh, depth } = frame
  const cam = new T.OrthographicCamera(-hw, hw, hh, -hh, 0.01, 2 * depth + 0.02)
  cam.position.copy(centre).addScaledVector(normal, depth + 0.01)
  cam.up.copy(up)
  cam.lookAt(centre)
  cam.updateMatrixWorld()
  const big = size * ss,
    target = new T.WebGLRenderTarget(big, big, { depthBuffer: true }),
    scene = new T.Scene()
  for (const m of meshes) scene.add(m)
  const raw = [0, 1].map((mode) => {
    for (const m of meshes) m.material.uniforms.mode.value = mode
    renderer.setRenderTarget(target)
    renderer.clear()
    renderer.render(scene, cam)
    const px = new Uint8Array(big * big * 4)
    renderer.readRenderTargetPixels(target, 0, 0, big, big, px)
    return px
  })
  renderer.setRenderTarget(null)
  target.dispose()
  for (const m of meshes) scene.remove(m)
  const colour = new Uint8Array(size * size * 4),
    norm = new Uint8Array(size * size * 4)
  let covered = 0
  for (let y = 0; y < size; y++)
    for (let x = 0; x < size; x++) {
      let a = 0,
        r = 0,
        g = 0,
        b = 0,
        nx = 0,
        ny = 0,
        nz = 0
      for (let v = 0; v < ss; v++)
        for (let u = 0; u < ss; u++) {
          const i = ((y * ss + v) * big + x * ss + u) * 4
          if (!raw[0][i + 3]) continue
          a++
          r += raw[0][i]
          g += raw[0][i + 1]
          b += raw[0][i + 2]
          nx += raw[1][i] - 127.5
          ny += raw[1][i + 1] - 127.5
          nz += raw[1][i + 2] - 127.5
        }
      const o = (y * size + x) * 4
      if (!a) continue
      covered += a / (ss * ss)
      colour[o] = r / a
      colour[o + 1] = g / a
      colour[o + 2] = b / a
      colour[o + 3] = Math.round((255 * a) / (ss * ss))
      const l = Math.hypot(nx, ny, nz) || 1
      norm[o] = 127.5 + (127.5 * nx) / l
      norm[o + 1] = 127.5 + (127.5 * ny) / l
      norm[o + 2] = 127.5 + (127.5 * nz) / l
      norm[o + 3] = 255
    }
  return { colour, norm, coverage: covered / (size * size) }
}

// Grow colour and normal into the empty texels so filtering and mip levels
// never mix in black. Alpha is left as rendered.
function dilate(colour, norm, size, passes) {
  let filled = new Uint8Array(size * size)
  for (let i = 0; i < size * size; i++) filled[i] = colour[i * 4 + 3] ? 1 : 0
  for (let p = 0; p < passes; p++) {
    const next = filled.slice()
    for (let y = 0; y < size; y++)
      for (let x = 0; x < size; x++) {
        const i = y * size + x
        if (filled[i]) continue
        let n = 0
        const s = [0, 0, 0, 0, 0, 0]
        for (const [dx, dy] of [
          [1, 0],
          [-1, 0],
          [0, 1],
          [0, -1],
        ]) {
          const u = x + dx,
            v = y + dy
          if (u < 0 || v < 0 || u >= size || v >= size) continue
          const j = v * size + u
          if (!filled[j]) continue
          n++
          for (let k = 0; k < 3; k++) {
            s[k] += colour[j * 4 + k]
            s[k + 3] += norm[j * 4 + k]
          }
        }
        if (!n) continue
        for (let k = 0; k < 3; k++) {
          colour[i * 4 + k] = s[k] / n
          norm[i * 4 + k] = s[k + 3] / n
        }
        norm[i * 4 + 3] = 255
        next[i] = 1
      }
    filled = next
  }
  // Whatever is still empty takes the cell's mean, not black.
  const mean = [0, 0, 0]
  let n = 0
  for (let i = 0; i < size * size; i++)
    if (filled[i]) {
      n++
      for (let k = 0; k < 3; k++) mean[k] += colour[i * 4 + k]
    }
  for (let i = 0; i < size * size; i++)
    if (!filled[i]) {
      for (let k = 0; k < 3; k++) colour[i * 4 + k] = n ? mean[k] / n : 0
      norm.set([128, 128, 255, 255], i * 4)
    }
}

function blit(atlas, width, cell, size, col, row) {
  for (let y = 0; y < size; y++)
    atlas.set(
      cell.subarray(y * size * 4, (y + 1) * size * 4),
      ((row * size + y) * width + col * size) * 4,
    )
}

function subset(g, list) {
  const out = new T.BufferGeometry()
  for (const k of ['position', 'normal', 'uv'])
    out.setAttribute(k, g.attributes[k])
  const src = g.index.array,
    ix = new Uint32Array(list.length * 3)
  for (let i = 0; i < list.length; i++)
    ix.set(src.subarray(list[i] * 3, list[i] * 3 + 3), i * 3)
  out.setIndex(new T.BufferAttribute(ix, 1))
  return out
}

// Raise the allowed error until the budget is met. Every vertex of this
// kind of export sits on a UV or normal seam, so seams must be allowed to
// move. Pruning drops twigs too thin to survive; the cards carry those.
async function simplify(g, target, flags) {
  await MeshoptSimplifier.ready
  const pos = g.attributes.position.array,
    uv = g.attributes.uv.array
  let ix, error, limit
  for (limit = 0.004; limit < 0.2; limit *= 1.5) {
    ;[ix, error] = MeshoptSimplifier.simplify(
      new Uint32Array(g.index.array),
      pos,
      3,
      target * 3,
      limit,
      flags,
    )
    if (ix.length / 3 <= target * 1.2) break
  }
  const remap = new Map(),
    position = [],
    uvs = [],
    index = []
  for (const i of ix) {
    if (!remap.has(i)) {
      remap.set(i, position.length / 3)
      position.push(pos[i * 3], pos[i * 3 + 1], pos[i * 3 + 2])
      uvs.push(uv[i * 2], uv[i * 2 + 1])
    }
    index.push(remap.get(i))
  }
  const out = new T.BufferGeometry()
  out.setAttribute('position', new T.Float32BufferAttribute(position, 3))
  out.setAttribute('uv', new T.Float32BufferAttribute(uvs, 2))
  out.setIndex(index)
  out.computeVertexNormals()
  return { geometry: out, error, limit }
}

const post = (name, bytes) =>
  fetch('/out/' + name, { method: 'POST', body: bytes }).then((r) => {
    if (!r.ok) throw Error('post ' + name)
  })

window.bake = async (cfg) => {
  const gltf = await new GLTFLoader().loadAsync(cfg.gltf)
  gltf.scene.updateMatrixWorld(true)
  const parts = {}
  gltf.scene.traverse((o) => {
    if (!o.isMesh) return
    const role = Object.keys(cfg.roles).find(
      (k) => cfg.roles[k] === o.material.name,
    )
    if (!role) throw Error('Unassigned material ' + o.material.name)
    const g = o.geometry
    g.applyMatrix4(o.matrixWorld)
    if (o.material.map) o.material.map.colorSpace = T.NoColorSpace
    parts[role] = { g, map: o.material.map }
  })
  for (const k of ['trunk', 'branches', 'leaves'])
    if (!parts[k]) throw Error('Missing ' + k)
  const raw = async (url) => {
    const t = await new T.TextureLoader().loadAsync(url)
    t.flipY = false
    t.colorSpace = T.NoColorSpace
    t.anisotropy = 8
    t.needsUpdate = true
    return t
  }
  const alpha = await raw(cfg.alpha)
  // A sharper leaf map than the one the glTF names, when one is pinned.
  if (cfg.leaves) parts.leaves.map = await raw(cfg.leaves)
  const source = {}
  for (const [k, p] of Object.entries(parts)) {
    p.g.computeBoundingBox()
    source[k] = {
      triangles: p.g.index.count / 3,
      vertices: p.g.attributes.position.count,
      min: p.g.boundingBox.min.toArray(),
      max: p.g.boundingBox.max.toArray(),
    }
  }

  // Crown ellipsoid from the leaves, used for baked shade and, in the game,
  // for the rounded shading normal.
  const lc = centroids(parts.leaves.g),
    bc = centroids(parts.branches.g)
  const box = parts.leaves.g.boundingBox,
    crownCentre = box.getCenter(new T.Vector3()),
    crownRadii = box.getSize(new T.Vector3()).multiplyScalar(0.5)
  const mats = {
    leaves: bakeMaterial(parts.leaves.map, alpha),
    branches: bakeMaterial(parts.branches.map),
    trunk: bakeMaterial(parts.trunk.map),
  }
  for (const m of Object.values(mats)) {
    m.uniforms.centre.value.copy(crownCentre)
    m.uniforms.radii.value.copy(crownRadii)
  }
  mats.leaves.uniforms.shade.value = cfg.shade
  mats.branches.uniforms.shade.value = cfg.shade

  const k = cfg.clusters,
    centres = cluster(lc, k, cfg.seed)
  const members = Array.from({ length: k }, () => ({ leaves: [], branches: [] }))
  for (let t = 0; t < lc.length / 3; t++)
    members[nearest(lc, t * 3, centres, k)].leaves.push(t)
  for (let t = 0; t < bc.length / 3; t++)
    members[nearest(bc, t * 3, centres, k)].branches.push(t)

  // Frame every cluster: principal axes and the extent of its leaves.
  const frames = []
  for (let j = 0; j < k; j++) {
    const list = members[j].leaves
    if (list.length < cfg.minLeaves) continue
    const mean = [0, 0, 0]
    for (const t of list) for (let a = 0; a < 3; a++) mean[a] += lc[t * 3 + a]
    for (let a = 0; a < 3; a++) mean[a] /= list.length
    const cov = [0, 0, 0, 0, 0, 0]
    for (const t of list) {
      const x = lc[t * 3] - mean[0],
        y = lc[t * 3 + 1] - mean[1],
        z = lc[t * 3 + 2] - mean[2]
      cov[0] += x * x
      cov[1] += x * y
      cov[2] += x * z
      cov[3] += y * y
      cov[4] += y * z
      cov[5] += z * z
    }
    const e = axes(cov)
    e[2].crossVectors(e[0], e[1])
    const lo = [Infinity, Infinity, Infinity],
      hi = [-Infinity, -Infinity, -Infinity]
    for (const t of list) {
      const x = lc[t * 3] - mean[0],
        y = lc[t * 3 + 1] - mean[1],
        z = lc[t * 3 + 2] - mean[2]
      for (let a = 0; a < 3; a++) {
        const q = x * e[a].x + y * e[a].y + z * e[a].z
        lo[a] = Math.min(lo[a], q)
        hi[a] = Math.max(hi[a], q)
      }
    }
    const centre = new T.Vector3(...mean)
    for (let a = 0; a < 3; a++) centre.addScaledVector(e[a], (lo[a] + hi[a]) / 2)
    frames.push({
      j,
      e,
      centre,
      half: lo.map((v, a) => (hi[a] - v) / 2 + cfg.pad),
      leaves: list.length,
    })
  }

  // A few full clusters are baked at high resolution and reused for every
  // cluster of similar proportions. Taken at even steps through the fuller
  // half of the clusters, so the choice is stable for a given seed.
  const ranked = [...frames].sort((a, b) => a.leaves - b.leaves || a.j - b.j)
  const reps = Array.from({ length: cfg.textures }, (_, i) =>
    ranked[
      Math.floor(
        ranked.length * (0.5 + (0.45 * (i + 0.5)) / cfg.textures),
      )
    ],
  )
  const { cell, grid, supersample: ss } = cfg,
    width = cell * grid
  const colourAtlas = new Uint8Array(width * width * 4),
    normalAtlas = new Uint8Array(width * width * 4)
  for (let i = 0; i < width * width; i++)
    normalAtlas.set([128, 128, 255, 255], i * 4)
  // Two views per baked cluster: [right, up] axis pairs into the frame.
  const views = [
    [0, 1, 2],
    [0, 2, 1],
  ]
  const textures = []
  reps.forEach((f, i) => {
    const meshes = [
      new T.Mesh(subset(parts.leaves.g, members[f.j].leaves), mats.leaves),
      new T.Mesh(subset(parts.branches.g, members[f.j].branches), mats.branches),
    ]
    views.forEach(([r, u, n], v) => {
      const slot = i * 2 + v
      if (slot >= grid * grid - cfg.barkCells) throw Error('Atlas is full')
      const shot = shoot(
        meshes,
        {
          centre: f.centre,
          right: f.e[r],
          up: f.e[u],
          normal: new T.Vector3().crossVectors(f.e[r], f.e[u]),
          hw: f.half[r],
          hh: f.half[u],
          depth: f.half[n],
        },
        cell,
        ss,
      )
      dilate(shot.colour, shot.norm, cell, cfg.dilate)
      blit(colourAtlas, width, shot.colour, cell, slot % grid, Math.floor(slot / grid))
      blit(normalAtlas, width, shot.norm, cell, slot % grid, Math.floor(slot / grid))
      textures.push({ cluster: f.j, view: v, cell: [slot % grid, Math.floor(slot / grid)], coverage: shot.coverage })
    })
    for (const m of meshes) m.geometry.dispose()
  })
  const pick = rng(cfg.seed ^ 0x51ed)
  const cards = []
  for (const f of frames) {
    // The baked cluster closest in proportion stretches least.
    let best = 0,
      cost = Infinity
    reps.forEach((r, i) => {
      const c =
        f.half.reduce((s, h, a) => s + Math.abs(Math.log(h / r.half[a])), 0) +
        0.6 * pick()
      if (c < cost) {
        cost = c
        best = i
      }
    })
    views.forEach(([r, u], v) => {
      cards.push({
        cluster: f.j,
        texture: best,
        centre: f.centre.toArray(),
        right: f.e[r].toArray(),
        up: f.e[u].toArray(),
        normal: new T.Vector3().crossVectors(f.e[r], f.e[u]).toArray(),
        hw: f.half[r],
        hh: f.half[u],
        cell: textures[best * 2 + v].cell,
        mirror: pick() < 0.5,
        leaves: f.leaves,
      })
    })
  }

  // Whole-tree side views for the distant and Light-graphics stand-in.
  const all = new T.Box3()
  for (const p of Object.values(parts)) all.union(p.g.boundingBox)
  const whole = [
    new T.Mesh(parts.leaves.g, mats.leaves),
    new T.Mesh(parts.branches.g, mats.branches),
    new T.Mesh(parts.trunk.g, mats.trunk),
  ]
  const mid = all.getCenter(new T.Vector3()),
    half = all.getSize(new T.Vector3()).multiplyScalar(0.5)
  const fs = cfg.farCell,
    farColour = new Uint8Array(fs * 2 * fs * 4),
    far = []
  ;[
    [new T.Vector3(1, 0, 0), half.x, half.z],
    [new T.Vector3(0, 0, -1), half.z, half.x],
  ].forEach(([right, hw, depth], i) => {
    const up = new T.Vector3(0, 1, 0),
      normal = new T.Vector3().crossVectors(right, up)
    const shot = shoot(
      whole,
      { centre: mid, right, up, normal, hw, hh: half.y, depth },
      fs,
      ss,
    )
    dilate(shot.colour, shot.norm, fs, cfg.dilate)
    for (let y = 0; y < fs; y++)
      farColour.set(
        shot.colour.subarray(y * fs * 4, (y + 1) * fs * 4),
        (y * fs * 2 + i * fs) * 4,
      )
    far.push({
      centre: mid.toArray(),
      right: right.toArray(),
      hw,
      hh: half.y,
      coverage: shot.coverage,
    })
  })

  const trunk = await simplify(parts.trunk.g, cfg.trunkTriangles, ['Permissive'])
  const boughs = await simplify(parts.branches.g, cfg.boughTriangles, [
    'Permissive',
    'Prune',
  ])
  const tg = trunk.geometry,
    bg = boughs.geometry
  // Radius of the trunk where it meets the ground, for collision data.
  const tp = tg.attributes.position.array
  tg.computeBoundingBox()
  const base = tg.boundingBox.min.y
  // Flare at the ground, and the stem above the flare for collision data.
  const slice = (lo, hi) => {
    const b = new T.Box2()
    for (let i = 0; i < tp.length; i += 3)
      if (tp[i + 1] >= base + lo && tp[i + 1] < base + hi)
        b.expandByPoint(new T.Vector2(tp[i], tp[i + 2]))
    return b
  }
  const foot = slice(0, 0.6),
    footCentre = foot.getCenter(new T.Vector2()),
    footSize = foot.getSize(new T.Vector2()),
    stemSize = slice(1, 1.8).getSize(new T.Vector2())

  await post('colour.rgba', colourAtlas)
  await post('normal.rgba', normalAtlas)
  await post('far.rgba', farColour)
  await post('trunk.position', tg.attributes.position.array)
  await post('trunk.normal', tg.attributes.normal.array)
  await post('trunk.uv', tg.attributes.uv.array)
  await post('trunk.index', new Uint32Array(tg.index.array))
  await post('boughs.position', bg.attributes.position.array)
  await post('boughs.normal', bg.attributes.normal.array)
  await post('boughs.uv', bg.attributes.uv.array)
  await post('boughs.index', new Uint32Array(bg.index.array))
  window.baked = { parts, mats, alpha, trunk: tg }
  return {
    source,
    bounds: { min: all.min.toArray(), max: all.max.toArray() },
    crown: { centre: crownCentre.toArray(), radii: crownRadii.toArray() },
    foot: {
      centre: [footCentre.x, base, footCentre.y],
      radius: Math.max(footSize.x, footSize.y) / 2,
      stem: Math.max(stemSize.x, stemSize.y) / 2,
    },
    atlas: { width, cell, grid },
    farAtlas: { width: fs * 2, height: fs },
    cards,
    textures,
    far,
    trunk: {
      triangles: tg.index.count / 3,
      vertices: tg.attributes.position.count,
      error: trunk.error,
    },
    boughs: {
      triangles: bg.index.count / 3,
      vertices: bg.attributes.position.count,
      error: boughs.error,
    },
  }
}

// Reference renders of the untouched source, lit simply, for the review
// sheet. The baked side of the sheet is rendered by the game's own module.
window.reference = async (views, size) => {
  const { parts, alpha } = window.baked
  const scene = new T.Scene()
  scene.add(new T.HemisphereLight(0xcfe2ff, 0x6a5c48, 1.5))
  const sun = new T.DirectionalLight(0xfff1d8, 2.6)
  sun.position.set(-8, 14, 9)
  scene.add(sun)
  for (const [k, p] of Object.entries(parts)) {
    p.map.colorSpace = T.SRGBColorSpace
    p.map.needsUpdate = true
    scene.add(
      new T.Mesh(
        p.g,
        new T.MeshLambertMaterial({
          map: p.map,
          side: T.DoubleSide,
          ...(k === 'leaves' ? { alphaMap: alpha, alphaTest: 0.5 } : {}),
        }),
      ),
    )
  }
  renderer.setSize(size, size)
  renderer.setClearColor(0x9fb8d6, 1)
  const cam = new T.PerspectiveCamera(40, 1, 0.1, 400)
  const out = []
  for (const [eye, aim] of views) {
    cam.position.set(...eye)
    cam.lookAt(...aim)
    renderer.render(scene, cam)
    out.push(renderer.domElement.toDataURL('image/png'))
  }
  return out
}
