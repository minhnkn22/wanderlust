// Stationary counterpart of src/rangeGrid.js rangePatch. The short native
// corridor fits in one grid with no runtime swaps or cracks between rings.
import { readFileSync } from 'node:fs'
import { inflateSync } from 'node:zlib'
import { rangeGrid } from '../src/rangeGrid.js'
import { roadGrid } from '../src/roadSurvey.js'
import ranges from '../src/data/ranges.json' with { type: 'json' }
import coast from '../src/data/coastal.json' with { type: 'json' }

// Same XZ sign convention as drivePath.project: positive toward the
// inland side on the northbound survey. Keep enough range for a full cell.
function roadDistance(path, x, z) {
  let best = Infinity
  let side = 1
  for (let i = 1; i < path.length; i++) {
    const a = path[i - 1]
    const dx = path[i].x - a.x
    const dz = path[i].z - a.z
    const length2 = dx * dx + dz * dz
    if (!length2) continue
    const u = x - a.x
    const v = z - a.z
    const t = Math.min(1, Math.max(0, (u * dx + v * dz) / length2))
    const distance2 = (u - t * dx) ** 2 + (v - t * dz) ** 2
    if (distance2 < best) {
      best = distance2
      side = v * dx < u * dz ? -1 : 1
    }
  }
  return side * Math.min(128, Math.sqrt(best))
}

export function coastalDepth(path) {
  const field = (name) =>
    inflateSync(readFileSync('src/assets/' + name + '.bin'))
  const grid = rangeGrid(ranges, field('ranges'))
  const heights = field('coastal')
  const local = roadGrid(
    coast,
    new Int16Array(heights.buffer, heights.byteOffset, heights.length / 2),
    field('cover'),
  )
  const { spacing } = grid
  const vertices = [],
    normals = [],
    uv = [],
    indices = []
  const bounds = (axis) => {
    const values = path.map((p) => p[axis])
    const reach = 5632 // 5350 m radial draw plus beach/pier offset
    return [
      Math.floor((Math.min(...values) - reach) / spacing),
      Math.ceil((Math.max(...values) + reach) / spacing),
    ]
  }
  const [west, east] = bounds('x'),
    [north, south] = bounds('z')
  const width = east - west + 1
  const height = (x, z) => grid.at(x, z) ?? -4
  for (let j = north; j <= south; j++) {
    for (let i = west; i <= east; i++) {
      const x = i * spacing,
        z = j * spacing,
        y = height(i, j)
      const k = vertices.length / 3
      vertices.push(x, y, z)
      uv.push(local.shoreGround(x, z) ?? y, roadDistance(path, x, z))
      const dx = height(i - 1, j) - height(i + 1, j),
        dz = height(i, j - 1) - height(i, j + 1)
      const length = Math.hypot(dx, 2 * spacing, dz)
      normals.push(dx / length, (2 * spacing) / length, dz / length)
      if (i === west || j === north) continue
      const a = k - width - 1,
        b = k - width,
        c = k - 1
      if ([a, b, c, k].some((v) => vertices[3 * v + 1] > 0 || uv[2 * v] > 0))
        indices.push(a, c, b, c, k, b)
    }
  }
  // Water-only cells have no triangles. Keep boundary vertices shared with
  // land, but don't ship the rest of the submerged grid to the renderer.
  // Compact in survey order after computing normals from the full field.
  const remap = new Int32Array(vertices.length / 3).fill(-1)
  for (const i of indices) remap[i] = 0
  let count = 0
  for (let i = 0; i < remap.length; i++) {
    if (remap[i] < 0) continue
    remap[i] = count
    vertices.copyWithin(count * 3, i * 3, i * 3 + 3)
    normals.copyWithin(count * 3, i * 3, i * 3 + 3)
    uv.copyWithin(count * 2, i * 2, i * 2 + 2)
    count++
  }
  vertices.length = normals.length = count * 3
  uv.length = count * 2
  for (let i = 0; i < indices.length; i++) indices[i] = remap[indices[i]]

  return [
    new Float32Array(vertices),
    new Float32Array(normals),
    new Float32Array(uv),
    new Int32Array(indices),
  ]
}

export function rangeShader(section) {
  const block = (start, end) => start + section('rangeScene', start, end)
  return `
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
varying vec3 slope;
varying vec3 ray;
varying vec3 geo;
varying float roadSpan;
uniform vec3 rangeSun;
uniform vec3 air;
uniform vec4 climate;
uniform float extinction;
void vertex() {
    ray = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz - CAMERA_POSITION_WORLD;
    float nearHeight = UV.x;
    vec3 position = VERTEX;
    ${block('float edge=', 'slope=normal;')}
    slope = NORMAL;
    roadSpan = abs(UV.y);
    geo = VERTEX + vec3(0.,heightOffset,0.);
    vec4 mv = vec4(mat3(VIEW_MATRIX)*ray,1.);
    POSITION = PROJECTION_MATRIX*mv;
    // Keep triangles crossing the far plane. Resolve their depth per pixel.
    POSITION.z = max(0., POSITION.z);
}
${block('float hash(', 'void main()')}
void fragment() {
    ${block('float d=length(ray);', 'gl_FragColor=')}
    // Low survey terrain overlaps the level road. Keep its silhouette,
    // but depth-sort that strip behind streamed road sections. Check both
    // signed and unsigned distance so a sign flip off the path can't cut in.
    float verge = max(abs(UV.y), roadSpan-32.);
    float road = (1.-smoothstep(18.,28.,verge))
               * (1.-smoothstep(8.,18.,ray.y+CAMERA_POSITION_WORLD.y));
    float adjusted = d + .85*road*max(0.,1200.-d);
    // Forward+ reverse Z. Reserve only the last 0.001% of each frustum
    // for out-of-range relief, still ordered by inverse distance.
    float reciprocal = PROJECTION_MATRIX[3][2]*FRAGCOORD.w*(d/adjusted);
    DEPTH = max(reciprocal-PROJECTION_MATRIX[2][2], reciprocal*.00001);
    // The browser film pass lifts low tones and adds directional aerosol
    // light. Match the ACES toe on relief only, leaving storms alone.
    float backlit = max(0.,dot(ray/d,rangeSun));
    float marine = exp(-max(ray.y/d,0.)*6.);
    float aerosol = smoothstep(.0,.74,backlit)*marine;
    color += vec3(.37,.53,.65)*aerosol*.49*day*(1.-warm)*(1.-cloud);
    color += vec3(.010,.016,.029)*(1.-day)*(1.-cloud);
    vec3 gain = mix(vec3(.81,.79,.85),vec3(.88,.92,.98),warm);
    ALBEDO = color*mix(vec3(1.),gain,day*(1.-cloud));
}
`
}
