import { account } from './profiles'
import './ledger.css'
export function showLedger(
  root,
  {
    stops,
    characterName,
    stamps,
    latest,
    unavailable,
    close,
    travel,
    resume,
    visit,
    switchProfile,
  },
) {
  const get = (id) => root.querySelector('#' + id)
  root.innerHTML = `<section id="ledger"><button class="close" aria-label="Close">×</button>
  <div><small>WANDERLUST　 /　 ROAD TRIP</small><h1>Checkpoints</h1></div>
  <div class="ledgerBar"><button id="atlasBack">‹ Travel map</button><button id="playerName"></button></div>
  <div id="passport" hidden><small>PLAYERS ON THIS DEVICE</small><div id="players"></div>
  <input id="alias" aria-label="Player name" placeholder="Player name" maxlength="24">
  <div class="ledgerBar"><button id="rename">Rename</button><button id="add">New player</button><button id="remove">Delete player</button></div>
  <p id="feedback" role="status"></p></div>
  <div id="stamps"><div class="ledgerBar"><small id="stampCount"></small><button id="continue">Resume autosave</button></div>
  <ol></ol><p>Choose a saved stop to return with your current car and supplies. Other stops can be marked on your map.</p></div></section>`
  root.querySelector('.close').onclick = close
  get('atlasBack').onclick = travel
  get('continue').hidden = !latest
  get('continue').onclick = resume
  if (characterName)
    root.querySelector('small').textContent = characterName + '　 /　 ROAD TRIP'
  get('playerName').textContent = account.player.name + '　·　Players'
  get('playerName').onclick = () => {
    get('passport').hidden = !get('passport').hidden
    get('stamps').hidden = !get('passport').hidden
  }
  const manage = (action, value) => {
    try {
      switchProfile(action, value)
    } catch (e) {
      get('feedback').textContent = e.message
    }
  }
  for (const player of account.list()) {
    const b = document.createElement('button')
    b.disabled = player.id === account.player.id
    b.textContent = player.name + (b.disabled ? '　✓' : '')
    b.onclick = () => manage('switch', player.id)
    get('players').append(b)
  }
  get('add').onclick = () => manage('create', get('alias').value)
  get('rename').onclick = () => manage('rename', get('alias').value)
  get('remove').disabled = account.list().length < 2
  get('remove').onclick = () => {
    if (
      confirm(
        'Delete ' +
          account.player.name +
          ' and all their saved trips on this device?',
      )
    )
      manage('remove')
  }
  get('stampCount').textContent =
    stops.filter((s) => stamps.has(s.id)).length +
    ' / ' +
    stops.length +
    (unavailable ? ' · Session only' : ' · Autosaved on this device')
  for (const stop of stops) {
    const li = document.createElement('li'),
      saved = stamps.has(stop.id)
    li.innerHTML = '<span></span><b></b><button></button>'
    li.classList.toggle('earned', saved)
    li.querySelector('span').textContent = saved ? '✓' : '○'
    li.querySelector('b').textContent = stop.target.name
    const button = li.querySelector('button')
    button.textContent = saved ? 'Start here' : 'Directions'
    button.onclick = () => visit(stop, saved)
    root.querySelector('ol').append(li)
  }
}
