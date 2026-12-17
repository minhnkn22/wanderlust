import { usual, hoursLabel } from './localLife'
import { bill, tips, configure } from './cafe'
import { money } from './goods'
import './cafe.css'
export function cafeMenu(root, v, pack, onPay, service = 'Counter service') {
  let gratuity = 0
  const rows = []
  const menu = v.menu
  const last = usual(pack, v)
  const section = (row) =>
    row.section || (row.item === 'meal' ? 'Kitchen' : 'Drinks')
  const groups = [...new Set(menu.map(section))]
  const full = groups.length > 2
  root.classList.add('coffeehouse')
  root.classList.toggle('dayMenu', full)
  function item(row) {
    const choices = Object.entries(row.options ?? {})
      .map(
        ([name, values]) =>
          `<label>${name}<select data-option="${name}" aria-label="${row.name} · ${name}">${values.map(([title, price]) => `<option value="${title}">${title}${price ? ' +' + money(price) : ''}</option>`).join('')}</select></label>`,
      )
      .join('')
    return `<div class="dish"><button data-menu="${row.id}"><i style="background:${row.color}"></i><span>${row.name}${row.detail ? '<em>' + row.detail + '</em>' : ''}</span><b>${money(row.price)}</b> ＋</button>${choices}</div>`
  }
  const pad = document.createElement('div')
  pad.className = 'orderDesk'
  pad.innerHTML = `<div class="board"><small>${service.toUpperCase()}　 /　 ${v.staff.toUpperCase()}</small><h1>${v.name}</h1>
 ${v.hours ? '<small>Kitchen · ' + hoursLabel(v) + '</small>' : ''}
 ${last ? '<button id="usual" type="button"><span><b>' + (last.orders > 1 ? 'The usual?' : 'Welcome back!') + '</b><br>' + last.rows.map((r) => r.name).join(' · ') + '</span>Repeat order</button>' : ''}
 ${full ? `<nav aria-label="Menu sections">${groups.map((g, i) => `<button data-course="${i}" aria-pressed="${i === 0}">${g}</button>`).join('')}</nav>` : ''}
 ${groups
   .map(
     (g, i) =>
       `<div data-group="${i}" ${full && i ? 'hidden' : ''}><h3>${g}</h3>${menu
         .filter((row) => section(row) === g)
         .map(item)
         .join('')}</div>`,
   )
   .join('')}</div>
 <div class="check"><small>YOUR ORDER</small><div id="lines"></div>
 <div class="service"><h3>Leave a tip</h3><div class="tipRow">${tips.map((n) => `<button data-tip="${n}">${n ? n + '%' : 'None'}</button>`).join('')}</div>
 <div id="due" aria-live="polite"></div><button id="payCafe"></button></div></div>`
  root.prepend(pad)
  const find = (s) => pad.querySelector(s)
  function choice(button) {
    const picks = Object.fromEntries(
      [...button.parentElement.querySelectorAll('[data-option]')].map((s) => [
        s.dataset.option,
        s.value,
      ]),
    )
    return configure(
      menu.find((r) => r.id === button.dataset.menu),
      picks,
    )
  }
  pad.onchange = (e) => {
    const button = e.target.closest('.dish')?.querySelector('[data-menu]')
    if (button)
      button.querySelector('b').textContent = money(choice(button).price)
  }
  function draw() {
    const { total, tip, subtotal } = bill(rows, gratuity)
    find('#lines').innerHTML = rows.length
      ? rows
          .map(
            (r, i) =>
              `<button data-remove="${i}" aria-label="Remove ${r.name}"><span>${r.name}</span>${money(r.price)}　×</button>`,
          )
          .join('')
      : '<p>Pick a drink or a bite to eat. Up to four items per order.</p>'
    for (const b of pad.querySelectorAll('[data-menu]'))
      b.disabled = rows.length === 4
    for (const b of pad.querySelectorAll('[data-tip]'))
      b.setAttribute('aria-pressed', gratuity === +b.dataset.tip)
    find('#due').innerHTML =
      `<div>Subtotal <b>${money(subtotal)}</b></div><div>Tip <b>${money(tip)}</b></div><div>Wallet <b>${money(pack.cash)}</b></div>`
    const confirm = find('#payCafe')
    confirm.disabled = !rows.length || total > pack.cash
    confirm.textContent =
      total > pack.cash
        ? 'Need ' + money(total - pack.cash) + ' more'
        : 'Pay ' + money(total)
  }
  pad.onclick = (e) => {
    const b = e.target.closest('button')
    if (!b || b.disabled) return
    const d = b.dataset
    if (b.id === 'usual') rows.splice(0, rows.length, ...last.rows)
    if (d.course != null) {
      for (const group of pad.querySelectorAll('[data-group]'))
        group.hidden = group.dataset.group !== d.course
      for (const tab of pad.querySelectorAll('[data-course]'))
        tab.setAttribute('aria-pressed', tab === b)
      return
    }
    if (d.menu && rows.length < 4) rows.push(choice(b))
    if (d.remove != null) rows.splice(+d.remove, 1)
    if (d.tip != null) gratuity = +d.tip
    if (b.id === 'payCafe') {
      b.disabled = true
      onPay([...rows], gratuity)
      return
    }
    draw()
  }
  draw()
}
