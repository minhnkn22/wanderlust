// A few ways out of the game, each in a tab of its own.
import { h, icon, mark, put } from '../ui.js'
import { say } from '../words.js'

export function web(pane, layer) {
  const tile = (sign, title, line, url) =>
    h('a', { class: 'wl-tile', href: url, target: '_blank', rel: 'noopener noreferrer' }, h('i', {}, icon(sign)), h('b', { text: title }), h('span', { text: line }), h('small', { text: new URL(url).hostname.replace('www.', '') }))
  const wiki = tile('guide', 'Wikipedia', '', 'https://en.wikipedia.org/wiki/California_State_Route_1')
  const maps = tile('map', 'Google Maps', say('web.maps'), 'https://www.google.com/maps/search/?api=1&query=Malibu+CA')
  pane.append(
    h('div', { class: 'wl-tiles' }, tile('music', 'Spotify', say('web.music'), 'https://open.spotify.com/'), tile('video', 'YouTube', say('web.video'), 'https://www.youtube.com/'), wiki, maps),
    h('p', { class: 'wl-quiet wl-foot' }, icon('out'), h('span', { text: say('web.opens') })),
  )
  return {
    tick(s) {
      const near = layer.guide.nearest()
      put(wiki.children[2], say('web.wiki', { place: near?.title ?? 'Highway 1' }))
      const read = near?.links.find(([, url]) => url.startsWith('https://en.wikipedia.org/'))?.[1]
      if (read) mark(wiki, 'href', read)
      if (typeof s.lat === 'number' && typeof s.lon === 'number') mark(maps, 'href', `https://www.google.com/maps/search/?api=1&query=${s.lat.toFixed(4)}%2C${s.lon.toFixed(4)}`)
    },
  }
}
