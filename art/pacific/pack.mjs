import { HDRLoader } from 'three/addons/loaders/HDRLoader.js'
import { FloatType } from 'three'
import fs from 'node:fs'
for (const name of process.argv.slice(2)) {
  const {
    data,
    width: w,
    height: h,
  } = new HDRLoader().setDataType(FloatType).parse(fs.readFileSync(name).buffer)
  let mx = 0,
    px = 0,
    py = 0,
    a = []
  for (let j = 0; j < h * 0.5; j++)
    for (let i = 0; i < w; i++) {
      const v = data[(j * w + i) * 4 + 1]
      if (v > mx) {
        mx = v
        px = i / w
        py = j / h
      }
      if (j > h * 0.26) a.push(v)
    }
  a.sort((x, y) => x - y)
  const median = a[a.length >> 1]
  console.log(name, px, py, mx, median, a[Math.floor(a.length * 0.94)])
  const out = Buffer.alloc(w * h * 3)
  for (let p = 0; p < w * h; p++)
    for (let c = 0; c < 3; c++) {
      let v = (data[p * 4 + c] * 0.39) / median
      out[p * 3 + c] = Math.round(
        255 * Math.min(1, Math.pow(v / (1 + v), 0.4545)),
      )
    }
  fs.writeFileSync(name + '.rgb', out)
}
