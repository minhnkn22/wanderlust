// Renderer-independent checks for the hair, garments and shoes produced by
// art/wardrobe.py. They read the packed files the game ships.
import assert from "node:assert/strict";
import { readFileSync, existsSync, statSync, readdirSync } from "node:fs";
import { inflateSync } from "node:zlib";
import { decode, decodeCut } from "../src/wearData.js";
const here = (p) => new URL(p, import.meta.url);
const json = (p) => JSON.parse(readFileSync(here(p)));
const inputs = json("../art/wardrobe-inputs.json"),
  meta = json("../src/data/wardrobe.json");
const wear = (name) => here("../src/assets/wear/" + name);
const bin = (id) =>
  new Uint8Array(inflateSync(readFileSync(wear(id + ".bin"))));

// Provenance: every source file is hashed, every asset states CC0, and the
// packs come from the MakeHuman download host.
const sha = /^[0-9a-f]{64}$/;
for (const p of Object.values(inputs.packs)) {
  assert.ok(
    p.url.startsWith("https://files.makehumancommunity.org/asset_packs/"),
    p.url,
  );
  assert.match(p.sha256, sha);
}
const sources = [...inputs.hair, ...inputs.mouth, ...inputs.garments];
const ids = new Set();
for (const a of sources) {
  assert.ok(!ids.has(a.id), `${a.id} is unique`);
  ids.add(a.id);
  assert.equal(a.license, "CC0 1.0", a.id);
  assert.ok(
    a.author && a.source && a.stated,
    `${a.id} records author, source and the stated licence`,
  );
  assert.ok(inputs.packs[a.pack], `${a.id} names a known pack`);
  const names = Object.keys(a.files);
  assert.ok(
    names.some((n) => n.endsWith(".mhclo")) &&
      names.some((n) => n.endsWith(".obj")),
    a.id,
  );
  assert.ok(
    names.some((n) => n.endsWith(".png")),
    `${a.id} has a texture`,
  );
  for (const h of Object.values(a.files)) assert.match(h, sha);
}

// Shipped files: present, listed, and small.
const listed = new Set();
for (const item of [...meta.hair, ...meta.mouth, ...meta.garments]) {
  for (const ext of [".bin", ".webp"]) {
    const f = item.id + ext;
    assert.ok(existsSync(wear(f)), f);
    assert.ok(statSync(wear(f)).size < 150_000, `${f} stays under 150 kB`);
    listed.add(f);
  }
  assert.equal(
    statSync(wear(item.id + ".bin")).size,
    item.bytes,
    `${item.id} matches its record`,
  );
}
for (const f of readdirSync(wear("")))
  assert.ok(listed.has(f), `${f} is recorded in wardrobe.json`);
assert.deepEqual(
  meta.hair.map((h) => h.id),
  inputs.hair.map((h) => h.id),
);
assert.deepEqual(
  meta.garments.map((g) => g.id),
  inputs.garments.map((g) => g.id),
);

// The figure the garments are bound to.
const raw = inflateSync(readFileSync(here("../src/assets/figure.bin")));
const descLen = new Uint32Array(
  raw.buffer.slice(raw.byteOffset, raw.byteOffset + 4),
)[0];
const rows = JSON.parse(raw.subarray(12, 12 + descLen).toString());
assert.equal(meta.joints, rows.length, "garments use the figure joint table");
// Pattern position to standing position, as walker.js binds it.
function standing(g, i) {
  const v = [0, 1, 2].map((k) => g.position[i * 3 + k]);
  const out = [0, 0, 0];
  for (let k = 0; k < 4; k++) {
    const w = g.skinWeight[i * 4 + k] / 255;
    if (!w) continue;
    const r = rows[g.skinIndex[i * 4 + k]];
    for (let a = 0; a < 3; a++) {
      let s = r[5 + a];
      for (let b = 0; b < 3; b++) s += r[8 + a * 3 + b] * (v[b] - r[2 + b]);
      out[a] += w * s;
    }
  }
  return out;
}

// Hair: a cut in head coordinates that covers the crown and fits the format.
assert.ok(meta.hair.length >= 6, "a varied set of hair");
for (const h of meta.hair) {
  const g = decodeCut(bin(h.id));
  assert.equal(g.count, h.verts);
  assert.equal(g.index.length, h.tris * 3);
  assert.ok(
    g.index.every((i) => i < g.count),
    h.id,
  );
  let top = -1,
    low = 1,
    wide = 0;
  for (let i = 0; i < g.count; i++) {
    top = Math.max(top, g.position[i * 3 + 1]);
    low = Math.min(low, g.position[i * 3 + 1]);
    wide = Math.max(wide, Math.abs(g.position[i * 3]));
  }
  assert.ok(top > 0.22 && top < 0.28, `${h.id} reaches the crown (${top})`);
  assert.ok(low >= -0.3001, `${h.id} stays within the rigid length (${low})`);
  assert.ok(wide > 0.07 && wide < 0.15, `${h.id} is head width (${wide})`);
  assert.ok(
    g.uv.every((u) => u >= -1e-3 && u <= 1.001),
    `${h.id} UVs`,
  );
}
const lengths = meta.hair.map((h) => h.min[1]);
assert.ok(
  Math.min(...lengths) < -0.25 && Math.max(...lengths) > 0,
  "short and long cuts are both present",
);

// Garments: valid skinning and triangles, a declared slot, and a sensible place on the body.
const slots = { top: [0.75, 1.45], bottom: [0.05, 1.15], shoes: [-0.01, 0.4] };
const decoded = new Map();
for (const m of meta.garments) {
  const g = decode(bin(m.id));
  decoded.set(m.id, g);
  assert.equal(g.count, m.verts);
  assert.equal(g.index.length, m.tris * 3);
  assert.ok(
    g.index.every((i) => i < g.count),
    m.id,
  );
  assert.ok(slots[m.slot], `${m.id} slot`);
  assert.deepEqual(
    m.hides,
    { top: [1], bottom: [2], shoes: [3, 4] }[m.slot],
    `${m.id} replaces its own figure part`,
  );
  let bare = 0,
    low = Infinity,
    high = -Infinity,
    span = 0;
  for (let i = 0; i < g.count; i++) {
    let sum = 0;
    for (let k = 0; k < 4; k++) {
      sum += g.skinWeight[i * 4 + k];
      if (g.skinWeight[i * 4 + k])
        assert.ok(g.skinIndex[i * 4 + k] < rows.length);
    }
    assert.ok(Math.abs(sum - 255) <= 2, `${m.id} vertex ${i} weight ${sum}`);
    const n = Math.hypot(
      g.normal[i * 3],
      g.normal[i * 3 + 1],
      g.normal[i * 3 + 2],
    );
    assert.ok(n > 0.9 && n < 1.1, `${m.id} unit normal`);
    if (g.bare[i]) {
      bare++;
      continue;
    }
    const [x, y] = standing(g, i);
    low = Math.min(low, y);
    high = Math.max(high, y);
    span = Math.max(span, Math.abs(x));
  }
  assert.equal(bare, m.bare);
  assert.ok(
    low > slots[m.slot][0] && high < slots[m.slot][1],
    `${m.id} sits in the ${m.slot} range (${low}..${high})`,
  );
  if (m.slot === "shoes") {
    assert.ok(Math.abs(low) < 0.005, `${m.id} soles on the ground (${low})`);
    assert.ok(span < 0.2, `${m.id} under the body`);
  }
  // Left and right halves are balanced.
  let side = 0;
  for (let i = 0; i < g.count; i++) side += Math.sign(g.position[i * 3]);
  assert.ok(Math.abs(side) < g.count * 0.08, `${m.id} is symmetric (${side})`);
}
// Short sleeves and short hems bring their own skin; long ones need little.
for (const id of ["tee", "polo", "shorts", "skirt"])
  assert.ok(
    meta.garments.find((g) => g.id === id).bare > 300,
    `${id} shows skin`,
  );
for (const id of ["jeans", "slacks", "sneakers", "loafers", "boots"])
  assert.equal(meta.garments.find((g) => g.id === id).bare, 0);
assert.ok(
  new Set(meta.garments.filter((g) => g.slot === "shoes").map((g) => g.id))
    .size >= 3,
  "three shoe types",
);

// Outfits are data: any order or new combination of known pieces must merge
// into one 16-bit indexed mesh with one piece per slot.
const order = ["top", "bottom", "shoes"];
const check = (outfit) => {
  let verts = 0;
  outfit.forEach((id, slot) => {
    if (id === null) return;
    const m = meta.garments.find((g) => g.id === id);
    assert.ok(m, `outfit piece ${id} exists`);
    assert.equal(m.slot, order[slot], `${id} is worn as ${order[slot]}`);
    verts += decoded.get(id).count;
  });
  assert.ok(verts > 0 && verts < 65536, `outfit ${outfit} fits one mesh`);
};
assert.ok(meta.outfits.length >= 6);
meta.outfits.forEach(check);
[...meta.outfits].reverse().forEach(check);
const by = (slot) =>
  meta.garments.filter((g) => g.slot === slot).map((g) => g.id);
for (const top of [null, ...by("top")])
  for (const bottom of [null, ...by("bottom")])
    for (const shoes of by("shoes")) check([top, bottom, shoes]);
console.log(
  `wardrobe: ${meta.hair.length} hair, ${meta.garments.length} garments, ${meta.outfits.length} outfits, ` +
    `${[...listed].reduce((s, f) => s + statSync(wear(f)).size, 0)} bytes`,
);
