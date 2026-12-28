// Narrow Emscripten's _emscripten_resize_heap over-allocation step from +20% (up to +96 MiB)
// to ~4%, at least 8 MiB, at most 16 MiB, so WASM memory does not overshoot by 60-96 MiB on a single grow.
// Fails if the expected Emscripten snippet is not present in index.js exactly once.
import { readFileSync, writeFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'

export const OLD_HEAP_STEP =
  'var overGrownHeapSize=oldSize*(1+.2/cutDown);overGrownHeapSize=Math.min(overGrownHeapSize,requestedSize+100663296)'

export const NEW_HEAP_STEP =
  'var overGrownHeapSize=oldSize+Math.min(16777216,Math.max(8388608,oldSize*.04))/cutDown;overGrownHeapSize=Math.min(overGrownHeapSize,requestedSize+16777216)'

export function patchHeap(jsText) {
  const parts = jsText.split(OLD_HEAP_STEP)
  const count = parts.length - 1
  if (count !== 1) {
    throw new Error(`Expected _emscripten_resize_heap growth step exactly once in index.js, found ${count}`)
  }
  return parts.join(NEW_HEAP_STEP)
}

export function patchHeapFile(filePath) {
  const before = readFileSync(filePath, 'utf8')
  const after = patchHeap(before)
  writeFileSync(filePath, after)
}

if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1]) {
  const target = process.argv[2]
  if (!target) {
    console.error('Usage: node heap.mjs <path/to/index.js>')
    process.exit(2)
  }
  patchHeapFile(target)
}
