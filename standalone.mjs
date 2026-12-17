import { readdirSync, readFileSync, writeFileSync } from 'node:fs'

const out = process.argv[2] || 'dist'
const read = (path) => readFileSync(path, 'utf8')
const html = read(out + '/index.html')
const license =
  read('DATA.md') +
  '\n\n' +
  [
    '@fontsource-variable/inter',
    'three',
    '@dimforge/rapier3d-compat',
    '@fontsource/barlow',
    '@fontsource/barlow-condensed',
  ]
    .map((name) => name + '\n' + read('node_modules/' + name + '/LICENSE'))
    .join('\n\n')
const geo = JSON.parse(read('src/data/sectorKeys.json'))
  .map(
    (k) =>
      '<script type="application/json" id="block-' +
      k +
      '">' +
      read(out + '/geo/' + k + '.json') +
      '</script>',
  )
  .join('')
const output = html
  .replace('<body>', '<body>' + geo)
  .replace(
    /<script type="module" crossorigin src="([^"]+)"><\/script>/,
    (_, file) => {
      const source = read(out + file).replace(/<\/script/gi, '<\\/script')
      return '<script type="module">' + source + '</script>'
    },
  )
  .replace(/<link rel="stylesheet" crossorigin href="([^"]+)">/, (_, file) => {
    const css = read(out + file).replace(
      /url\((\/assets\/[^)]+\.(woff2?))\)/g,
      (_, asset, type) => {
        return (
          'url(data:font/' +
          type +
          ';base64,' +
          readFileSync(out + asset).toString('base64') +
          ')'
        )
      },
    )
    return '<style>' + css + '</style>'
  })
  .replace(
    '</body>',
    () =>
      '<script type="text/plain" id="licenses">' + license + '</script></body>',
  )
// Only rewrite emitted URLs. Asset documentation and Vite glob keys
// can also mention .webp paths, including old unbundled source names.
const emitted = new Set(readdirSync(out + '/assets').map(f=>'/assets/'+f))
const portable = output
  .replace(/\/assets\/rapier-[a-zA-Z0-9_-]+\.mjs/g, path =>
    'data:text/javascript;base64,' + readFileSync(out + path).toString('base64'))

  .replace(
    /(?<!\.)\/assets\/[a-zA-Z0-9_-]+\.webp/g,
    (path) =>
      emitted.has(path) ? 'data:image/webp;base64,' +
      readFileSync(out + path).toString('base64') : path,
  )
  .replace(
    /\/assets\/compass-[a-zA-Z0-9_-]+\.svg/g,
    (path) =>
      'data:image/svg+xml;base64,' +
      readFileSync(out + path).toString('base64'),
  )
writeFileSync(out + '/Wanderlust.html', portable)
writeFileSync(out + '/NOTICES.txt', license)

writeFileSync(out + '/cruzWaterfront.json', read('src/builder/cruzWaterfront.json'))

for (const name of ['westCliff','cliffCap','cliffHouses','cliffLink','cliffTrees','cliffStops']) {
  writeFileSync(out + '/geo/' + name + '.json', read('src/builder/' + name + '.json'))
}
writeFileSync(out + '/geo/cliffFootprint.js',read('src/cliffFootprint.js'))

// Include the source packs and the local footprint recipes with offline copies.
for (const name of readdirSync('src/builder').filter(f=>/^bay[A-Z].*\.json$/.test(f)))
 writeFileSync(out + '/geo/'+name,read('src/builder/'+name))
writeFileSync(out + '/geo/bayFootprint.js',read('src/bayFootprint.js'))
writeFileSync(out + '/geo/coastRail.json',read('src/data/coastRail.json'))
