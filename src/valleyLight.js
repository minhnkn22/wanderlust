// World-space, 20 m lattice. Adjacent cells sample the same border even
// across terrain LOD changes. Distant slopes use the corridor DEM, leaving
// nearby occluders (plants, traffic and buildings) to the shadow map.
export function valleyLight(points, x0, z0, height, size = 160) {
  const n = 8,
    step = size / n,
    width = n + 1
  const field = new Uint8Array(width * width * 4)
  for (let i = 0; i <= n; i++)
    for (let j = 0; j <= n; j++) {
      const x = x0 + i * step,
        z = z0 + j * step,
        h = height(x, z)
      if (h == null) continue
      let east = 0,
        south = 0,
        west = 0,
        north = 0
      for (const d of [step * 2, step * 4, step * 7, step * 11]) {
        east = Math.max(east, ((height(x + d, z) ?? h) - h) / d)
        south = Math.max(south, ((height(x, z + d) ?? h) - h) / d)
        west = Math.max(west, ((height(x - d, z) ?? h) - h) / d)
        north = Math.max(north, ((height(x, z - d) ?? h) - h) / d)
      }
      const k = (i * width + j) * 4
      field[k] = Math.round(Math.min(1, east) * 255)
      field[k + 1] = Math.round(Math.min(1, south) * 255)
      field[k + 2] = Math.round(Math.min(1, west) * 255)
      field[k + 3] = Math.round(
        Math.min(1, (east + south + west + north) * 0.58) * 255,
      )
    }
  const data = new Uint8Array((points.length / 3) * 4)
  for (let a = 0, b = 0; a < points.length; a += 3, b += 4) {
    const x = (points[a] - x0) / step,
      z = (points[a + 2] - z0) / step
    const i = Math.min(n - 1, Math.floor(x)),
      j = Math.min(n - 1, Math.floor(z))
    const u = x - i,
      v = z - j
    for (let c = 0; c < 4; c++) {
      const k = (i * width + j) * 4 + c,
        l = k + width * 4
      data[b + c] = Math.round(
        ((1 - v) * field[k] + v * field[k + 4]) * (1 - u) +
          ((1 - v) * field[l] + v * field[l + 4]) * u,
      )
    }
  }
  return data
}

// East, south and west span the equinox path. The last component is a
// proxy for the fraction of open sky lost to the surrounding land.
export const terrainShade = /* glsl */ `
  float slope=mix(valley.x,valley.z,step(shoreSun.x,0.));
  float south=max(0.,shoreSun.z);
  float across=abs(shoreSun.x);
  float ridgeAngle=(across*slope+south*valley.y)/max(.001,across+south);
  float cutoff=ridgeAngle*length(shoreSun.xz);
  float shade=(1.-smoothstep(cutoff-.09,cutoff+.067,shoreSun.y))*
    smoothstep(.015,.115,shoreSun.y)*smoothstep(.015,.095,cutoff)*(1.-shoreCloud);
  float reach=smoothstep(14.,43.,edge)*(1.-sandWeight);
  vec3 skylight=mix(vec3(1.),vec3(.56,.604,.72),valley.w);
  skylight*=mix(vec3(1.),vec3(.32,.412,.54),shade);
  outgoingLight*=mix(vec3(1.),skylight,reach);
`
