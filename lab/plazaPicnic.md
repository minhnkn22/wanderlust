# Wharf picnic furniture

Use `plazaPicnic(group, seed, low)` in a local group at deck height. Long
boards follow X, the two attached benches face one another across Z, and
+Y is up. The collision rectangle is 2.24 × 1.86 m. The canopy projects
1.554 m from the centre before wind, with the hem above 2.12 m. Use
`picnicSeats()` and `picnicSize` from `src/builder/picnic.js` for simulation.
The table top is 0.79 m high and the seats are 0.47 m high.

Seat indices start on the negative Z side, left to right, then repeat
on the positive Z side. A data entry can reserve specific seats for
guests. The independent seaward deck frame allows rotation and placement
on any level promenade. Furniture and colours are inferred details.

The existing Malibu picnic, umbrella and patio recipes supplied the
construction reference. The primary renderer reuses the café walnut
veneer, clothing weave normal map, sea wind, dusk factor and geometry
batch. The original trestles, bevelled slats, canopy, hardware and
contact shade are generated from source. No downloaded assets, new
dependencies, textures or individual point lights are needed.

Run `node lab/plazaPicnic.mjs` with Node 24. The check covers all four
canopy colours, repeatable geometry, shade and timing shader assembly,
standing clearance, service areas and rays through the sitting points.
The configured first platform has ten reachable player seats and two
guest reservations. The check also queries the real layout at a 34 cm
walking radius.

| Per table | Meshes | Triangles | Local geometry bytes |
| --- | ---: | ---: | ---: |
| Full | 4 | 3,750 | 441,000 |
| Economy | 4 | 1,326 | 152,568 |

Counts exclude shared textures and shadow passes. Economy reduces panel
and rib detail and omits fasteners, small lights and the condiment set.
Verify the backlit stripes and shadows at noon and the warm downlights
at dusk in the rendered wharf views. The Node check does not compile GLSL
or measure frame time.
