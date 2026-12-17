import { readFileSync, writeFileSync } from 'node:fs'
const highlands = process.argv.includes('--highlands')
const living = process.argv.includes('--living')
const avenues = process.argv.includes('--avenues')
const court = process.argv.includes('--court')
const incline = process.argv.includes('--incline')
const opening = process.argv.includes('--opening')
const folder = opening
  ? 'opening'
  : incline
    ? 'incline'
    : court
      ? 'court'
      : avenues
        ? 'avenues'
        : living
          ? 'living'
          : highlands
            ? 'wanderlust'
            : 'companion'
const rows = opening
  ? [
      [
        'Ren',
        'man-before',
        'man-after',
        'A taller frame with a fitted navy blazer, brass buttons and tapered slacks.',
      ],
      [
        'Mina',
        'woman-before',
        'woman-after',
        'A shorter, medium build with a ribbed tank, exposed arms, long hair and denim.',
      ],
      [
        'Portrait 01',
        'manBody-before',
        'manBody-after',
        'The new head shape, skin texture and side part share the existing blink and eye rig.',
      ],
      [
        'Portrait 02',
        'womanBody-before',
        'womanBody-after',
        'A second head shape with a separate long hairstyle. Hair still uses fixed cards attached to the head.',
      ],
      [
        'Dewey Street',
        'house-before',
        'house-after',
        'Garden lighting and succulent beds along the entry path.',
      ],
      [
        'Keyboard',
        'keys-before',
        'keys-after',
        'Persistent key labels switch between walking and driving.',
      ],
    ]
  : incline
    ? [
        [
          'Ocean Avenue',
          'approach-before',
          'approach-after',
          'Look for recessed windows, balcony rails, verges and the sign before the turn.',
        ],
        [
          'Crest',
          'bend-before',
          'bend-after',
          'The road used to cut through the grass at the turn. Compare the asphalt against the guardrail.',
        ],
        [
          'California Incline',
          'cut-before',
          'cut-after',
          'A mapped centreline now descends alongside the protected path. The vertical profile is an estimate.',
        ],
        [
          'Pacific light',
          'coast-before',
          'coast-after',
          'Watch the horizon change as the car follows the slope.',
        ],
        [
          'Navigation',
          'road-before',
          'road-after',
          'A portrait phone leaves more of the road ahead on the map. This fixed camera starts on the verge to compare the two HUDs.',
        ],
        [
          'Full route',
          'road-after',
          'full',
          'Select the frame above the zoom buttons to see the remaining route, then Follow to track the car.',
        ],
        [
          'Controls',
          'pause-before',
          'keys',
          'The keyboard opens independently of Pause. Choose Driving or On foot and point at a key.',
        ],
      ]
    : court
      ? [
          [
            'Berkeley Street',
            'alley-before',
            'alley-after',
            'Look between the parked cars. A recessed entrance leaves room for a garden court with a clear path to the counter.',
          ],
          [
            'Breakfast outside',
            'terrace-before',
            'terrace-after',
            'Four picnic tables share the service aisle under fabric shades. A regular works on a laptop near the street.',
          ],
          [
            'Dewey Street',
            'house-before',
            'house-after',
            'Two storeys with tiled eaves and planted balconies replace the glass storefront. The entry still leads to the guest room.',
          ],
          [
            'Guest room',
            'desk-before',
            'desk-after',
            'Look for sunlight on the blinds, a white desk and a screen above the dresser. The listing photos guided the furniture and finishes.',
          ],
        ]
      : avenues
        ? [
            [
              'Pier Avenue',
              'pierAve-before',
              'pierAve-after',
              'Cross traffic has the green on Pier Avenue. Look for the second light at the curb and the pedestrian waiting beside the pole.',
            ],
            [
              'Hill Street',
              'hill-before',
              'hill-after',
              'The late afternoon light catches traffic waiting on Hill Street while 23rd Street has the right of way.',
            ],
            [
              'Berkeley Street',
              'berkeley-before',
              'berkeley-after',
              'The last turn before breakfast. This view faces along Nebraska Avenue, with the same crossing system rotated to fit the streets.',
            ],
          ]
        : living
          ? [
              [
                'Guest room',
                'guest-before',
                'guest-after',
                'Look for the books and ceramics, the woven runner and the softer transitions where the ceiling meets the walls.',
              ],
              [
                'Dewey Street',
                'street130-before',
                'street130-after',
                'The start of the journey, with a planted street edge and a paved approach to the car.',
              ],
              [
                'The turn',
                'street180-before',
                'street180-after',
                'Individual windows face the park. The roofline and entryway now vary from home to home.',
              ],
              [
                'Neighborhood',
                'street340-before',
                'street340-after',
                'Road markings follow the mapped junction. Compare the window reflections, fences and parked vehicles on the right.',
              ],
              [
                'Bubuey’s',
                'breakfast-before',
                'breakfast-after',
                'At the same moment during table service, look for the panelled wall, framed prints and a second customer behind the player.',
              ],
            ]
          : highlands
            ? [
                [
                  'Ragged Point',
                  '407400-before',
                  '407400-after',
                  'Look past the shoulders toward the headland. Elevation samples now shape the slopes from the highway down to the ocean.',
                ],
                [
                  'Big Sur',
                  '483450-before',
                  '483450-after',
                  'Mapped woodland and aerial colour samples guide the transition between open slopes and tree cover.',
                ],
                [
                  'Bixby Creek',
                  '503790-before',
                  '503790-after',
                  'The road follows the same horizontal alignment. A narrower cross section and a graded elevation profile change the view from the wheel.',
                ],
              ]
            : [
                [
                  'Shadow reach',
                  'merge-short',
                  'merge-after',
                  'Look along the right shoulder, beyond the first streetlight. The second view moves the shadow map forward and eases out its last 20 metres.',
                ],
                [
                  'Santa Monica',
                  'avenue-before',
                  'avenue-after',
                  'The same view 45 metres into the drive. Window frames, awnings, palms and planting now follow the road alignment.',
                ],
                [
                  'Bush Street',
                  'exterior-before',
                  'exterior-after',
                  'A shared hotel lobby with a new street frontage based on the paired projecting windows and central fire escape at 775 Bush Street.',
                ],
              ]
const src = (name) =>
  'data:image/png;base64,' +
  readFileSync('lab/' + folder + '/' + name + '.png').toString('base64')
writeFileSync(
  process.argv.slice(2).find((arg) => !arg.startsWith('--')) ||
    (opening
      ? 'dist/opening.html'
      : incline
        ? 'dist/incline.html'
        : court
          ? 'dist/court.html'
          : avenues
            ? 'dist/avenues.html'
            : living
              ? 'dist/living.html'
              : highlands
                ? 'dist/highlands.html'
                : 'dist/companion.html'),
  `<!doctype html>
<html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width">
<title>Wanderlust · Field studies</title>
<style>
*{box-sizing:border-box} body{background:#101820;color:#fbf6ec;font-family:system-ui;margin:0 auto;padding:4vw;max-width:1350px}
header{letter-spacing:.13em;color:#ffd474;text-transform:uppercase;font-weight:750;font-size:13px}
h1{font-size:clamp(30px,5vw,57px);letter-spacing:-.045em;margin:14px 0 0}
p{color:#c3cdd4;line-height:1.55;max-width:70ch;margin:10px 0 24px}
nav{display:flex;gap:10px;flex-wrap:wrap}button{background:#223242;border:0;color:#edf3f7;border-radius:25px;font:inherit;font-weight:600;padding:10px 19px;cursor:pointer}
[aria-pressed=true]{color:#162737;background:#ffd474}figure{position:relative;margin:24px 0 14px;overflow:hidden;border-radius:12px}
img{width:100%;display:block}#after{position:absolute;inset:0;clip-path:inset(0 0 0 var(--x,50%))}
i{position:absolute;top:0;bottom:0;width:2px;background:white;left:var(--x,50%);box-shadow:0 0 5px #0009}
label{display:flex;gap:20px;align-items:center;font-weight:600}input{flex:1;accent-color:#ffd474;cursor:ew-resize}
</style>
<header>Wanderlust &nbsp; / &nbsp; Realism Lab</header>
<h1>${opening ? 'The first morning' : incline ? 'Ocean Avenue to the Pacific' : court ? 'Dewey Street to Bubuey’s' : avenues ? 'The drive to breakfast' : living ? 'A morning in Santa Monica' : highlands ? 'The climb through Big Sur' : 'From Ocean Avenue to Bush Street'}</h1>
<p>Move the slider to compare the same view before and after the changes.</p>
<nav>${rows.map(([name]) => '<button>' + name + '</button>').join('')}</nav>
<figure><img id="prior" alt="Earlier game view"><img id="after" alt="Updated game view"><i></i></figure>
<label>Before<input aria-label="Reveal the earlier frame" type="range" value="50">After</label>
<p id="note"></p>
<script>
const rows=${JSON.stringify(rows.map(([name, a, b, msg]) => [src(a), src(b), msg]))}
const buttons=document.querySelectorAll('button')
const range=document.querySelector('input')
range.oninput=()=>document.querySelector('figure').style.setProperty('--x',range.value+'%')
buttons.forEach((b,i)=>b.onclick=()=>{
 buttons.forEach(button=>button.setAttribute('aria-pressed',button===b))
 const [a,c,m]=rows[i]
 document.getElementById('prior').src=a
 document.getElementById('after').src=c
 document.getElementById('note').textContent=m
})
buttons[0].click()
</script></html>`,
)
