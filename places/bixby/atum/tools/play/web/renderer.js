// Five mistakes of Godot's simple renderer (4.7), put right on the way to the graphics card. The page changes the words of the renderer's own shader; Godot stays as it was released.
//
// Light: it turns the light of a shadowed sun into a screen colour by itself and then adds two screen colours. Two halves of a light add up to far more than the light that way, and
// whatever the sun shines on comes out white. The same draw call holds both, so here they are added as light first. A second shadowed lamp on the same thing is still added the old way.
//
// Colour: many things of one kind that bring numbers of their own (use_custom_data) and no colours are drawn as if each had brought the colour black.
//
// Corners: of the four numbers that a corner may bring in bytes or halves (CUSTOM0 to CUSTOM3) only a quarter or half arrive, since it counts them by four bytes each. Far cars were all white
// that way, for the part that says "this is paint" was lost.
//
// Shade: before it asks what lies in the shadow, it goes a little way along the direction of the surface, so that nothing shades itself. A surface that is stored the wrong way round and drawn from
// both sides is turned only later, so there it went the wrong way: a road drew rings on itself when the sun was low, and wooden poles stood dark in the sun. Here it always goes toward the eye.
//
// Bright: on a dense screen the world is drawn smaller, kept, and enlarged with the tone curve. What keeps it holds nothing brighter than white, so a sky near the sun was one flat grey and
// everything in the sun was dull. Such a store gets halves, which hold it. Only stores that are smaller than the page's picture: drawn at full size, the tone curve comes before the store.
//
// atumRenderer in the console tells how many shaders were changed, and how many looked like it and were strange: more than none means that another Godot needs other words here.
(() => {
  const base = 'frag_color.rgb *= exposure;'
  const sun = 'additive_light_color *= exposure;'
  const last = 'frag_color.rgb += additive_light_color;'
  const own = 'instance_color.zw = unpackHalf2x16(instance_color_custom_data_input.y);'
  const ask = 'vec3 base_normal_bias = normalize(normal_interp) * (1.0 - max(0.0, dot(directional_shadows[directional_shadow_index].direction, -normalize(normal_interp))));'
  const seen = window.atumRenderer = { light: 0, colour: 0, shade: 0, corners: 0, bright: 0, strange: 0 }
  const once = (text, ...parts) => parts.every((part) => text.split(part).length === 2) || (seen.strange++, false)
  const mend = (text) => {
    if (text.includes(own) && once(text, own)) {
      seen.colour++
      text = text.replace(own, `${own}\nif (instance_color_custom_data_input.x == 0u && instance_color_custom_data_input.y == 0u) instance_color = vec4(1.0);`)
    }
    if (text.includes(last) && once(text, base, sun, last)) {
      seen.light++
      text = text
        .replace(base, `atum_base = frag_color.rgb;\n${base}`)
        .replace(sun, `#ifdef BASE_PASS\nadditive_light_color += atum_base;\n#endif\n${sun}`)
        .replace(last, `#ifdef BASE_PASS\nfrag_color.rgb = additive_light_color;\n#else\n${last}\n#endif`)
        .replace('void main() {', 'vec3 atum_base = vec3(0.0);\nvoid main() {')
    }
    if (text.includes(ask) && once(text, ask)) {
      seen.shade++
      text = text.replace(ask, `vec3 atum_way = dot(normal_interp, vertex_interp) > 0.0 ? -normal_interp : normal_interp;\n${ask.replaceAll('normal_interp', 'atum_way')}`)
    }
    return text
  }
  const gl = WebGL2RenderingContext.prototype
  const send = gl.shaderSource
  gl.shaderSource = function (shader, text) { return send.call(this, shader, mend(text)) }
  // CUSTOM0 to CUSTOM3 are the places 6 to 9 of a corner, and 16 further on for where it was a frame ago.
  const BYTE = 5120, UNSIGNED_BYTE = 5121, HALF_FLOAT = 5131
  const point = gl.vertexAttribPointer
  gl.vertexAttribPointer = function (at, size, type, ...more) {
    const place = at % 16
    if (place > 5 && place < 10 && size < 3 && (type === UNSIGNED_BYTE || type === BYTE || type === HALF_FLOAT)) {
      seen.corners++
      size = type === HALF_FLOAT ? size * 2 : 4
    }
    return point.call(this, at, size, type, ...more)
  }
  // Both the store and its many-sampled copy have to change, or one cannot be poured into the other.
  const TEXTURE_2D = 3553, RGBA = 6408, RGB10_A2 = 0x8059, RGBA16F = 0x881a, RENDERBUFFER = 0x8d41, SAMPLES = 0x80a9
  const wider = (it, wide, high) => {
    if (!wide || wide > it.canvas.width * 0.75 || (globalThis.devicePixelRatio ?? 1) <= 1) return false
    // As smooth as the store that Godot asked for, or not at all. Asked each time, which is seldom: after a lost picture the answer may be another.
    const most = (kind) => Math.max(0, ...(it.getInternalformatParameter(RENDERBUFFER, kind, SAMPLES) ?? []))
    const fine = !!it.getExtension('EXT_color_buffer_float') && most(RGBA16F) >= most(RGB10_A2)
    if (fine) seen.bright++
    return fine
  }
  const picture = gl.texImage2D
  gl.texImage2D = function (...a) {
    if (a.length === 9 && a[0] === TEXTURE_2D && a[2] === RGB10_A2 && !a[8] && wider(this, a[3], a[4])) { a[2] = RGBA16F; a[6] = RGBA; a[7] = HALF_FLOAT }
    return picture.apply(this, a)
  }
  const samples = gl.renderbufferStorageMultisample
  gl.renderbufferStorageMultisample = function (target, many, kind, wide, high) {
    return samples.call(this, target, many, kind === RGB10_A2 && wider(this, wide, high) ? RGBA16F : kind, wide, high)
  }
})()
