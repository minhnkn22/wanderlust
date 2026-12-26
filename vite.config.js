import { createReadStream, existsSync, mkdirSync } from 'node:fs'
import { execFileSync } from 'node:child_process'

// Serve optional, self-contained comparisons without downloading their image
// assets in the game. An in-place deploy can preserve earlier lab reports.
const reviews = new Map([
  ['/coast.html', 'lab/coastalReview.mjs'],
  ['/benchmarks.html', 'lab/benchmarks/gallery.mjs'],
  ['/coverage.html', 'lab/benchmarks/gallery.mjs'],
  ['/coverage.json', 'lab/benchmarks/gallery.mjs'],
])
export default {
  // Places and the native game carry pages of their own, which are none of this one's.
  optimizeDeps: { entries: ['**/*.html', '!places/**', '!hanoi/**', '!godot/**', '!dist/**'] },
  server: { watch: { ignored: ['**/places/**', '**/hanoi/**', '**/godot/**'] } },
  build: { emptyOutDir: process.env.KEEP_REPORTS !== '1' },
  plugins: [
    {
      name: 'wanderlust-coast-review',
      configureServer(server) {
        server.middlewares.use((req, res, next) => {
          const route = req.url?.split('?')[0]
          const generator = reviews.get(route)
          if (!generator) return next()
          const output = 'dist' + route
          if (!existsSync(output)) {
            mkdirSync('dist', { recursive: true })
            execFileSync(process.execPath, [generator])
          }
          res.setHeader(
            'Content-Type',
            route.endsWith('.json')
              ? 'application/json'
              : 'text/html; charset=utf-8',
          )
          createReadStream(output).on('error', next).pipe(res)
        })
      },
    },
  ],
}
