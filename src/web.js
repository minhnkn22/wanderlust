import { el } from './hud'
import { floating } from './floats'

export function external(url) {
  window.open(url, '_blank', 'popup,noopener,noreferrer,width=900,height=720')
}
export function browserApp(show, expand, tube) {
  const host = document.createElement('div')
  host.id = 'webShell'
  host.className = 'floatFrame'
  host.innerHTML = `<div id="webGrip"><strong>•••　Browser</strong><button id="webMini">—</button><button id="webDock">Dock</button><button id="webClose">×</button></div>
 <div id="webTabs"></div><form id="location"><button type="button" id="webBack" title="Back">‹</button><button type="button" id="webForward" title="Forward">›</button>
 <button type="button" id="startPage" title="Start page">⌂</button>
 <input id="address" placeholder="Enter a website or YouTube link" autocomplete="off" spellcheck="false">
 <button type="button" id="bookmark" title="Bookmark">☆</button><button id="goURL">Go</button>
 <button type="button" id="popBrowser" title="Float browser">◱</button></form>
 <section id="pages"></section>
 <div id="webNote"><span>Some sites only open in a separate window.</span><button id="webOpen">Open externally</button></div>`
  document.body.append(host)
  document.body.insertAdjacentHTML(
    'beforeend',
    '<button class="edge" id="webEdge" hidden title="Restore browser">◎</button>',
  )
  const frame = floating(host, el('webGrip'), el('webSlot'), 'web')
  const provider = [
    ['Spotify', 'https://open.spotify.com/', '#1ed760', '≋'],
    [
      'YouTube',
      'https://www.youtube.com/',
      '#fa2440',
      '<em class="tinyPlay"></em>',
    ],
    [
      'Wikipedia',
      'https://en.wikipedia.org/wiki/Malibu,_California',
      '#8394ad',
      'W',
    ],
    [
      'Maps',
      'https://www.google.com/maps/search/Malibu+CA',
      '#2688ed',
      '<em class="goOut"></em>',
    ],
  ]
  const addr = el('address')
  let tabs = [],
    active,
    marks = []
  function read(v) {
    const value = v.trim()
    if (
      !value ||
      value.length > 4096 ||
      (/^[a-z]+:/i.test(value) && !/^https:/i.test(value))
    )
      throw Error()
    const url = new URL(/^https:/i.test(value) ? value : 'https://' + value)
    if (
      url.protocol !== 'https:' ||
      !url.hostname.includes('.') ||
      url.username ||
      url.password
    )
      throw Error()
    return url
  }
  try {
    marks = JSON.parse(localStorage.getItem('coastline.marks') || '[]')
      .map((v) => read(v).href)
      .slice(0, 24)
  } catch {}
  const target = () => active.urls[active.idx]
  function button(label, callback) {
    const b = document.createElement('button')
    b.textContent = label
    b.onclick = callback
    return b
  }
  function sync() {
    const url = target()
    addr.value = url
    el('webBack').disabled = !active.idx
    el('webForward').disabled = active.idx >= active.urls.length - 1
    el('bookmark').textContent = marks.includes(url) ? '★' : '☆'
    el('bookmark').disabled = !url
    el('webOpen').hidden = !url
    const bar = el('webTabs')
    bar.replaceChildren()
    for (const t of tabs) {
      t.page.hidden = t !== active
      const b = document.createElement('div')
      b.classList.toggle('current', active === t)
      b.append(
        button(t.title, () => {
          active = t
          sync()
        }),
        button('×', () => {
          t.page.remove()
          tabs = tabs.filter((x) => x !== t)
          if (!tabs.length) newTab()
          else {
            if (t === active) active = tabs.at(-1)
            sync()
          }
        }),
      )
      bar.append(b)
    }
    bar.append(button('＋', newTab))
  }
  function newTab() {
    if (tabs.length >= 6) {
      el('webNote').firstElementChild.textContent =
        'Close a tab to open another.'
      return
    }
    const page = document.createElement('div')
    active = { page, urls: [''], idx: 0 }
    tabs.push(active)
    el('pages').append(page)
    render()
  }
  function visit(v) {
    active.urls.splice(active.idx + 1, Infinity, v)
    active.idx++
    render()
  }
  function navigate(text) {
    try {
      const url = read(text)
      const name = url.hostname.replace(/^(www|m|music)\./, '')
      addr.blur()
      if (
        ['youtube.com', 'youtu.be', 'youtube-nocookie.com'].includes(name) &&
        (url.pathname !== '/' || url.searchParams.has('list')) &&
        (/^\/(watch|embed|shorts|playlist|live)/.test(url.pathname) ||
          name === 'youtu.be')
      ) {
        show(2)
        tube.play(url.href)
        return
      }
      visit(url.href)
    } catch {
      addr.setCustomValidity('Enter an HTTPS website address.')
      addr.reportValidity()
    }
  }
  function render() {
    const page = active.page,
      href = target()
    page.replaceChildren()
    el('webNote').firstElementChild.textContent =
      'Some sites only open in a separate window.'
    if (!href) {
      active.title = 'New tab'
      const home = document.createElement('div')
      home.className = 'webHome'
      home.innerHTML =
        '<h2>Favorites</h2><div class="favorites"></div><h3>Bookmarks</h3>'
      for (const [name, url, color, symbol] of provider) {
        const b = button('', () =>
          name === 'YouTube'
            ? show(2)
            : name === 'Wikipedia'
              ? navigate(url)
              : external(url),
        )
        b.innerHTML =
          '<b style="background:' +
          color +
          '">' +
          symbol +
          '</b><span>' +
          name +
          (name === 'Spotify' || name === 'Maps'
            ? ' <em class="goOut"></em>'
            : '') +
          '</span>'
        home.querySelector('.favorites').append(b)
      }
      for (const m of marks) {
        const b = button(
          new URL(m).hostname.replace('www.', '') +
            '  ·  ' +
            new URL(m).pathname,
          () => navigate(m),
        )
        b.className = 'savedSite'
        home.append(b)
      }
      if (!marks.length)
        home.insertAdjacentHTML(
          'beforeend',
          '<p>Use ☆ to save the current address on this device.</p>',
        )
      page.append(home)
    } else {
      const url = new URL(href)
      active.title = url.hostname.replace(/^www\./, '')
      if (
        /(^|\.)(spotify\.com|google\.com|youtube\.com|spotify\.link|youtu\.be)$/.test(
          url.hostname,
        )
      ) {
        const card = document.createElement('div')
        card.className = 'webHome'
        const title = document.createElement('h2')
        title.textContent = active.title
        card.append(
          title,
          'Use your account in the official player or website.',
          button('Open in a separate window', () => external(href)),
        )
        page.append(card)
      } else {
        const f = document.createElement('iframe')
        f.sandbox = 'allow-scripts allow-forms'
        f.title = active.title
        f.referrerPolicy = 'no-referrer'
        f.src = href
        page.append(f)
      }
    }
    sync()
  }
  addr.oninput = () => addr.setCustomValidity('')
  el('location').onsubmit = (e) => {
    e.preventDefault()
    navigate(addr.value)
  }
  el('startPage').onclick = () => visit('')
  el('webOpen').onclick = () => external(target())
  el('webBack').onclick = () => {
    active.idx--
    render()
  }
  el('webForward').onclick = () => {
    active.idx++
    render()
  }
  el('bookmark').onclick = () => {
    const m = target()
    marks = marks.includes(m)
      ? marks.filter((b) => b !== m)
      : [m, ...marks].slice(0, 24)
    try {
      localStorage.setItem('coastline.marks', JSON.stringify(marks))
    } catch {}
    sync()
  }
  el('popBrowser').onclick = () => {
    frame.set(true)
    show(0)
    expand(false)
  }
  el('webMini').onclick = () => {
    host.hidden = true
    el('webEdge').hidden = false
  }
  el('webEdge').onclick = () => {
    host.hidden = false
    el('webEdge').hidden = true
    frame.fit()
  }
  function dock() {
    host.hidden = false
    el('webEdge').hidden = true
    frame.set(false)
  }
  el('webDock').onclick = () => {
    dock()
    show(5)
  }
  el('webClose').onclick = () => {
    dock()
    host.hidden = true
    tabs = []
    el('pages').replaceChildren()
    newTab()
  }
  newTab()
  host.hidden = true
  return {
    dock,
    update(visible) {
      if (!frame.detached()) {
        host.hidden = !visible
        if (visible) frame.fit()
      }
    },
  }
}
