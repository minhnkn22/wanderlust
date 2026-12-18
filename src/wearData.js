// Packed wardrobe layouts from art/wardrobe.py, free of any renderer so the
// lab can check the shipped files in Node.

// Typed arrays for one garment. Layout matches art/wardrobe.py `garment`.
export function decode(bytes) {
  const [n, k] = new Uint32Array(
    bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + 8),
  );
  let c = 8;
  const take = (Type, count) => {
    const a = new Type(
      bytes.buffer.slice(
        bytes.byteOffset + c,
        bytes.byteOffset + c + count * Type.BYTES_PER_ELEMENT,
      ),
    );
    c += count * Type.BYTES_PER_ELEMENT;
    c += -c & 3;
    return a;
  };
  // Positions, normals and UVs are contiguous 16-bit blocks.
  const words = new Int16Array(
    bytes.buffer.slice(bytes.byteOffset + c, bytes.byteOffset + c + n * 16),
  );
  c += n * 16;
  return {
    count: n,
    position: Float32Array.from(words.subarray(0, n * 3), (v) => v / 14000),
    normal: Float32Array.from(words.subarray(n * 3, n * 6), (v) => v / 32767),
    uv: Float32Array.from(words.subarray(n * 6, n * 8), (v) => v / 30000),
    skinIndex: take(Uint8Array, n * 4),
    skinWeight: take(Uint8Array, n * 4),
    index: take(Uint16Array, k),
    bare: take(Uint8Array, n),
  };
}

// A hair cut in head coordinates, in the layout src/identity.js reads.
export function decodeCut(bytes) {
  const [n, k] = new Uint32Array(
    bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + 8),
  );
  const words = new Int16Array(
    bytes.buffer.slice(bytes.byteOffset + 8, bytes.byteOffset + 8 + n * 10),
  );
  const position = new Float32Array(n * 3),
    uv = new Float32Array(n * 2);
  for (let i = 0; i < n; i++) {
    for (let j = 0; j < 3; j++) position[i * 3 + j] = words[i * 5 + j] / 1e5;
    for (let j = 0; j < 2; j++) uv[i * 2 + j] = words[i * 5 + 3 + j] / 30000;
  }
  const index = new Uint16Array(
    bytes.buffer.slice(
      bytes.byteOffset + 8 + n * 10,
      bytes.byteOffset + 8 + n * 10 + k * 2,
    ),
  );
  return { count: n, position, uv, index };
}
