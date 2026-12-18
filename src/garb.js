// Modelled garments and shoes for the measured figure, from art/wardrobe.py.
// Each piece is in pattern space with the figure's joint order, so it binds
// to the walking skeleton unchanged. An outfit is merged into one skinned
// mesh; the figure's own generated part for each covered slot is left out.
import * as T from "three";
import { unpack } from "./meshkit";
import { decode } from "./wearData.js";
import wardrobe from "./data/wardrobe.json" with { type: "json" };
import tee from "./assets/wear/tee.bin?inline&url";
import polo from "./assets/wear/polo.bin?inline&url";
import sweater from "./assets/wear/sweater.bin?inline&url";
import jeans from "./assets/wear/jeans.bin?inline&url";
import slacks from "./assets/wear/slacks.bin?inline&url";
import shorts from "./assets/wear/shorts.bin?inline&url";
import skirt from "./assets/wear/skirt.bin?inline&url";
import sneakers from "./assets/wear/sneakers.bin?inline&url";
import loafers from "./assets/wear/loafers.bin?inline&url";
import boots from "./assets/wear/boots.bin?inline&url";
import teeMap from "./assets/wear/tee.webp?inline";
import poloMap from "./assets/wear/polo.webp?inline";
import sweaterMap from "./assets/wear/sweater.webp?inline";
import jeansMap from "./assets/wear/jeans.webp?inline";
import slacksMap from "./assets/wear/slacks.webp?inline";
import shortsMap from "./assets/wear/shorts.webp?inline";
import skirtMap from "./assets/wear/skirt.webp?inline";
import sneakersMap from "./assets/wear/sneakers.webp?inline";
import loafersMap from "./assets/wear/loafers.webp?inline";
import bootsMap from "./assets/wear/boots.webp?inline";

const files = {
  tee: [tee, teeMap],
  polo: [polo, poloMap],
  sweater: [sweater, sweaterMap],
  jeans: [jeans, jeansMap],
  slacks: [slacks, slacksMap],
  shorts: [shorts, shortsMap],
  skirt: [skirt, skirtMap],
  sneakers: [sneakers, sneakersMap],
  loafers: [loafers, loafersMap],
  boots: [boots, bootsMap],
};
// `?wear=off` keeps the figure's generated clothes and the earlier three
// hair styles, for before and after captures.
export const fitted =
  typeof location === "undefined" ||
  new URLSearchParams(location.search).get("wear") !== "off";
export const garments = Object.fromEntries(
  wardrobe.garments.map((g) => [g.id, g]),
);
export const outfits = wardrobe.outfits;
const slots = ["top", "bottom", "shoes"];

const pieces = new Map();
function piece(id) {
  if (!pieces.has(id)) pieces.set(id, decode(unpack(files[id][0])));
  return pieces.get(id);
}
const maps = new Map();
const blank = new T.DataTexture(new Uint8Array([255, 255, 255, 255]), 1, 1);
blank.needsUpdate = true;
function mapOf(id) {
  if (!id) return blank;
  if (!maps.has(id)) {
    const map = new T.TextureLoader().load(files[id][1]);
    map.flipY = false;
    map.colorSpace = T.SRGBColorSpace;
    map.wrapS = map.wrapT = T.ClampToEdgeWrapping;
    maps.set(id, map);
  }
  return maps.get(id);
}

// One geometry per combination. `layer` selects the piece's texture; 3 is skin.
const merged = new Map();
function geometry(ids) {
  const key = ids.join("|");
  if (merged.has(key)) return merged.get(key);
  const parts = ids
    .map((id, slot) => (id ? [piece(id), slot] : null))
    .filter(Boolean);
  const n = parts.reduce((s, [p]) => s + p.count, 0),
    k = parts.reduce((s, [p]) => s + p.index.length, 0);
  const out = {
    position: new Float32Array(n * 3),
    normal: new Float32Array(n * 3),
    uv: new Float32Array(n * 2),
    skinIndex: new Uint8Array(n * 4),
    skinWeight: new Uint8Array(n * 4),
    layer: new Float32Array(n),
  };
  const index = new Uint16Array(k);
  let at = 0,
    ia = 0;
  for (const [p, slot] of parts) {
    for (const [name, size] of [
      ["position", 3],
      ["normal", 3],
      ["uv", 2],
      ["skinIndex", 4],
      ["skinWeight", 4],
    ])
      out[name].set(p[name], at * size);
    for (let i = 0; i < p.count; i++) out.layer[at + i] = p.bare[i] ? 3 : slot;
    for (let i = 0; i < p.index.length; i++) index[ia + i] = p.index[i] + at;
    at += p.count;
    ia += p.index.length;
  }
  const g = new T.BufferGeometry();
  g.setAttribute("position", new T.BufferAttribute(out.position, 3));
  g.setAttribute("normal", new T.BufferAttribute(out.normal, 3));
  g.setAttribute("uv", new T.BufferAttribute(out.uv, 2));
  g.setAttribute("skinIndex", new T.BufferAttribute(out.skinIndex, 4));
  g.setAttribute("skinWeight", new T.BufferAttribute(out.skinWeight, 4, true));
  g.setAttribute("layer", new T.BufferAttribute(out.layer, 1));
  g.setIndex(new T.BufferAttribute(index, 1));
  g.userData.shared = true;
  merged.set(key, g);
  return g;
}

// The figure with some of its generated parts left out. Attributes are shared.
const stripped = new WeakMap();
export function without(g, hidden) {
  const part = g.attributes.part;
  if (!part || !hidden.length) return g;
  const key = [...hidden].sort().join();
  let table = stripped.get(g);
  if (!table) stripped.set(g, (table = new Map()));
  if (table.has(key)) return table.get(key);
  const a = g.index.array,
    ids = [];
  for (let i = 0; i < a.length; i += 3)
    if (!hidden.includes(part.getX(a[i]))) ids.push(a[i], a[i + 1], a[i + 2]);
  const out = new T.BufferGeometry();
  for (const [name, attr] of Object.entries(g.attributes))
    out.setAttribute(name, attr);
  out.setIndex(ids);
  out.userData.shared = true;
  out.userData.source = g;
  out.userData.hidden = hidden;
  table.set(key, out);
  return out;
}

function cloth(look) {
  const m = new T.MeshStandardMaterial({
    map: mapOf(look.top),
    roughness: 0.84,
    side: T.DoubleSide,
  });
  const colour = (c) => (c?.isColor ? c : new T.Color(c ?? 0xffffff));
  const uniforms = {
    mapB: { value: mapOf(look.bottom) },
    mapC: { value: mapOf(look.shoes) },
    tintA: { value: colour(garments[look.top]?.tint ? look.shirt : null) },
    tintB: { value: colour(garments[look.bottom]?.tint ? look.dye : null) },
    pigment: { value: colour(look.skin) },
  };
  m.userData.local = true;
  m.userData.garb = uniforms;
  m.customProgramCacheKey = () => "garb";
  m.onBeforeCompile = (s) => {
    Object.assign(s.uniforms, uniforms);
    s.vertexShader =
      "attribute float layer; varying float vLayer;\n" +
      s.vertexShader.replace(
        "#include <begin_vertex>",
        "#include <begin_vertex>\n vLayer=layer;",
      );
    s.fragmentShader =
      "varying float vLayer; uniform sampler2D mapB,mapC; uniform vec3 tintA,tintB,pigment;\n" +
      s.fragmentShader.replace(
        "#include <map_fragment>",
        `
      vec3 a=texture2D(map,vMapUv).rgb*tintA, b=texture2D(mapB,vMapUv).rgb*tintB, c=texture2D(mapC,vMapUv).rgb;
      diffuseColor.rgb=vLayer<.5?a:vLayer<1.5?b:vLayer<2.5?c:pigment*vec3(1.1,1.,.95);`,
      );
  };
  return m;
}

// Dress a bound figure. `look` names a piece per slot (or none to keep the
// figure's own part) and carries the person's shirt, trouser and skin colour.
export function wear(skin, look) {
  const ids = slots.map((s) => (files[look[s]] ? look[s] : null));
  if (!fitted || !skin.geometry.attributes.part || !ids.some(Boolean))
    return null;
  const hidden = ids.flatMap((id) => (id ? garments[id].hides : []));
  skin.geometry = without(
    skin.geometry.userData.source ?? skin.geometry,
    hidden,
  );
  const mesh = new T.SkinnedMesh(
    geometry(ids),
    cloth({ ...look, top: ids[0], bottom: ids[1], shoes: ids[2] }),
  );
  mesh.name = "Garb";
  mesh.bind(skin.skeleton, skin.bindMatrix);
  mesh.bindMode = skin.bindMode;
  mesh.castShadow = mesh.receiveShadow = true;
  mesh.frustumCulled = false;
  skin.add(mesh);
  return mesh;
}

// A stable outfit for a passer-by from the same number that picks the face.
export function outfitFor(pick) {
  const [top, bottom, shoes] = outfits[(pick >> 1) % outfits.length];
  return { top, bottom, shoes };
}

// Back to the figure's own generated clothes, for comparison views.
export function undress(skin) {
  const worn = skin.getObjectByName("Garb");
  if (worn) {
    skin.remove(worn);
    worn.material.dispose();
  }
  skin.geometry = skin.geometry.userData.source ?? skin.geometry;
}

// Shoes alone, for a figure whose body geometry is swapped by `dress`.
// `entry` is that figure's row in identity.js `wardrobe`.
export function shod(skin, entry, shoes = "sneakers") {
  const mesh = wear(skin, { shoes });
  if (mesh && entry)
    for (const k of [5, 6]) entry[k] = without(entry[k], garments[shoes].hides);
  return mesh;
}
