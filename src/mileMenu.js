import { sectionAt } from './mileGround'
import passage from './builder/passage.json'
import { length } from './coast'
import { photoUrl, rights } from './travelGuide'
import photos from './builder/pacificPhotos.json'
const mile = 1609.344
const last = Math.floor(length / mile)
export function startPoint(start) {
  const at = Math.max(12, Math.min(length - 40, start))
  return { start: at, title: sectionAt(at)[1], hour: 16.4 }
}
export function requestDrive(query) {
  const b = passage.arches.find((b) => b.id === query.get('coast'))
  if (b) return startPoint(b.center - b.span * 0.58)
  const value = query.get('mile')
  if (
    value?.trim() &&
    Number.isFinite(+value) &&
    +value >= 0 &&
    +value <= length / mile
  )
    return startPoint(+value * mile)
}
export function mileMenu(root, station, drive, routes = []) {
  const panel = document.createElement('div')
  panel.id = 'milePicker'
  panel.innerHTML = `<div class="mileMain"><small>HIGHWAY 1　 /　 NORTHBOUND</small>
 <div><select aria-label="Start region">${passage.chapters.map(([s, name]) => '<option value="' + s + '">' + name + '</option>').join('')}</select><output></output></div>
 <input type="range" min="0" max="${last}" step="1" aria-label="Start mile from Santa Monica">
 <div class="mileEnds"><span>Santa Monica</span><span>San Francisco</span></div></div>
 <div class="milePhoto"><button id="mileStart">Drive from here　↗</button><div></div></div>`
  if (routes.length) {
    const choices = document.createElement('div')
    choices.className = 'passages'
    for (const route of routes) {
      const button = document.createElement('button')
      button.dataset.passage = route.id
      const label = document.createElement('small')
      label.textContent = route.light
      button.append(label, route.title)
      button.onclick = () => drive(route)
      choices.append(button)
    }
    panel.append(choices)
  }
  root.querySelector('.legs').after(panel)
  const range = panel.querySelector('input'),
    list = panel.querySelector('select'),
    label = panel.querySelector('output'),
    preview = panel.querySelector('.milePhoto')
  let selected
  function show(s) {
    selected = startPoint(s)
    const [start, , , image] = sectionAt(selected.start)
    list.value = String(start)
    const index = Math.min(last, Math.floor(selected.start / mile))
    range.value = index
    label.textContent = 'Mile ' + index
    if (preview.dataset.image !== image) {
      preview.dataset.image = image
      preview.style.backgroundImage =
        'linear-gradient(90deg,#15273933,#15273955),url("' +
        photoUrl(image) +
        '")'
      preview.querySelector('div').innerHTML = rights(photos[image])
    }
  }
  range.oninput = () => show(Number(range.value) * mile)
  list.onchange = () => show(+list.value)
  panel.querySelector('#mileStart').onclick = () => drive(selected)
  show(station || 0)
}
