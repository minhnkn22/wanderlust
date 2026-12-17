# An open café on a surveyed frontage

[coffeeFront](../src/coffeeFront.js) fills an 8 m by 3.24 m opening. Give its group the same position and rotation as the furnished room. Coordinates in metres start at the threshold, with X to the visitor’s right, Y up and positive Z toward the street. The room owns the floor. The simulation owns the door opening and collision. Preserve 1 m clear to either side of the entrance and 2.25 m above it.

The café name, wood and enamel colours and the first three valid menu entries come from the operating venue. Prices reuse [money](../src/goods.js) and are stored in cents. A regional pack may supply a short subtitle. Lettering, window prices and the cup emblem share one 1,024 × 512 canvas atlas per distinct name, subtitle and printed menu. Stepped layers give the wordmark depth. Enamel tiles, walnut framing, striped canvas, brass hardware and scalloped hems use the same dimensions and colours across visits. The cup sign projects over the sidewalk so it reads along the street.

The openings, signs, folded doors, trim and canopy are an original interpretation of a California coffee shop. The storefront design is inferred. No survey established its specific materials or proportions. The only texture input is the existing [Natural Walnut Veneer](https://polyhaven.com/a/natural_walnut_veneer) colour and normal pair by Jenelle van Heerden, CC0. See [credits](../DATA.md) and [textiles](../src/textiles.js). No external font or network service is required.

## Cost and verification

One active insert submits five meshes and 3,634 triangles before shadows. Wall, enamel and timber cast shadows. The remaining two batches hold transparent glass and illuminated lettering. The glass applies an angular opacity change over the live room. The print uses a small additive illumination term. Hardware frame timing, shader compilation and picture quality require an actual render.

The geometry probe used Three.js with canvas drawing and the texture loader stubbed. It built three palettes in different orientations and repeated the first one to verify material reuse. Below 2.25 m, the nearest jamb or sill was 1.051 m off centre and the maximum street projection was 0.179 m. The lowest overhead part beyond 0.22 m clearance was 2.318 m high. All UV, colour, position and normal attributes were finite. To repeat the crossing check with an empty group containing only the insert, run the following in a test module with Three.js imported as T.

```js
const ray = new T.Raycaster()
for (const heading of [0, 1.32, 2.64, 3.96]) {
  group.position.set(11, 1, -50)
  group.rotation.y = heading
  group.updateMatrixWorld()
  const direction = new T.Vector3(0, 0, -1).applyQuaternion(group.quaternion)
  for (let i = -9; i <= 9; i++) {
    for (let h = 0.08; h < 2.24; h += 0.13) {
      ray.set(group.localToWorld(new T.Vector3(i * 0.11, h, 4)), direction)
      if (ray.intersectObjects(group.children).length) throw Error('Blocked entry')
    }
  }
}
```

For a visual check, compare the sign at walking height and from a passing car. Verify that occupants remain visible through the glazing by day and at dusk. Inspect the view from an inside seat as well.
