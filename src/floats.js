import { el } from './hud'
export function floating(shell, grip, slot, name) {
  if (name === 'video') return picture(shell, grip, slot)
  let drag,
    layout,
    detached = false
  const key = 'coastline.layout.' + name
  try {
    layout = JSON.parse(localStorage.getItem(key))
  } catch {}
  function move(x, y) {
    shell.style.left =
      Math.max(0, Math.min(innerWidth - shell.offsetWidth, x)) + 'px'
    shell.style.top =
      Math.max(0, Math.min(innerHeight - shell.offsetHeight, y)) + 'px'
  }
  function save() {
    if (!detached || !shell.offsetWidth) return
    layout = {
      x: shell.offsetLeft,
      y: shell.offsetTop,
      w: shell.offsetWidth,
      h: shell.offsetHeight,
    }
    try {
      localStorage.setItem(key, JSON.stringify(layout))
    } catch {}
  }
  function fit() {
    if (shell.hidden) return
    if (detached) {
      move(shell.offsetLeft, shell.offsetTop)
      return
    }
    const r = slot.getBoundingClientRect()
    shell.style.visibility = r.width ? 'visible' : 'hidden'
    Object.assign(shell.style, {
      width: r.width + 'px',
      height: r.height + 'px',
      left: r.x + 'px',
      top: r.y + 'px',
    })
  }
  function set(v) {
    save()
    detached = v
    shell.classList.toggle('floating', v)
    if (v) {
      shell.style.visibility = 'visible'
      shell.style.width = (layout?.w || Math.min(515, innerWidth * 0.43)) + 'px'
      shell.style.height =
        (layout?.h ||
          (name === 'web'
            ? Math.min(490, innerHeight * 0.68)
            : Math.min(332, innerWidth * 0.242 + 40))) + 'px'
      move(
        layout?.x ??
          (name === 'web' ? 22 : innerWidth - shell.offsetWidth - 28),
        layout?.y ?? 96,
      )
    } else fit()
  }
  shell.onpointerdown = () =>
    document
      .querySelectorAll('.floatFrame')
      .forEach((f) => f.classList.toggle('front', shell === f))
  grip.onpointerdown = (e) => {
    if (e.target.closest('button')) return
    drag = [e.clientX - shell.offsetLeft, e.clientY - shell.offsetTop]
    grip.setPointerCapture(e.pointerId)
  }
  grip.onpointermove = (e) => {
    if (drag) move(e.clientX - drag[0], e.clientY - drag[1])
  }
  grip.onlostpointercapture = () => {
    drag = null
    save()
  }
  new ResizeObserver(fit).observe(slot)
  new ResizeObserver(() => {
    if (detached) {
      fit()
      save()
    }
  }).observe(shell)
  addEventListener('resize', fit)
  return { set, fit, detached: () => detached }
}
// Keep the same browsing context, position and size when stowing video.
function picture(shell, grip, slot) {
  const key = 'coastline.layout.video.v2'
  let layout,
    floating = false,
    small = false,
    drag = null,
    timer
  try {
    const o = JSON.parse(localStorage.getItem(key))
    if (o && [o.x, o.y, o.w].every(Number.isFinite)) layout = o
  } catch {}
  const edge = () => el('videoEdge')
  const clamp = (v, a, b) => Math.min(Math.max(a, b), Math.max(a, v))
  let aspect = layout?.aspect === 2.39 ? 2.39 : 16 / 9
  const bounds = () => ({ w: innerWidth - 22, h: innerHeight - 57 })
  const wide = el('wideVideo')
  let min = Math.ceil(200 * aspect)
  function updateRatio() {
    min = Math.ceil(200 * aspect)
    wide.ariaPressed = String(aspect > 2)
    wide.textContent = aspect > 2 ? '2.39' : '16:9'
  }
  updateRatio()
  wide.onclick = () => {
    const r = shell.getBoundingClientRect()
    const expand = aspect < 2
    aspect = expand ? 2.39 : 16 / 9
    updateRatio()
    if (small) fit()
    else {
      const w = Math.max(min, r.height * aspect)
      position(r.x > innerWidth / 2 ? r.right - w : r.x, r.y, w)
      save()
    }
    wake()
  }
  function position(x, y, w) {
    const limit = bounds()
    w = clamp(w, min, Math.min(limit.w, limit.h * aspect))
    const h = w / aspect
    Object.assign(shell.style, {
      width: w + 'px',
      height: h + 'px',
      left: clamp(x, 11, innerWidth - 11 - w) + 'px',
      top: clamp(y, 44, innerHeight - 13 - h) + 'px',
      visibility: 'visible',
    })
  }
  function save() {
    if (small || !floating || shell.hidden) return
    const { x, y, width: w } = shell.getBoundingClientRect()
    layout = { x, y, w, aspect }
    try {
      localStorage.setItem(key, JSON.stringify(layout))
    } catch {}
  }
  function fit() {
    if (shell.hidden) return
    if (!floating) {
      const r = slot.getBoundingClientRect()
      Object.assign(shell.style, {
        visibility: r.width ? 'visible' : 'hidden',
        width: r.width + 'px',
        height: r.height + 'px',
        left: r.x + 'px',
        top: r.y + 'px',
      })
    } else {
      const w = layout?.w ?? clamp(innerWidth * 0.285, 384, 448)
      position(layout?.x ?? innerWidth - w - 25, layout?.y ?? 72, w)
    }
  }
  function mini(v) {
    if (!floating || v === small) return
    save()
    small = v
    shell.inert = v
    shell.classList.toggle('cornerPlayer', v)
    edge().hidden = !v
    el('miniVideo').hidden = v
    fit()
  }
  function wake() {
    clearTimeout(timer)
    shell.classList.add('toolsUp')
    timer = setTimeout(() => {
      if (!drag) shell.classList.remove('toolsUp')
    }, 650)
  }
  function set(v) {
    save()
    if (small) mini(false)
    floating = v
    shell.classList.toggle('floating', v)
    fit()
    if (v) wake()
  }
  shell.addEventListener('pointerenter', wake)
  shell.addEventListener('pointerleave', () => {
    if (!drag) shell.classList.remove('toolsUp')
  })
  shell.addEventListener('keydown', wake)
  shell.addEventListener('pointerdown', () =>
    document
      .querySelectorAll('.floatFrame')
      .forEach((f) => f.classList.toggle('front', shell === f)),
  )
  function wire(handle, dir) {
    handle.onpointerdown = (e) => {
      if (
        !floating ||
        drag ||
        e.button !== 0 ||
        (!dir && e.target.closest('button'))
      )
        return
      e.preventDefault()
      e.stopPropagation()
      const rect = shell.getBoundingClientRect()
      if (small) {
        mini(false)
        position(rect.x, rect.y, rect.width)
      }
      drag = { id: e.pointerId, x: e.clientX, y: e.clientY, rect }
      handle.setPointerCapture(e.pointerId)
      shell.classList.add('adjusting')
      wake()
    }
    handle.onpointermove = (e) => {
      wake()
      if (!drag || drag.id !== e.pointerId) return
      const dx = e.clientX - drag.x,
        dy = e.clientY - drag.y,
        r = drag.rect
      if (!dir) {
        position(r.x + dx, r.y + dy, r.width)
        return
      }
      const west = dir.includes('w'),
        north = dir.includes('n')
      const dw = /[ew]/.test(dir) ? dx * (west ? -1 : 1) : 0
      const dh = /[ns]/.test(dir) ? dy * (north ? -1 : 1) * aspect : 0
      const w = clamp(
        r.width + (Math.abs(dw) > Math.abs(dh) ? dw : dh),
        min,
        Math.min(bounds().w, bounds().h * aspect),
      )
      const h = w / aspect
      position(west ? r.right - w : r.left, north ? r.bottom - h : r.top, w)
    }
    handle.onlostpointercapture = () => {
      drag = null
      shell.classList.remove('adjusting')
      save()
      wake()
    }
    if (dir)
      handle.onkeydown = (e) => {
        if (
          !['ArrowRight', 'ArrowLeft', 'ArrowUp', 'ArrowDown'].includes(e.code)
        )
          return
        e.stopPropagation()
        e.preventDefault()
        const r = shell.getBoundingClientRect()
        if (small) mini(false)
        position(
          r.x,
          r.y,
          r.width + (['ArrowRight', 'ArrowUp'].includes(e.code) ? 24 : -24),
        )
        save()
      }
  }
  wire(grip, '')
  for (const dir of ['n', 's', 'w', 'e', 'nw', 'ne', 'sw', 'se']) {
    const node =
      dir === 'se' ? el('videoResize') : document.createElement('div')
    node.className = 'videoHandle ' + dir
    if (dir !== 'se') shell.append(node)
    wire(node, dir)
  }
  new ResizeObserver(() => {
    if (!floating) fit()
  }).observe(slot)
  addEventListener('resize', fit)
  return { set, fit, mini, detached: () => floating }
}
