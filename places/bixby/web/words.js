// What the writing sheet (words.json) says, and the few words that it does not have yet. A section "layer" in the sheet
// with the same names takes the place of these.
export const own = {
  trip: {
    next: 'Next stop',
    done: 'You have reached every stop.',
    start: 'Start here',
    stamped: 'Visited',
    line: 'Santa Monica to San Francisco',
    count: '{done} of {all} visited',
    unit: 'mi',
  },
  music: {
    volume: 'Volume',
    made: 'Played live by your browser. No recordings.',
    play: 'Play',
    pause: 'Pause',
  },
  video: {
    shelf: 'Something to start with',
    queued: 'Added to the queue.',
    skip: 'Play next',
    remove: 'Remove from queue',
    search: 'Search on YouTube',
    watch: 'Watch on YouTube',
    size: 'Drag to resize',
    move: 'Drag to move',
  },
  games: {
    again: 'Play again',
    play: 'Play',
    back: 'All games',
    best: 'Best',
    moves: 'Moves',
    cars: 'Cars',
    boards: 'Boards',
    paused: 'Paused',
    resume: 'Resume',
    wait: 'Wait for green',
    now: 'Go!',
    early: 'Too soon',
    ms: 'ms',
    won: 'All pairs found',
    over: 'The convoy crossed its trail',
    fell: 'The board missed the stack',
    perfect: 'Perfect',
  },
  car: {
    slower: 'Slower',
    faster: 'Faster',
    lights: 'Lights',
    window: 'Window',
    auto: 'Autopilot',
    outside: 'Get in the car to use these.',
    bad: 'Use letters and numbers only.',
    on: 'On',
    off: 'Off',
    open: 'Open',
    shut: 'Closed',
  },
  web: {
    opens: 'Opens in a new tab',
    music: 'Your playlists and albums',
    video: 'Everything else there is to watch',
    wiki: 'Read about {place}',
    maps: 'The real road around you',
  },
  screen: { larger: 'Larger', smaller: 'Smaller', apps: 'Apps' },
  traveller: {
    title: 'Choose your traveler',
    lead: 'Pick a look and a name for the drive north.',
    name_hint: 'Your name',
    skin: 'Skin tone',
    surprise: 'Surprise me',
    begin: 'Begin the morning',
    done: 'Done',
    change: 'Change traveler',
    coming: 'Loading figure...',
    turn: 'Drag to turn',
    left: 'Turn left',
    right: 'Turn right',
  },
  guide: { stop: 'Stop reading', back: 'Back', seen: 'Seen' },
}

let sheet = {}

const dig = (from, path) => path.split('.').reduce((at, key) => at?.[key], from)

export async function load(url) {
  try {
    const answer = await fetch(url)
    if (answer.ok) sheet = await answer.json()
  } catch {
    // The names below stand in.
  }
}

/** The words at a path of the sheet, with what stands in braces filled in. */
export function say(path, fill) {
  let text = dig(sheet, path) ?? dig(sheet.layer, path) ?? dig(own, path)
  if (typeof text !== 'string') {
    const last = path.split('.').pop()
    text = last[0].toUpperCase() + last.slice(1).replaceAll('_', ' ')
  }
  return fill ? text.replace(/\{(\w+)\}/g, (all, key) => fill[key] ?? all) : text
}

export const list = (path) => dig(sheet, path) ?? []
