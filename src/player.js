import { library } from './tubeLibrary'
let api
function youtube() {
  if (window.YT?.Player) return Promise.resolve(window.YT)
  if (api) return api
  api = new Promise((resolve, reject) => {
    const script = document.createElement('script')
    script.src = 'https://www.youtube.com/iframe_api'
    window.onYouTubeIframeAPIReady = () => resolve(window.YT)
    script.onerror = () => {
      api = null
      reject(Error('Player unavailable'))
    }
    document.head.append(script)
  })
  return api
}
import { floating } from './floats'
import { qrcode } from 'qrcode-generator'
import { el } from './hud'
function address(input) {
  const url = new URL(input.trim())
  const domain = url.hostname.replace(/^(www\.|m\.|music\.)/, '')
  if (
    !['https:', 'http:'].includes(url.protocol) ||
    !['youtu.be', 'youtube.com', 'youtube-nocookie.com'].includes(domain)
  )
    throw Error()
  const video =
    domain === 'youtu.be'
      ? url.pathname.split('/')[1]
      : url.searchParams.get('v') ||
        url.pathname.match(/^\/(shorts|live|embed)\/([\w-]+)/)?.[2]
  const list = url.searchParams.get('list')
  if (video && /^[\w-]{11}$/.test(video))
    return ['https://www.youtube.com/watch?v=' + video, video]
  if (list && /^[\w-]{10,100}$/.test(list))
    return [
      'https://www.youtube.com/playlist?list=' + list,
      'videoseries?list=' + list,
    ]
  throw Error()
}
// The iframe never changes parents. Reparenting it would restart the video.
export function player(show, expand, tune) {
  const shell = document.createElement('div')
  shell.id = 'playerShell'
  shell.className = 'floatFrame'
  shell.hidden = true
  shell.innerHTML = `<div id="playerGrip" title="Drag video">
    <span></span><button id="wideVideo" aria-label="Toggle cinema aspect ratio" aria-pressed="false" title="Switch between widescreen and cinema">16:9</button><button id="miniVideo" title="Minimize" aria-label="Minimize">−</button>
    <button id="dockPlayer" title="Dock" aria-label="Dock"><svg viewBox="0 0 24 24"><path d="M3 4h18v16H3zM7 8l10 8m-6 0h6v-5"/></svg></button>
    <button id="endVideo" aria-label="Close video">×</button></div>
    <div id="screen"></div><button id="videoResize" title="Resize video" aria-label="Resize video"></button>`
  document.body.appendChild(shell)
  let detached = false,
    current = '',
    control
  const video = el('screen'),
    slot = el('videoSlot'),
    pop = el('popPlayer')
  const frame = floating(shell, el('playerGrip'), slot, 'video')
  const fit = frame.fit
  const queue = [],
    message = (text) => (el('ytHint').textContent = text)
  const field = el('videoUrl')
  let advancing = false
  const load = (url, auto = false) => {
    advancing = auto
    field.value = url
    el('tube').requestSubmit()
    advancing = false
  }
  const pane = el('video')
  const catalog = library(load, message, (url) => {
    field.value = url
    el('enqueue').click()
  })
  el('browseClips').onclick = () => {
    phone(false)
    el('deck').classList.remove('queueOpen')
    pane.classList.toggle('browsing')
    el('browseClips').ariaPressed = String(pane.classList.contains('browsing'))
  }
  field.oninput = () => {
    el('tube').querySelector('[type=submit]').textContent =
      field.value && !/^https?:/i.test(field.value) ? 'Search' : 'Play'
  }

  function list() {
    const node = el('videoQueue')
    node.replaceChildren()
    if (!queue.length)
      node.textContent = 'Paste a video link and select + Queue.'
    for (const [i, [url, id]] of queue.entries()) {
      const line = document.createElement('div')
      const play = document.createElement('button'),
        remove = document.createElement('button')
      play.textContent =
        i +
        1 +
        '    ' +
        (id.startsWith('videoseries?') ? 'Playlist' : catalog.title(id))
      if (!id.includes('?')) {
        const img = document.createElement('img')
        img.alt = ''
        img.referrerPolicy = 'no-referrer'
        img.onerror = () => img.remove()
        img.src = 'https://i.ytimg.com/vi/' + id + '/default.jpg'
        play.prepend(img)
      }
      remove.textContent = '×'
      remove.ariaLabel = 'Remove from queue'
      play.onclick = () => {
        queue.splice(i, 1)
        list()
        load(url)
      }
      remove.onclick = () => {
        queue.splice(i, 1)
        list()
      }
      line.append(play, remove)
      node.append(line)
    }
  }
  el('enqueue').onclick = () => {
    try {
      if (queue.length >= 30) {
        message('Queue full')
        return
      }
      queue.push(address(field.value))
      list()
      field.value = ''
      field.oninput()
      field.blur()
      el('deck').classList.add('queueOpen')
      message('Added to the queue for this drive')
    } catch {
      message('Paste a YouTube video or playlist link to queue it.')
    }
  }
  el('clearVideos').onclick = () => {
    queue.length = 0
    list()
  }
  el('showQueue').onclick = () => {
    phone(false)
    el('deck').classList.toggle('queueOpen')
  }
  list()
  function pause() {
    control?.pauseVideo?.()
  }
  function release() {
    const old = control
    control = null
    old?.destroy?.()
  }
  function start(f) {
    if (video.firstChild !== f) return
    youtube()
      .then((yt) => {
        if (f !== video.firstChild) return
        const widget = new yt.Player(f, {
          events: {
            onReady: () => {
              if (f !== video.firstChild) return
              if (shell.hidden) pause()
              else
                message(
                  'Use the player controls for captions, volume and playback.',
                )
            },
            onStateChange: (e) => {
              if (f !== video.firstChild) return
              if (e.data === 1 && shell.hidden) pause()
              if (e.data !== 0 || !queue.length || shell.hidden) return
              const pl = widget.getPlaylist?.()
              if (pl?.length && widget.getPlaylistIndex() < pl.length - 1)
                return
              const [url] = queue.shift()
              list()
              load(url, true)
            },
            onAutoplayBlocked: () =>
              message('Press play in the video to start.'),
            onError: (e) => {
              if (f === video.firstChild)
                message(
                  'Playback unavailable (' + e.data + '). Try Open YouTube.',
                )
            },
          },
        })
        control = widget
      })
      .catch(() =>
        message(
          'Use the built-in player controls. Automatic queuing is unavailable.',
        ),
      )
  }
  document.body.insertAdjacentHTML(
    'beforeend',
    '<button id="videoEdge" class="edge" hidden aria-label="Restore video" title="Restore video"><em class="tinyPlay"></em></button>',
  )
  function minimize() {
    if (!video.firstChild) return
    if (!detached) float()
    frame.mini(el('videoEdge').hidden)
  }
  el('miniVideo').onclick = el('stashVideo').onclick = minimize
  pane.ondragover = (e) => e.preventDefault()
  pane.ondrop = (e) => {
    e.preventDefault()
    const url =
      e.dataTransfer.getData('text/uri-list') ||
      e.dataTransfer.getData('text/plain')
    try {
      address(url.trim())
      load(url.trim())
    } catch {
      message('Drop a YouTube video or playlist link.')
    }
  }
  el('videoEdge').onclick = () => frame.mini(false)
  function close() {
    pane.classList.remove('playing')
    pane.classList.add('browsing')
    el('deck').classList.remove('queueOpen')
    release()
    video.replaceChildren()
    phone(false)
    shell.hidden = el('stashVideo').disabled = pop.disabled = true
    detached = false
    frame.set(false)
    el('videoEdge').hidden = true
    slot.replaceChildren()
    el('openTube').textContent = 'Open YouTube'
    el('openTube').href = 'https://www.youtube.com/'
    current = ''
    message('Choose a video or paste a link.')
  }
  function float() {
    if (detached || !video.firstChild) return
    phone(false)
    detached = true
    frame.set(true)
    show(0)
    expand(false)
  }
  function dock() {
    frame.mini(false)
    detached = false
    shell.hidden = false
    el('videoEdge').hidden = true
    show(2)
    frame.set(false)
  }
  pop.onclick = float
  el('endVideo').onclick = close
  el('dockPlayer').onclick = dock
  el('closePlayer').onclick = close
  function phone(v) {
    el('phones').hidden = !v
    el('phoneLinks').textContent = v ? 'Back to player' : 'Open on phone'
    if (!v) {
      if (video.firstChild) {
        shell.hidden = el('stashVideo').disabled = pop.disabled = false
        requestAnimationFrame(fit)
      }
      return
    }
    if (!shell.hidden) {
      pause()
      shell.hidden = true
      el('stashVideo').disabled = pop.disabled = true
    }
    const target = el('phones')
    target.replaceChildren()
    for (const [name, url] of [
      ['YouTube', current || 'https://www.youtube.com/'],
      ['Spotify', 'https://open.spotify.com/'],
    ]) {
      const a = document.createElement('a')
      a.href = url
      a.rel = 'noopener'
      a.target = '_blank'
      const qr = qrcode(0, 'M')
      qr.addData(url)
      qr.make()
      a.innerHTML = qr.createSvgTag(4, 16) + '<b>' + name + '</b>'
      target.appendChild(a)
    }
    const info = document.createElement('span')
    info.textContent =
      'Scan to open on your phone. Sign in there. Accounts stay separate.'
    target.appendChild(info)
  }
  el('phoneLinks').onclick = () => phone(el('phones').hidden)
  el('tube').onsubmit = (e) => {
    e.preventDefault()
    try {
      if (!/^https?:/i.test(field.value.trim())) {
        phone(false)
        catalog.search(field.value.trim())
        field.blur()
        return
      }
      const [url, id] = address(field.value)
      release()
      field.value = ''
      field.oninput()
      message('Connecting to YouTube…')
      phone(false)
      tune(0)
      if (!advancing || !detached) {
        if (detached) dock()
        expand(true)
      }
      catalog.cancel()
      pane.classList.add('playing')
      pane.classList.remove('browsing')
      el('browseClips').ariaPressed = 'false'
      el('deck').classList.remove('queueOpen')
      current = url
      el('openTube').href = url
      el('openTube').textContent = 'Watch on YouTube'
      const f = document.createElement('iframe')
      f.allow = 'autoplay; encrypted-media; picture-in-picture; fullscreen'
      f.title = 'YouTube video'
      f.referrerPolicy = 'strict-origin-when-cross-origin'
      f.src =
        'https://www.youtube-nocookie.com/embed/' +
        id +
        (id.includes('?') ? '&' : '?') +
        'autoplay=1&playsinline=1'
      const source = new URL(f.src)
      source.searchParams.set('enablejsapi', '1')
      if (location.protocol !== 'file:')
        source.searchParams.set('origin', location.origin)
      f.src = source.href
      video.replaceChildren(f)
      start(f)
      slot.textContent = ''
      shell.hidden = el('stashVideo').disabled = pop.disabled = false
      el('videoUrl').blur()
      fit()
    } catch {
      message('Use a valid YouTube video or playlist link.')
    }
  }
  close()
  return {
    float,
    close,
    fit,
    play: load,
    show: catalog.show,
    active: () => !!video.firstChild,
    minimize,
    detached: () => detached,
    dock,
  }
}
