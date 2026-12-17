import { readFileSync, writeFileSync } from 'node:fs'
const image = (file) =>
  'data:image/png;base64,' +
  readFileSync('lab/chapter/' + file + '.png').toString('base64')
const photos = JSON.parse(
  readFileSync('src/builder/pacificPhotos.json', 'utf8'),
)
const views = [
  [
    'El Matador',
    '../gold/matador',
    'The sea arch at sunset. The opening is modeled in three dimensions. Use G at the parking bay to follow the trail.',
  ],
  [
    'Before · El Matador',
    '../gold/previousMatador',
    'Previous terrain at the same coordinates and time. The original beach had no trail.',
  ],
  [
    'Point Dume',
    '../gold/dume',
    'The bluff above Westward Beach at 5:17 pm, after a bicycle ride and hike from the highway.',
  ],
  [
    'Before · Point Dume',
    '../gold/previousDume',
    'Same coordinates, view direction and clock on the previous generalized shoreline.',
  ],
  [
    'Trail access',
    '../gold/access',
    'El Matador arrival after driving from Zuma Beach. The dotted line connects the trail to the parking area.',
  ],
  ['Zuma', '../gold/zuma', 'Beach access from the second pullout.'],
  [
    'Mugu',
    '../gold/mugu',
    'An interpretation of Mugu Rock in the evening light.',
  ],
  [
    'Breakwater',
    '../gold/ventura',
    'The inn is fictional. E at the entrance starts an eight-hour stay.',
  ],
  [
    'Trip selector',
    '../gold/menu',
    'T opens Travel. Choose Explore the coast for a drive, an individual visit or directions.',
  ],
  [
    'The Pacific Dream',
    '../dream/dream',
    'Santa Monica, looking out over the water. Shift + 6 toggles the director. U hides the instruments.',
  ],
  [
    'Drive menu',
    '../dream/invitation',
    'Open Travel and select Explore Malibu. Starting the drive relocates your car. Choose Directions to keep your position.',
  ],
  [
    'Mirrors',
    '../dream/mirror',
    'The cabin uses a live rear camera with separate crops for the mirrors.',
  ],
  [
    'Highway 1',
    '../dream/coast5',
    'Looking down on the coast road from the moving camera.',
  ],
  [
    'Pullout',
    '../dream/arrival',
    'An earlier timing run arrived at 5:21 PM. Departure now allows more daylight to walk to the end of the pier.',
  ],
  [
    'Pier before',
    '../dream/before/landing',
    'Original boardwalk view at 5:13 PM.',
  ],
  [
    'Pier now',
    '../dream/landing',
    'The same camera, looking along the promenade between Tide & Tackle and Daybreak Coffee.',
  ],
  [
    'Tide & Tackle',
    '../dream/store',
    'Walk up to the red counter and press E for fishing and board upgrades.',
  ],
  [
    'Table before',
    '../dream/before/dusk',
    'Before the tabletop and umbrella changes.',
  ],
  [
    'Table now',
    '../dream/dusk',
    'An offset umbrella, opaque tabletop and a dressed guest.',
  ],
  [
    'Daybreak',
    '../dream/supper',
    'The sea salt latte and sunrise roll after delivery. C changes the view.',
  ],
  [
    'First sip',
    '../dream/sip',
    'Press 4 to lift the latte or 3 to eat. Leftovers go with you.',
  ],
  ['Sea before', '../dream/before/water', 'Looking inland from the west rail.'],
  [
    'Sea now',
    '../dream/water',
    'The same camera with the revised wave highlights and atmosphere.',
  ],
  [
    'Breakfast',
    '../morning/table',
    'C switches to the table view. The Little Gordo and Chagaccino arrived on the server’s tray.',
  ],
  [
    'A sip',
    '../morning/sip',
    '4 lifts the ceramic cup from the table. The head follows a retimed motion capture.',
  ],
  [
    'The patio',
    '../morning/patio',
    'Bubuey’s in the morning. Each regular has a seat, a schedule and a saved greeting history.',
  ],
  [
    'Earlier patio',
    '../fitting/patio',
    'The previous patio from the same position.',
  ],
  [
    'Regulars',
    '../morning/friends',
    'Nico and Ren at a shared table off the service aisle.',
  ],
  [
    'Dewey',
    '../morning/desk',
    'Linen, books, a camera and a patch of morning light on the rug.',
  ],
  [
    'Earlier room',
    '../court/desk-after',
    'The earlier bedroom from the same position with the interface visible.',
  ],
  [
    'Side part',
    '../morning/man',
    'Updated default. Use 8 in the game to rotate your traveler.',
  ],
  [
    'Before',
    '../fitting/man',
    'Prior version, including the opening above the brow and mixed face thumbnails.',
  ],
  ['Profile', '../morning/manProfile', 'Side view of the part and temple.'],
  [
    'Nape',
    '../morning/manBack',
    'The continuous root surface follows the neck.',
  ],
  [
    'Long hair',
    '../morning/woman',
    'The second default and its own face choices.',
  ],
  ['Before', '../fitting/woman', 'Previous long hairstyle.'],
  [
    'Profile',
    '../morning/womanProfile',
    'Front sections fall outside the face.',
  ],
  ['Back', '../morning/womanBack', 'Layered lengths across the back.'],
  ['Blazer', '../guide/manBody', 'Lean frame in a blazer and slacks.'],
  ['Tank', '../guide/womanBody', 'Classic frame in a tank and jeans.'],
  [
    'Hair',
    '../guide/cuts',
    'The personal studio is free for both new and existing players.',
  ],
  [
    'Highway 1',
    '../guide/highway',
    'The guide follows the road. Photo of Mugu Rock by Timothy Pearce, edited by Daniel Case, CC BY 2.0.',
  ],
  [
    'Minimized',
    '../guide/tab',
    'Reopen the Guide tab or press the semicolon key.',
  ],
  [
    'Journal',
    '../guide/contents',
    'A checkmark records an actual visit. Flip through any story at any time.',
  ],
  ['Malibu', '../guide/pier', 'Malibu Pier by Caterpillar84, CC BY-SA 4.0.'],
  ['Bixby', '../guide/bixby', 'Bixby Creek Bridge by Diliff, CC BY-SA 3.0.'],
  [
    'Fort Point',
    '../guide/gate',
    'Golden Gate Bridge by Frank Schulenburg, CC BY-SA 4.0.',
  ],
  [
    'Old lot',
    '../fitting/oldBay',
    'The previous guest space before fitting the patio to the site drawing.',
  ],
  [
    'Arrival',
    '../fitting/guestBay',
    'Revised frontage. Parking is grouped on the patio side for the game.',
  ],
  [
    'Patio',
    '../fitting/patio',
    'A seat beneath the awning. Six picnic tables along the windows.',
  ],
  ['Menu', '../fitting/menu', 'The daytime menu opens from the table.'],
  ['Driveway', '../fitting/alley', 'The view along the access drive.'],
  [
    'Morning',
    'morning',
    'The name appears at the end of the live introduction.',
  ],
  [
    'Guide',
    'guide',
    'Earlier edition with eight stops before the northern extension.',
  ],
  ['Fishing', 'cast', 'Casting from the middle span of Malibu Pier.'],
  ['Swimming', 'swim', 'Crossing the foam at First Point.'],
  ['Board', 'surf', 'Surfing at Surfrider Beach.'],
  ['Bike', 'bike', 'The Cross Creek intersection.'],
  ['Lagoon', 'lagoon', 'A scenic interpretation of the lagoon approach.'],
]
const body = `<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Wanderlust · Malibu</title>
<style>body{background:#0b131c;color:#f3f4f1;max-width:1160px;margin:3vh auto;padding:0 3vw;font:15px system-ui}h1{font:italic 900 clamp(22px,3vw,40px) system-ui;margin:8px 0 18px;letter-spacing:-.05em}small{color:#ffcf7c;letter-spacing:.18em}button{border:1px solid #ffffff20;background:#ffffff08;color:white;font:inherit;font-size:13px;cursor:pointer;border-radius:8px;padding:8px 12px}button[aria-pressed=true]{background:#ffcd66;color:#111}nav{display:flex;gap:5px;overflow-x:auto;padding:4px 0 10px}button{flex:none}img{display:block;width:100%;object-fit:contain;max-height:68vh;margin-top:18px;border-radius:10px}p{color:#c6d4df}</style>
<small>REALISM LAB　 /　 CALIFORNIA</small><h1>WANDERLUST　·　California coast</h1>
<nav>${views.map(([title]) => '<button>' + title + '</button>').join('')}</nav>
<img alt=""><p aria-live="polite"></p><details><summary>Travel photograph credits</summary><p>Photographs shown in the game views have been resized and framed. Individual photographs retain their licenses.</p>${[
  'malibu',
  'matador',
  'hwy',
  'pier',
  'bixby',
  'bridge',
]
  .map((id) => {
    const p = photos[id],
      [, type, v] = p.license.split(' ')
    return (
      '<p><a style="color:inherit" href="' +
      p.file +
      '">' +
      p.author +
      '</a> · <a style="color:inherit" href="https://creativecommons.org/licenses/' +
      type.toLowerCase() +
      '/' +
      v +
      '/">' +
      p.license +
      '</a></p>'
    )
  })
  .join('')}</details>
<script>
const shots=${JSON.stringify(views.map(([_, file, note]) => [image(file), note]))},buttons=[...document.querySelectorAll('button')];let index=0
function show(i){index=(i+shots.length)%shots.length;buttons.forEach((b,n)=>b.setAttribute('aria-pressed',n===index));buttons[index].scrollIntoView({block:'nearest',inline:'nearest'});document.querySelector('img').src=shots[index][0];document.querySelector('img').alt=document.querySelector('p').textContent=shots[index][1]}
buttons.forEach((b,i)=>b.onclick=()=>show(i))
onkeydown=e=>{if(e.key==='ArrowRight')show(index+1);if(e.key==='ArrowLeft')show(index-1)}
show(0)
</script></html>`
writeFileSync('dist/malibu.html', body)
