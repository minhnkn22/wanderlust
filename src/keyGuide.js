// Physical keys and descriptions are shared between hover, focus and keyboard input.
const rows = [
  [
    'Esc',
    '`',
    '1',
    '2',
    '3',
    '4',
    '5',
    '6',
    '7',
    '8',
    '9',
    '0',
    '−',
    '+',
    'Home',
  ],
  ['Tab', 'Q', 'W', 'E', 'R', 'T', 'Y', 'U', 'I', 'O', 'P', '[', ']', '\\'],
  ['Caps', 'A', 'S', 'D', 'F', 'G', 'H', 'J', 'K', 'L', ';', "'", 'Enter'],
  ['Shift', 'Z', 'X', 'C', 'V', 'B', 'N', 'M', ',', '.', '/', '↑'],
  ['Ctrl', 'Alt', 'Space', '←', '↓', '→'],
]
const keys = {
  ';': [
    'Travel guide',
    'Read the local story, see real photos and browse the coast.',
  ],
  '`': ['Minimize video', 'Tuck the player into the edge or bring it back.'],
  Esc: ['Close or pause', 'Close an open panel or pause the world.'],
  P: ['Pause', 'Stop or resume the simulation.'],
  Home: ['Center camera', 'Return to the default viewing angle.'],
  T: ['Travel', 'Find a destination, set directions or fast travel.'],
  G: [
    'Autopilot',
    'Walk to the car, follow your route and take care of needs. Press again to take over.',
  ],
  B: [
    'Supplies',
    'Check your bag or open the trunk beside a stopped car. Pay for parking at metered curbs.',
  ],
  0: ['Roadbook', 'Browse the coast and your field notes.'],
  1: ['Snack', 'Open a pack of chips.'],
  2: ['Water', 'Drink from your bottle.'],
  3: ['Meal', 'Take one bite of your food.'],
  4: ['Drink', 'Take one sip of your café order.'],
  6: [
    'Camera',
    'Shift + 6 for the cinematic director. Press 6 for tracking or photography on foot. Scroll to zoom.',
  ],
  7: ['Take a photo', 'Save the current view.'],
  8: ['Personalize', 'Edit your character, vehicle paint and license plate.'],
  9: ['Performance', 'Show or hide the frame time monitor.'],
  U: [
    'Hide interface',
    'Keep the view clear. CarOS is still available at the edge.',
  ],
  X: ['CarOS', 'Open or collapse the dashboard.'],
  I: ['Drive settings', 'Set traffic, weather, graphics and cruising speed.'],
  O: ['Floating video', 'Float or dock a playing video.'],
  N: ['Music', 'Play the next station.'],
  M: ['Sound', 'Mute or unmute the world.'],
  C: [
    'Camera view',
    'Change your viewpoint. While seated at a café, switch between table and wide views. Drag to look around.',
  ],
  V: ['Vehicle rentals', 'Find a rental desk.'],
  Z: ['Smoke', 'Light or put out a cigarette.'],
  '←': ['Look left'],
  '↑': ['Look up'],
  '↓': ['Look down'],
  '→': ['Look right'],
}
const car = {
  W: ['Accelerate', 'Hold to drive forwards.'],
  S: ['Brake and reverse', 'Slow down, then back up.'],
  A: ['Steer left'],
  D: ['Steer right'],
  Space: ['Handbrake', 'Arcade · Tap while turning, hold W to slide, countersteer to recover'],
  F: ['Get out', 'Stop first, then exit through the driver’s door.'],
  E: [
    'Interact',
    'Use nearby services or park when the guest space prompt appears.',
  ],
  R: [
    'Recover car',
    'Return to a safe stretch of road. Shift + R records a drive.',
  ],
  Tab: [
    'Cabin',
    'Adjust the mirrors, lights and windows. Select Reverse while stopped to check the Model Y rear camera before backing up.',
  ],
  5: ['Headlights'],
  J: ['Window'],
  K: ['Rest arm outside'],
  L: ['Look out the window'],
  Y: ['Open roof', 'Available in the Sierra 4×4.'],
  H: ['Horn'],
  '/': [
    'Wipers',
    'Choose Auto, Off, intermittent I or II, or continuous III or IV. Shift + / opens this guide.',
  ],
  '−': ['Slow cruise', 'Lower the set speed by 5 mph.'],
  '+': ['Faster cruise', 'Raise the set speed by 5 mph.'],
  '[': ['Signal left'],
  ']': ['Signal right'],
  '\\': ['Hazard lights'],
  Q: ['Return last item'],
}
const walk = {
  L: [
    'Local walks',
    'At a waterfront, pick the beach, a business, a ride or the way back to your parked car. Press E at a ride gate to board or exit.',
  ],
  J: [
    'Surf or fish',
    'At a beach, borrow a board in the water. On the pier, cast and reel when the float dips.',
  ],
  K: ['Bicycle', 'Borrow or return a bike on an open street.'],
  W: ['Walk forward'],
  A: ['Move left'],
  S: ['Walk back'],
  D: ['Move right'],
  Shift: ['Run', 'Hold while moving to sprint.'],
  Space: [
    'Jump',
    'Move toward a guardrail or car and press Space to vault. Release movement to land on the roof. Press Space to stand from a seat.',
  ],
  F: ['Get in', 'Stand next to your car to board.'],
  E: ['Interact', 'Talk, sit, stand or use the nearest object.'],
  Q: [
    'Order at a table',
    'Open the café menu when seated, or return the last item in a shop.',
  ],
  R: ['Return to car', 'Find your parked vehicle. Shift + R starts recording.'],
}
export function keyGuide(root, onFoot, close, pause) {
  root.innerHTML = `<section id="keySheet"><button class="close" aria-label="Close controls">×</button>
 <small>WANDERLUST　 /　 CONTROLS</small><div class="keyTitle"><h1>Keyboard</h1><div><button data-mode="car">Driving</button><button data-mode="walk">On foot</button></div></div>
 <div id="keyBoard"></div><div id="keyInfo" aria-live="polite"></div>
 <footer>WASD to move　·　Arrow keys to look around　·　? for controls <button id="freeze">Ⅱ　Pause game</button></footer></section>`
  root.querySelector('.close').onclick = close
  root.querySelector('#freeze').onclick = pause
  const board = root.querySelector('#keyBoard')
  function show(mode) {
    const map = { ...keys, ...(mode === 'walk' ? walk : car) }
    root
      .querySelectorAll('[data-mode]')
      .forEach((b) => b.setAttribute('aria-pressed', b.dataset.mode === mode))
    board.replaceChildren()
    function select(b) {
      const [name, description] = map[b.dataset.key]
      board.querySelector('.chosen')?.classList.remove('chosen')
      b.classList.add('chosen')
      root.querySelector('#keyInfo').innerHTML =
        `<kbd>${b.dataset.key}</kbd><div><b>${name}</b><p>${description || 'Press ' + b.dataset.key + ' to ' + name.toLowerCase() + '.'}</p></div>`
    }
    const labels = {
      Esc: 'Back',
      Home: 'Center',
      1: 'Snack',
      2: 'Water',
      3: 'Eat',
      4: 'Sip',
      6: 'View',
      7: 'Photo',
      8: 'Style',
      0: 'Notes',
      ';': 'Guide',
      G: 'Autopilot',
      T: 'Travel',
      B: 'Bag',
      U: 'Hide UI',
      X: 'CarOS',
      I: 'Settings',
      P: 'Pause',
      M: 'Sound',
      N: 'Music',
      C: 'Camera',
      V: 'Rentals',
      E: 'Interact',
      A: 'Left',
      D: 'Right',
      '←': 'Look',
      '↑': 'Look',
      '↓': 'Look',
      '→': 'Look',
      ...(mode === 'walk'
        ? {
            W: 'Walk',
            S: 'Back',
            F: 'Get in',
            R: 'To car',
            Shift: 'Run',
            Space: 'Jump',
            Q: 'Order',
            L: 'Local walks',
          }
        : {
            W: 'Drive',
            S: 'Brake',
            F: 'Get out',
            R: 'Recover',
            Tab: 'Cabin',
            Space: 'Handbrake',
            J: 'Window',
            H: 'Horn',
            '−': 'Slower',
            '+': 'Faster',
            '/': 'Wipers',
          }),
    }
    for (const row of rows) {
      const line = document.createElement('div')
      board.append(line)
      for (const key of row) {
        const b = document.createElement('button')
        b.textContent = b.dataset.key = key
        line.append(b)
        if (!map[key]) {
          b.disabled = true
          continue
        }
        if (labels[key]) {
          const caption = document.createElement('span')
          caption.className = 'keyLegend'
          caption.textContent = labels[key]
          b.append(caption)
        }
        b.setAttribute('aria-label', key + ' · ' + map[key][0])
        b.onfocus = b.onpointerenter = b.onclick = () => select(b)
        if (['W', 'A', 'S', 'D', '↑', '↓', '←', '→'].includes(key))
          b.className = 'motion'
        if (key === 'G') select(b)
      }
    }
  }
  root
    .querySelectorAll('[data-mode]')
    .forEach((b) => (b.onclick = () => show(b.dataset.mode)))
  show(onFoot ? 'walk' : 'car')
}
