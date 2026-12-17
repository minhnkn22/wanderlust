import { el } from './hud'

// Optional, public deployment configuration. Account consent always runs on Google.
const clientId = import.meta.env.VITE_YOUTUBE_CLIENT_ID
const publicKey = import.meta.env.VITE_YOUTUBE_API_KEY
const service = 'https://www.youtube.com/'
const starters = [
  ['jfKfPfyJRdk', 'Lofi hip hop radio', 'Lofi Girl', 'Music'],
  ['LXb3EKWsInQ', 'Costa Rica in 4K', 'Jacob + Katie Schwarz', 'Outdoors'],
  ['aqz-KE-bpKQ', 'Big Buck Bunny', 'Blender', 'Films'],
  ['4xDzrJKXOOY', 'Synthwave radio', 'Lofi Girl', 'Music'],
  ['P5_GlAOCHyE', 'Spring', 'Blender', 'Films'],
  ['21X5lGlDOfg', 'NASA live', 'NASA', 'Outdoors'],
  ['DWcJFNfaw9c', 'Sleepy beats', 'Lofi Girl', 'Music'],
  ['R6MlUcmOul8', 'Sintel', 'Blender', 'Films'],
  ['e-ORhEE9VVg', 'Blank Space', 'Taylor Swift', 'Music'],
  ['eRsGyueVLvQ', 'Tears of Steel', 'Blender', 'Films'],
  ['KQ6zr6kCPj8', 'Party Rock Anthem', 'LMFAO', 'Music'],
].map(([id, title, channel, group]) => ({ id, title, channel, group }))
const urlFor = (row) =>
  service + (row.list ? 'playlist?list=' : 'watch?v=') + row.id
const storage = 'coastline.video.favorites.v1'
const link = (url) =>
  window.open(url, '_blank', 'popup,noopener,noreferrer,width=1050,height=760')
const button = (name, fn) => {
  const b = document.createElement('button')
  b.type = 'button'
  b.textContent = name
  b.onclick = fn
  return b
}
const label = (text, tag = 'span') => {
  const n = document.createElement(tag)
  n.textContent = text
  return n
}
export function library(play, message, enqueue) {
  const pane = el('video'),
    results = el('videoResults'),
    tabs = el('tubeNav'),
    connect = el('connectTube')
  const eligible = clientId && location.protocol !== 'file:'
  let grant,
    expiry,
    stamp = 0,
    initialized = false,
    active = '',
    saved = []
  try {
    saved = JSON.parse(localStorage.getItem(storage) || '[]')
      .filter((o) => /^[\w-]{11}$/.test(o.id))
      .slice(0, 60)
  } catch {}
  const titles = new Map(starters.map((row) => [row.id, row.title]))
  function clear() {
    stamp++
    grant = null
    clearTimeout(expiry)
    titles.clear()
    for (const r of starters) titles.set(r.id, r.title)
    connect.textContent = 'Connect YouTube'
    local('Explore')
  }
  function panel(name) {
    active = name
    stamp++
    pane.classList.add('browsing')
    el('browseClips').ariaPressed = 'true'
    el('deck').classList.remove('queueOpen')
    for (const node of tabs.children)
      node.setAttribute('aria-pressed', String(node.textContent === name))
    results.replaceChildren()
    results.scrollTop = 0
  }
  function save(row, b) {
    const already = saved.find((a) => a.id === row.id)
    saved = already
      ? saved.filter((a) => a.id !== row.id)
      : [
          { id: row.id, title: row.title, channel: row.channel },
          ...saved,
        ].slice(0, 60)
    try {
      localStorage.setItem(storage, JSON.stringify(saved))
    } catch {
      message('Saved for this session only.')
    }
    b.textContent = already ? '☆' : '★'
    b.ariaPressed = String(!already)
    if (active === 'Saved') local('Saved')
  }
  function card(row) {
    if (!row.id || !/^[\w-]+$/.test(row.id)) return
    titles.set(row.id, row.title)
    const item = document.createElement('div')
    item.className = 'tubeCard'
    const thumb = label('', 'div')
    thumb.className = 'coverClip'
    thumb.dataset.kind = row.group || 'Video'
    thumb.append(label(row.group || 'YouTube', 'small'))
    if (!row.list || row.image) {
      const img = new Image()
      img.alt = ''
      img.loading = 'lazy'
      img.referrerPolicy = 'no-referrer'
      img.onerror = () => img.remove()
      img.src =
        row.image || 'https://i.ytimg.com/vi/' + row.id + '/hqdefault.jpg'
      thumb.append(img)
    }
    const open = button('', () =>
      row.resource
        ? browse(row.title, row.resource, row.args)
        : play(urlFor(row)),
    )
    open.append(
      thumb,
      label(row.title, 'strong'),
      label(row.channel || 'YouTube'),
    )
    open.title = row.title
    item.append(open)
    if (!row.resource) {
      const acts = label('', 'div')
      const add = button('+ Queue', () => enqueue(urlFor(row)))
      acts.append(add)
      if (!row.list) {
        const marked = saved.some((r) => r.id === row.id)
        const star = button(marked ? '★' : '☆', () => save(row, star))
        star.ariaLabel = 'Save ' + row.title + ' on this device'
        star.title = 'Save on this device'
        star.ariaPressed = String(marked)
        acts.append(star)
      }
      item.append(acts)
    }
    results.append(item)
  }
  function local(name, query = '') {
    panel(name)
    const items = (name === 'Saved' ? saved : starters).filter(
      (o) =>
        (name === 'Explore' || name === 'Saved' || o.group === name) &&
        (!query ||
          (o.title + ' ' + o.channel + ' ' + o.group)
            .toLowerCase()
            .includes(query.toLowerCase())),
    )
    for (const item of items) card(item)
    if (!items.length)
      results.append(
        label(
          name === 'Saved'
            ? 'Choose ☆ on a video to save it on this device.'
            : 'No matches in the starter collection.',
          'p',
        ),
      )
    if (query) {
      const go = button('Search all YouTube for “' + query + '” ↗', () =>
        link(service + 'results?search_query=' + encodeURIComponent(query)),
      )
      go.className = 'fullSearch'
      results.prepend(go)
    }
    message(
      name === 'Saved'
        ? 'Saved on this device.'
        : query
          ? 'Showing local matches. Open YouTube for more results.'
          : 'Starter collection · Paste a video or playlist link to play it here.',
    )
  }
  function account(name, path) {
    panel(name)
    const box = label('', 'div')
    box.className = 'tubeAccount'
    box.append(
      label(name, 'strong'),
      label(
        'Use your YouTube account in its own window. Paste a link here to play a video while driving.',
      ),
      button('Open ' + name + ' ↗', () => link(service + path)),
    )
    if (eligible)
      box.append(button('Connect with Google', () => connect.click()))
    results.append(box)
    message('Google handles sign-in. Your password stays on Google.')
  }
  async function browse(name, resource, args = {}, page = '') {
    if (!page) panel(name)
    const serial = ++stamp
    const more = results.querySelector('.moreClips')
    if (more) more.disabled = true
    message('Loading ' + name + '…')
    try {
      const params = new URLSearchParams({
        part: 'snippet',
        maxResults: 24,
        ...args,
      })
      if (page) params.set('pageToken', page)
      const headers = grant
        ? { Authorization: 'Bearer ' + grant }
        : { 'X-Goog-Api-Key': publicKey }
      const res = await fetch(
        'https://www.googleapis.com/youtube/v3/' + resource + '?' + params,
        { headers },
      )
      if (serial !== stamp) return
      if (res.status === 401) {
        clear()
        message('Session expired. Reconnect YouTube.')
        return
      }
      if (!res.ok) throw Error()
      const json = await res.json()
      if (serial !== stamp) return
      more?.remove()
      for (const r of json.items || []) {
        const s = r.snippet
        if (!s) continue
        const info = {
          title:
            resource === 'search'
              ? s.title.replace(
                  /&(amp|quot|#39|lt|gt);/g,
                  (_, k) =>
                    ({ amp: '&', quot: '"', '#39': "'", lt: '<', gt: '>' })[k],
                )
              : s.title,
          channel: s.videoOwnerChannelTitle || s.channelTitle,
          image: s.thumbnails?.medium?.url || s.thumbnails?.default?.url,
        }
        if (resource === 'subscriptions')
          card({
            ...info,
            id: s.resourceId.channelId,
            group: 'Channel',
            resource: 'search',
            args: {
              channelId: s.resourceId.channelId,
              type: 'video',
              videoEmbeddable: true,
              order: 'date',
            },
          })
        else if (resource === 'playlists')
          card({
            ...info,
            id: r.id,
            list: true,
            group: 'Playlist',
            resource: 'playlistItems',
            args: { playlistId: r.id },
          })
        else
          card({ ...info, id: s.resourceId?.videoId || r.id?.videoId || r.id })
      }
      if (json.nextPageToken) {
        const b = button('More videos', () =>
          browse(name, resource, args, json.nextPageToken),
        )
        b.className = 'moreClips'
        results.append(b)
      }
      message(
        results.children.length
          ? name + ' · YouTube'
          : 'Nothing to show here yet.',
      )
    } catch {
      if (serial !== stamp) return
      if (more) more.disabled = false
      else if (args.q) local('Explore', args.q)
      else if (name === 'Explore') local('Explore')
      else results.append(button('Retry', () => browse(name, resource, args)))
      message(
        'YouTube couldn’t load this page. Check your connection or open YouTube.',
      )
    }
  }
  function select(name) {
    if (name === 'Explore' && (grant || publicKey))
      return browse(name, 'videos', { chart: 'mostPopular', regionCode: 'US' })
    if (name === 'Playlists')
      return grant
        ? browse(name, 'playlists', { mine: true })
        : account(name, 'feed/playlists')
    if (name === 'Subscriptions')
      return grant
        ? browse(name, 'subscriptions', { mine: true, order: 'alphabetical' })
        : account(name, 'feed/subscriptions')
    if (name === 'Liked')
      return grant
        ? browse(name, 'videos', { myRating: 'like' })
        : account(name, 'playlist?list=LL')
    if (grant || publicKey) {
      if (['Outdoors', 'Music', 'Films'].includes(name))
        return browse(name, 'search', {
          type: 'video',
          videoEmbeddable: true,
          q: {
            Music: 'coastal road trip music',
            Outdoors: 'California coast scenic travel 4K',
            Films: 'short films',
          }[name],
        })
    }
    local(name)
  }
  const full = button('Full YouTube ↗', () => {
    const q = el('videoUrl').value.trim()
    const path =
      q && !/^https?:/i.test(q)
        ? 'results?search_query=' + encodeURIComponent(q)
        : ''
    link(service + path)
  })
  full.title =
    'Browse or search in a separate window. Drag a video link back here to play it.'
  tabs.append(full)
  for (const name of [
    'Explore',
    'Music',
    'Outdoors',
    'Films',
    'Saved',
    'Playlists',
    'Subscriptions',
    'Liked',
  ])
    tabs.append(button(name, () => select(name)))
  connect.hidden = false
  connect.textContent = eligible ? 'Connect YouTube' : 'YouTube account ↗'
  connect.onclick = () => {
    if (!eligible) return link(service + 'feed/you')
    if (grant) {
      const token = grant
      clear()
      window.google.accounts.oauth2.revoke(token, () => {})
      message('Disconnected from YouTube.')
      return
    }
    if (!window.google?.accounts?.oauth2) {
      connect.disabled = true
      connect.textContent = 'Loading Google…'
      const s = document.createElement('script')
      s.src = 'https://accounts.google.com/gsi/client'
      s.onload = () => {
        connect.disabled = false
        connect.textContent = 'Continue with Google'
        message('Continue to grant read-only access to your YouTube library.')
      }
      s.onerror = () => {
        connect.disabled = false
        connect.textContent = 'Retry connection'
        message('Could not load Google sign-in.')
      }
      document.head.append(s)
      return
    }
    const client = window.google.accounts.oauth2.initTokenClient({
      client_id: clientId,
      scope: 'https://www.googleapis.com/auth/youtube.readonly',
      error_callback: () => message('Connection cancelled or pop-up blocked.'),
      callback: (r) => {
        if (!r.access_token) {
          message('YouTube permission was not granted.')
          return
        }
        grant = r.access_token
        expiry = setTimeout(
          () => {
            clear()
            message('Session expired. Reconnect YouTube.')
          },
          Number(r.expires_in) * 1000,
        )
        connect.textContent = 'Disconnect'
        select('Playlists')
      },
    })
    client.requestAccessToken()
  }
  return {
    show() {
      if (!initialized) {
        initialized = true
        select('Explore')
      }
    },
    title: (id) => titles.get(id) || id,
    playlists: () => select('Playlists'),
    search: (q) =>
      grant || publicKey
        ? browse('Search', 'search', {
            type: 'video',
            videoEmbeddable: true,
            q,
          })
        : local('Explore', q),
    cancel() {
      stamp++
    },
  }
}
