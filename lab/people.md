# Wanderlust • People, step one: the measured figure

Every person in the game now stands on one body with real adult proportions, taken from the CC0 MakeHuman hm08 base mesh that already supplied the heads. This is the first step of the people upgrade. It changes proportions, the neck join, default clothing and the licence position of the default body. It does not change faces, eyes, hair or animation data.

## What changed

- **One body source.** `art/figure.py` builds `src/assets/figure.bin` and `src/data/figure.json` from a pinned MakeHuman commit. The inputs and their SHA-256 hashes are in `art/figure-inputs.json`. Run `python3 art/figure.py /path/to/makehuman/makehuman/data`. A rebuild reproduced the shipped file byte for byte.
- **Pattern space.** Garments, the head seat, hand props and procedural motion were all authored against the earlier rig. That rig's 65 joint names and rest positions are kept as "pattern space" in `art/pattern-rig.json`. Each joint also stores its measured position and a stretch matrix. At bind time `walker.js` moves the bone to the measured position and folds the stretch into the inverse bind matrix, so every mesh bound to the skeleton takes the measured proportions with no garment rewritten.
- **Clothes from the body.** Shirt, trousers, shoe uppers and soles are generated from the hm08 `helper-tights` group and selected by a `part` vertex attribute in one material (`attire` in `outfit.js`). Pedestrians, staff and the player share it.
- **Head join.** The neck ring is weighted to the head joint, so the hm08 portrait head sits on the hm08 neck without the earlier seam. Every measured pedestrian now gets a portrait head.
- **Comparison switch.** `?body=legacy` loads the earlier rig for captures. Any query string skips first-run creation, so creator comparisons replace `src/measured.js` at the network layer in the capture script.

## Before and after

Left is the earlier body, right is the measured figure. Same camera, pose frame and outfit. Chromium software rendering at 1280 × 720 and 1280 × 800.

| View | Pair |
| --- | --- |
| Creator, full length | ![](people/creator-full.webp) |
| Creator, portrait | ![](people/creator-face.webp) |
| Motion Lab walk, front | ![](people/walk-front.webp) |
| Motion Lab walk, side | ![](people/walk-side.webp) |
| Sit and sip | ![](people/sitsip-orbit.webp) |
| Get in | ![](people/getin-orbit.webp) |

Measured: hip joint at 0.847 and neck at 1.310 pattern units against 0.938 and 1.309 before, which removes the long-leg, short-torso look. The figure is 9,329 vertices and 16,856 triangles in a 214,039 byte file.

## Honest reading of the pairs

- Proportions and the neck are better. Seating, cup grip, steering hands and the walk cycle still land.
- **The face is unchanged.** Skin still reads waxy, eyes are flat and brows are tubes. It remains the weakest part of a person and is the next step.
- **Shoes got plainer.** The earlier sneakers had modelled detail. The new ones are lofted shapes in one colour.
- Trousers are a straight-leg shell with a shader weave. They hang loosely and have no modelled waistband, fly or pockets.
- The blazer needed a deeper back to clear the real seat. In side view it now bulges over the seat and reads as bulky, with a small notch at the side hem. This is a visible regression against the earlier flat back. Trouser cloth under a worn top is hidden in the shader to stop it poking through in a stride.
- The collar wings sit a little wider than before.
- Pedestrian shirts are skin-fitted shells. Staff aprons and caps were sized for the earlier torso and were not refitted.
- Garment prints and button spacing stretch with the longer torso. This has not been inspected closely.

## Checks

- `node lab/figure.test.mjs` (in `npm run lab:check`): joint table against the pattern rig, mirror symmetry, weights, indices, all five parts present, soles on the ground and hip-to-neck ratio after applying the stored fit, hip table order.
- `node lab/frames.mjs` and `node lab/creator.mjs` pass.
- Second context: the same file drives the player (tailored outfits, seated and driving poses) and street pedestrians and staff (generated shirt and trouser colours), viewed in the creator, Motion Lab, Santa Monica, Malibu pier, the café approach and Bush Street.
- Run logs are in `records/runs/people`.

## Not verified

- No frame rate on real hardware. All views are software-rendered stills.
- `node lab/stride.mjs` fails in `sculpt.js` on an untouched checkout as well, so gait metrics were not re-measured.
- Every outfit × build × gender combination was not viewed. The creator default, the Woman preset and the blazer were.
- The earlier Mixamo-derived `driver.bin` is still in the repository and bundle for `?body=legacy`. Removing it, and confirming where `src/grip.bin` comes from, would finish the licence clean-up.

## Reuse record

Reused: hm08 base mesh, default skeleton weights and macro targets (CC0, already the head source); the existing portrait heads, garment patterns, textiles, motion and Motion Lab. New: the retargeting builder and the generated clothing parts. Considered and not used here: MakeHuman community clothes, shoes, skins and hair packs. Their hosts are blocked in this environment, and they are the intended source for the next step. Each pack item needs its own licence check because community assets are a mix of CC0 and CC BY.

## Step two: eyes, brows and facial movement

Left to right: before, then the new face at rest, blinking, smiling and frowning. Creator portrait, software rendering at 2× scale.

![](people/face-expressions.webp)

- **Facial movement.** `art/expressions.py` packs eight MPFB expression units (blink, smile, jaw, three brow moves, squint, lip press) in the shared portrait's vertex order as `src/assets/express.bin` (11,925 bytes). Every head carries them as morph targets, so each person blinks and emotes on their own. The blink closes real eyelids. It replaces squashing the eyeball and a floating lid ellipsoid. Staff smiles and the player's chewing and effort now use the same units and replace two hand-written shader bulges.
- **Eyes.** One textured globe per eye from the CC0 MakeHuman iris photograph, tinted to the chosen eye colour, with a limbal ring, lid shading and a small fixed catch light. It replaces a white ball, a flat disc, a pupil dot and a highlight dot.
- **Brows and lash line.** Painted in the skin shader in the unsculpted head's coordinates, so they follow sculpting and expressions. They replace tube and ribbon meshes. The creator portrait dropped from 15 to 7 draw calls.

Honest reading: brows and eyes now read as features of the face and the lids move properly. Skin is still smooth and waxy with no pore detail or light scatter. There are no teeth or tongue, so an open mouth shows a plain interior and jaw movement is kept small. A strong smile makes a V at the mouth corners, so the resting and staff smiles are capped low. The expression shapes come from one MPFB set and are applied to every face shape. The catch light is fixed to the eye and ignores the real light. Hair is unchanged. The creator pauses facial animation, so blinks are only seen in the world.

Checks: `node lab/express.test.mjs` (in `npm run lab:check`) covers vertex order, balance, lid travel of 10.5 mm and movement direction. `node lab/frames.mjs`, `node lab/creator.mjs`, `node lab/opening.mjs` and the production build pass. Viewed in the creator, the café seat and the Motion Lab. Pedestrian faces at street distance were not inspected closely.

### Teeth and tongue

![](people/teeth.webp)

`art/mouth.py` takes the base mesh's own teeth and tongue helper groups (362 vertices, 4,782 bytes) and the jaw unit's offsets, so the lower set opens with the mouth. Roots above the gum line are clipped in the shader. The teeth read as a plain band with no gaps between them, and they are not refitted when a face is sculpted or uses the two alternative head shapes. `node lab/express.test.mjs` checks that they sit behind the lips and follow the jaw.

### Skin

The skin shader now lowers roughness on the forehead, nose and cheekbones and adds a fine procedural pore normal that fades with distance. In the creator's soft light the difference is barely visible in captures, so treat this as unproven until it is seen under hard sun on real hardware.

## Step three: standing idle

Standing people used to hold one pose with a small metronomic sway and head shake. The shared `pose()` in `src/walker.js` now settles the weight on one leg, dwells, then shifts to the other; the pelvis tilts, the spine counters it and the planted feet stay locked through the existing leg solve. The chest and shoulders breathe continuously, harder under effort. Every body runs on its own clock, derived from its tone, slot and name, so a queue does not move in step. The Motion Lab has a seventh take, Stand, to inspect it.

![Five moments of the standing idle](people/standing-idle.webp)

This is procedural, not captured motion. The free CMU captures could not be downloaded in this workspace. The shift is deliberately small and the arms still hang stiffly away from the body, which is now the most visible weakness of a standing person. Fingers do not move.

`lab/human.mjs` checks the seated ankle height. It still expected 10.2 cm from the earlier body and had been failing since the measured figure arrived; the measured ankle centre is 8.1 cm and the check now says so.

## Step four: fitted hair, garments and shoes

Each pair shows the same view with `&wear=off` above and the new wardrobe below. Software rendering, `?lab=wardrobe`.

| View | Pair |
| --- | --- |
| Eight outfits, front | ![](people/wardrobe-outfits.webp) |
| Mid-stride | ![](people/wardrobe-stride.webp) |
| Back | ![](people/wardrobe-back.webp) |
| Shoes | ![](people/wardrobe-feet.webp) |
| Hair, front (three styles before, eleven after) | ![](people/wardrobe-hair.webp) |
| Hair, back | ![](people/wardrobe-hair-back.webp) |
| One piece at a time over the generated clothes | ![](people/wardrobe-pieces.webp) |
| Player in the Motion Lab (shoes only) | ![](people/wardrobe-player.webp) |

- **What it is.** `art/wardrobe.py` fits CC0 MakeHuman proxies to the figure: eight hair styles, a T-shirt, polo and sweater, jeans, wool trousers, denim shorts and a pencil skirt, sneakers, loafers and boots. A proxy vertex is a weighted sum of three hm08 vertices, so it takes the figure's shape and skin weights and goes through the same pattern-space solve as the generated shirt. Sources, per-file licence checks and hashes are in [DATA.md](../DATA.md) and `art/wardrobe-inputs.json`.
- **Runtime.** `src/garb.js` merges a top, bottom and shoes into one skinned mesh per person and drops the figure's generated part for each covered slot. Short sleeves, shorts and the skirt carry the arm or leg skin the default figure leaves out. Passers-by get one of eight outfits, a hair style out of eleven and one of eight hair colours from the number that already picks their face. Staff, locals and the player keep their clothes and get modelled sneakers. Hair reuses the existing `cut` path in `src/identity.js`.
- **Reuse.** Reused: the figure solve in `art/figure.py`, the cut format and `headGeometry`, the walker skeleton, existing shirt and trouser palettes. New: the converter, `garb.js`, `wearData.js`, `hairSet.js` and the wardrobe lab page. Not built from scratch: any garment, shoe or hair mesh.

Honest reading:

- Shoes are the clearest gain. They have soles, laces and stitching and replace one-colour lofted shapes. Jeans, the sweater and the polo read as real clothes. Hair variety went from three styles in one brown to eleven in eight colours.
- **The T-shirt is weak.** It is MakeHuman's "crude" shirt: a low-poly square neckline with a ragged edge, and its hem shows faint specks over the wool trousers from behind. The better-modelled tucked T-shirt in the same pack ends at the waist and left a bare midriff over every bottom, so it was not used.
- **Every body is still the one averaged shape.** The polo and sweater were modelled for a male chest and the shorts and skirt for female hips; all are stretched over the same neutral figure, which shows as a bust under the polo and a boxy skirt.
- Skin shown by short sleeves and hems uses a copy of the figure's skin colour formula in `garb.js`. If the figure's skin shader changes, bare arms and legs will not match until that copy is pointed at the same code. No mismatch is visible now.
- Sock tops sit mid-calf with shorts and the skirt and look dated. A few sock pixels show through the wool trousers at the calf from behind.
- The skirt hem has a notch from the source mesh and the skirt splits between the legs in a long stride. Sitting in a skirt was not viewed.
- Braid and long hair are rigid with the head and were shortened to 30 cm below the jaw. They will cut into the shoulders when the head turns far. The ponytail and braid do not swing.
- Hair cards are alpha-tested with no sorting or anisotropic highlight; the afro and cropped styles look flat at portrait distance. Style 0, the older cropped cap, still looks like a painted skull cap.
- Wool trousers turn almost black with the darker trouser colours. No normal maps are shipped, so denim seams and knit ribs are painted only.
- The player keeps procedural hair and tailored clothes. The new cuts are not offered in the creator: the player head is sculpted and tinted through different code, and adding them means editing the face code that is being changed in parallel.
- Teeth and tongue are converted (`teeth.bin`, `tongue.bin`, 66 kB and 4 kB) in head coordinates but nothing loads them. Whether they sit correctly behind the lips of the sculpted heads is unknown.

Checks: `node lab/wardrobe.test.mjs` (in `npm run lab:check`) covers licences and hashes in the inputs, file sizes under 150 kB, weights and joint indices against the figure's joint table, shoe soles within 5 mm of the ground after the stored fit, each piece's place on the body, left and right balance, hair crown height and length, and that any top, bottom and shoe combination, in any order, merges into one mesh. `node lab/wardrobeView.mjs` writes the pairs above. `node lab/figure.test.mjs`, `node lab/express.test.mjs`, `node lab/frames.mjs`, `node lab/creator.mjs`, `node lab/opening.mjs` and `npm run build` pass. Logs are in `records/runs/people/wardrobe-*.log`.

Not verified:

- No frame rate on real hardware. Each dressed passer-by is one more draw call and 8,700 to 12,200 more triangles, with no level of detail. On a crowded pier this could matter and was not measured.
- Passers-by were inspected up close only in the wardrobe lab, which builds them with the same `walker()` call the world uses. In the game, Bush Street and Santa Monica Pier loaded and ran with no page errors, but no passer-by was near the camera: none at the hotel door and one far down the pier.
- Swimming, sitting and driving poses were not viewed for dressed passers-by. Beach walkers now get the same eight outfits, sweaters included.
- Rain and wading darkening (`soak`) does not reach the new garments or shoes.
- The standalone HTML was built but not opened.

## Step five: resting arms and the jacket back

At rest the upper arms now hang about seven degrees closer to the body with a slight forearm turn, blended out as soon as the person walks. The jacket back no longer follows the hollow of the waist and then balloons over the seat: it hangs straight from the shoulder blades to the seat, with less clearance. The side-view hump recorded as a regression in step one is gone.

![Front and side at rest](people/rest-pose.webp)

Still wrong: the jacket is boxy from the side, the hands are open and identical, and the hair is the old cap on the player.

## Step six: trial of ready-made avatars (Microsoft Rocketbox, MIT)

The body, posture and clothing built in steps one to five still read as awkward and ugly. Following the reuse rule, three complete avatars and four motion-captured clips from the Microsoft Rocketbox library were converted with `art/rocketbox.py` (inputs, commit and licence in `art/rocketbox-inputs.json`; sizes and checksums in `src/data/rocketbox.json`) and shown beside two current figures at `?lab=rocketbox`. Fixed views: `node lab/rocketboxView.mjs`.

![Standing: two current figures left, three Rocketbox right](people/rocketbox-idle.webp)
![Walking](people/rocketbox-walk.webp)
![Heads](people/rocketbox-head.webp)

Reading: the Rocketbox people are plainly better in proportion, clothing, skin texture and walk. They are still game characters of an older generation: low-detail hair cards, painted eyes, flat shading on skin.

Measured: about 8,100 to 8,700 triangles and three draw calls per avatar; 0.87 to 1.03 MB each with 1024 px colour and normal maps as WebP; walk clips 0.11 MB, idle clips 0.74 and 0.98 MB uncompressed. The lab page loads them on demand, so the main game download is unchanged.

Not done: nothing on the street uses them yet. The game's people run through `walker().pose()` with seating, doors, carrying and foot placement; these avatars only play clips in the lab. Facial shapes ship in separate `_facial.fbx` files and are not converted. No frame rate on real hardware.

### Bridge from the existing pose system (work in progress)

`src/cast.js` dresses a `walker()` rig as an avatar and copies its solved pose onto the avatar's bones each frame (`?lab=rocketbox&only=1&bridge=idle|walk|sit`). Arms, legs and trunk follow correctly. Hands still bend outward and fingers over-curl, so it is not used on the street. Driven this way the avatars look stiffer than with their own captured clips, which points at the pose system, not the bodies.

## Step seven: passers-by on ready-made avatars and captured clips

Passers-by (`walker(tone)` with no uniform and no fixed face) now wear one of six Rocketbox avatars, chosen from their tint, and move on captured walk and idle clips blended by gait (`performer` in `src/cast.js`). The old pose still runs underneath for its side effects; when a passer-by does anything the clips do not cover (an action, carrying, sitting, a door, a jump) the avatar falls back to the bridged pose. `?cast=off` shows the generated figures.

Above: generated figures. Below: the same six passers-by through the same code with avatars and clips (`?lab=rocketbox&set=street`).

![Street figures before and after](people/street-pair.webp)
![Side](people/street-pair-side.webp)
![Heads](people/street-pair-head.webp)

Not verified or not done:

- No capture inside the world yet; the pairs use the street's code on the lab backdrop.
- Six avatars, so repeats appear in a crowd (two identical men above).
- Clip stride length is not matched to the game's walking speed, so feet may slide; feet do not follow slopes or kerbs in clip mode.
- No run clip; a running passer-by walks faster.
- The bridged fallback still has the hand fault.
- Staff, seated guests, the companion and the player are unchanged.
- Avatars load after the first frames, so a passer-by shows the generated figure briefly. About 5.7 MB for six avatars, fetched on demand; no offline-cache entry was added. No frame rate on real hardware.

### Stride matched to distance, a run, packed clips

`art/rocketbox.py` now packs each clip as 16-bit bone rotations plus an in-place root track and records the clip's forward travel. Walk clips are 8 to 9 kB and idles 85 to 119 kB (previously 0.1 and 0.7 to 1.0 MB as glTF); six clips total 243 kB. The street plays each gait by distance over its own measured stride (1.21 m male and 1.46 m female walk, 2.11 m run per cycle, scaled with the avatar), so feet should not slide, and blends walk into a captured run.

![Walk above, run below](people/street-gaits.webp)

Open: sliding is argued from the measured travel, not yet measured on screen. Turn, start and stop clips exist in the library but the pose interface gives no intent to choose them. Street passers-by are not given a ground function, so foot placement on slopes was not built yet.

### Bridge hands, interim

In the bridged fallback the avatar's wrists and fingers now keep their own relaxed rest pose instead of copying the rig, which had bent them outward. Standing and seated poses read correctly. The cause of the bad copy is not found, and until it is, a bridged hand does not close around a cup, bag or door handle.

![Bridged pose: standing left, seated right](people/bridge-rest-hands.webp)

### Seated clips, planted feet, guests, and a first in-world frame

Sitting is now a clip layer: a captured seated idle blends in with the pose's `sit` weight, the avatar's pelvis rests where the rig's own solve put its hips on that seat, and a two-bone leg correction (`plant` in `src/cast.js`) brings each ankle to the floor because our seats are higher than the captured chair. Avatar size now comes from standing height; it had been measured from whatever pose the person was in when the avatar loaded, which shrank seated people. Café guests (`guest` flag) use avatars too.

![Seated and walking: generated above, avatars below](people/street-sit-pair.webp)

First frame from inside the game, outside Dune Café in Santa Monica: a passer-by on an avatar and captured walk at left, with the player and companion still on the generated figure.

![In the world](people/in-world-passer.webp)

Open: seated guests who are drinking or eating fall back to the bridged pose, with a visible switch and open hands around the cup. No in-world frame of a seated guest yet. Stools and benches of unusual height are untested. Staff keep the generated figure because the library has no café uniforms.

### Every non-uniform person, and who they present as

Correction: the first rule only converted people made without a fixed face, which left out most street pedestrians, including named ones. Every person without a uniform, other than the player, now takes an avatar. The regional pack gained `presents` (name to `f` or `m`, validated in `src/builder/compile.js`) so a named pedestrian gets a matching avatar; `walker()` takes it as a sixth argument. The six values for California are invented, not sourced. People without the field take any avatar.

![Bea outside Dune Café, beside the unchanged player](people/in-world-bea.webp)

Open: only `src/people.js` passes the field; other callers (regulars, guests, crosswalks, beach and cliff life) pick from all six avatars. A person shows the generated figure for the first second or two.

### The player: a chosen character

The player is a ready-made character on the same clips as the street. Two defaults, both recorded variants in `art/rocketbox-inputs.json` and repainted by `art/rocketbox.py`; mesh, normals and skeleton are the source's.

- `pf`, the default: Female_Adult_03 (East Asian face, black hair, brown eyes, tank top). Skin colour on head and body is moved to the fair tone of Female_Adult_08 (per-channel mean and spread of log colour measured on each head map's bare neck patch). The black trousers are repainted as blue denim by brightness, so the folds stay.
- `pm`: Male_Adult_07. Grey blazer repainted blue, rust shirt white, jeans beige, hair and brows darkened. Skin and face unchanged.

A first attempt joined Female_Adult_08's body to this head; the owner then chose the Female_Adult_03 body, and that join was removed.

![Sources at the ends, the two defaults in the middle](people/player-defaults.webp)

![Heads](people/player-heads.webp)

![Default player standing and walking](people/player-walk.webp)

`walker()` treats the player like a passer-by with one difference: the avatar comes from the saved look's `character`, applied through `persona` in `src/identity.js`, and can change at run time. Clips drive standing, walking and running; car entry and exit, sitting, eating, drinking, wading and jumping go through the bridge. The creator opens on a Character row: the two defaults, the street avatars, and Custom figure, which is the generated figure with every earlier option. Saves without the field take the default; nothing else in a save changes. `?cast=off` still shows the generated figure everywhere. Female_Adult_03 and Male_Adult_07 are reserved from the street so the player meets no twin.

![Creator on first run](people/player-creator.webp)

![Stepping out of the car in Malibu, bridged pose (earlier variant)](people/player-in-world.webp)

Open, stated plainly:

- These are 2010-era game characters. Close up the faces are flat and the hair is cards with hard alpha edges. Not photoreal.
- The man's shirt is a buttoned collar shirt painted white, not a polo; the mesh has no polo. The repainted denim and beige are the source cloth's folds in a new colour, not a new fabric scan. The tank top stays purple and the tattoo and wristband stay.
- With a ready-made character the barber and clothes shops have nothing to change; they say so and offer **Use custom figure** in the fitting itself. Cancel keeps the ready-made character; saving keeps the custom figure. Bought items stay owned.
- Courier pack, shore gear and held items are still attached to the hidden rig, whose proportions differ from the avatar's, so they can sit slightly off the body. Bridged hands stay open (fault above).
- The companion and the driver seen through the windscreen are unchanged.
- Checked in the lab view and the creator, and stepping out of the car in the game with the earlier variant; a long on-foot play pass on real hardware has not been done.

### Apron staff

Staff made with a shop colour and a fixed face (baristas, table service, counter staff) now wear a street avatar with an apron in that colour. The apron is not a mesh: `art/rocketbox.py` bakes one small mask per avatar (`<key>_apron.webp`, under 2 kB each) by giving every texel of the body map its 3D rest position and marking the bib, waist band and straps from heights in `art/rocketbox-inputs.json`. `src/cast.js` tints the body map through the mask, so any shop colour works on any avatar with no new asset. The generated cap, face and neck on the head bone are hidden with the rest of the old body.

![Generated staff before](people/staff-before.webp)

![Apron staff on avatars](people/staff-aprons.webp)

![From behind](people/staff-aprons-back.webp)

Open: the apron is paint on the clothes, flat, with a rough lower edge where shirt hems overlap trousers, and it stops at the hips because the legs are separate surfaces. No cap and no name tag. Staff who only had a plain coloured shirt and no fixed face (attendants, clerks, vendors without a face) keep the generated figure. Which avatar a staff member gets is arbitrary, not regional data. Checked in the lab view only, not behind a counter in the game; bridged hands stay open while serving.

### Bridged hands: cause found, hands meet what they hold

The "wrist copy bends the hand" fault had two causes, neither in the wrist itself.

1. Finger bones never received a rest-direction correction: the lookup for the joint that gives a bone its line fell back to the bone itself for every finger, so fingers were posed from the avatar's A-pose frame. Fingers now take their first child's line (a fingertip continues the segment before it), and the hand also matches the line across the knuckles. Measured in the lab on a carried cup: upper arm, forearm, hand, knuckle line and index segments of rig and avatar agree to two decimals.
2. Matching every bone direction still left the avatar's wrist about a hand's height from the rig's, because arm lengths and shoulder heights differ, so the cup hung in the air. The bridge now ends with a two-bone arm correction (`reach` in `src/cast.js`, the leg correction generalised to a point) that brings each wrist to the rig's wrist and keeps the hand's attitude.

![Before: the hidden rig holds the cup, the avatar's hand is elsewhere](people/bridge-cup-before.webp)

![After, standing](people/bridge-cup.webp)

![After, seated](people/bridge-cup-seated.webp)

A change between clip and bridged pose is now eased over a third of a second from the pose last shown.

Open: the three leftmost figures in these views are made without the guest flag and carry no cup model; that is the walker's own behaviour, not the bridge. The grip was checked on a carried cup only: door handles, bags, steering and eating were not looked at. The eased change is not yet captured in motion. Seated guests still leave the seated clip for the bridged pose while they drink; they now ease into it and hold the cup.

### Carried cup and cabin arms

**Carried cup.** After the bridge fix the wrist still looked bent around a cup. The cause was not the bridge: the shared pose carried a drink at hip height beside the thigh, which forces a nearly straight arm with the hand cocked back to keep the cup upright. The idle carry position in `src/walker.js` now sits at the waist in front of the body, so the elbow bends and the forearm points at the cup. This is the one shared definition, so generated figures and avatars both change; the seated and raised positions are numerically the same as before. The bridge also gained `relax` in `src/cast.js`, which swings the avatar's elbow around the shoulder-wrist line to where the wrist bends least without moving the wrist or the hand; on the cup it makes only a small difference.

![Carry before (top) and after, from the side](people/carry-cup.webp)

![Carry after, three-quarter view](people/carry-cup-front.webp)

**Cabin.** The first-person driver is a separate hand-built body (`src/grip.js`), not an avatar. Three changes:

1. The elbow no longer sits on one fixed side of the shoulder-hand line. It swings (searched each frame, damped) to where the forearm leaves the hand along the line measured on the wheel, so a hand lifted to smoke is not met by a forearm from the wrong side.
2. With the arm out of the window, the empty hand is turned toward its forearm when the wrist would bend more than 0.6 rad. It drooped about 74 degrees before.
3. The cabin body follows the chosen character. Variants in `art/rocketbox-inputs.json` carry a `cabin` entry (top, legs, skin, bare arms); `dress()` in `src/identity.js` applies it. The default woman now has bare arms and blue jeans in the cabin, the default man a navy sleeve and beige legs.

![Hands on the wheel](people/cabin-wheel.webp)

![Arm out of the window](people/cabin-window.webp)

![Smoking](people/cabin-smoking.webp)

Open, cabin: no before captures were kept for these three views. Bare arms are smooth tubes with a visible seam and a tone step where they meet the hand mesh; there is no elbow or muscle shape. The watch and its strap stay on every character. The window hand rests in the air beside the door rather than on the sill. Stock street avatars chosen as the player have no `cabin` entry and keep the creator colours and a sleeve. The driver seen from outside is still the generated head and body. Checked: wheel straight, arm out, smoking raised hand. Not checked: wheel turned hard, leaning, roof reach, eating or drinking in the cabin, the default man.

Open, cup: checked standing and seated in the lab only; walking with a cup, handles, bags and eating were still not looked at.

### Held drinks and the driver's seat, on the avatar's own arms

The owner reported two things: on foot, "when character holds coffee or water bottle, wrist and arm look very unnatural"; in the car, "cabin view looks very off". Four causes were found, three of them shared.

**1. Skin tore into shards away from the world origin (on foot and in the seat).** three.js hands the GPU each bone's matrix in world space as 32-bit floats. The coast road runs to about 300 km from the origin, where a float is good to about 3 cm, so every vertex of a Rocketbox avatar landed up to a few centimetres off, each bone differently. Hands are the smallest parts, so a hand around a cup suffered most. Near the origin (Santa Monica, about 4 km) the error is a fraction of a millimetre, which is why the lab and the district captures above never showed it. `steady()` in `src/cast.js` keeps each avatar copy's bone matrices relative to its own mesh, worked out in double precision; the largest offset sent to the GPU drops from 310 904 m to 1.6 m. The generated Custom figure was never affected.

![On foot at mile 314, coffee in hand: world-space skinning (left pair) and mesh-relative (right pair)](people/hold-far.webp)

**2. A held drink put the whole avatar on the hidden rig's pose.** The cup was placed for the rig's proportions; the avatars' shoulders sit 13 to 20 cm higher, so the arm ran nearly straight down with the hand cocked 57 to 66 degrees sideways and a raised rim stopped 11 to 27 cm from the mouth. `src/hold.js` now solves the holding arm on the avatar's own skeleton over its captured clip: the side the hand comes from and the elbow's swing are searched for the straightest wrist, the forearm shares the hand's turn, and each finger closes until it touches. Measured after: wrist 12 to 17 degrees, palm on the surface, rim on the mouth.

![Default woman on foot, before and after, coffee then water: carried, close, walking, raised, at the mouth](people/hold-woman.webp)

![Default man, the same views](people/hold-man.webp)

![Seated at a patio table in the game, both defaults: resting and drinking, coffee then water](people/hold-seated.webp)

**3. Fingers past a right angle hinged backwards.** Each finger joint took its hinge from its own segment's direction. Once the first joint had turned about 90 degrees, the next joints' hinge flipped and they opened instead of closing, so fingers stayed open on anything slim (a wheel rim, a bottle neck) and one or two stood off a cup. Every joint of a finger now turns on the first joint's line, and a segment may touch with its middle as well as its end.

**4. The first-person driver was one hand-built body for everyone.** Smooth tube arms 66 cm long with a seam at the wrist, the same hands and watch for every character. `src/cabinBody.js` now seats the chosen avatar: hips and legs from its seated clip, chest eased back and head level with the eyes at the camera, shoulders rounded forward, both arms solved by the same solver onto the rim, the window, the roof edge, a cigarette, a bottle cap and a held drink. From its own eyes the head is drawn in to a point at the top of the neck and the hair is hidden. The hand-built body remains for the Custom figure, while an avatar downloads, and when one cannot be had (offline).

This seat is far from this wheel: the eye is 64 cm behind the wheel's centre and shoulders hang behind the eyes, so the default woman's 49 cm arms could not reach it from any posture. Arms are therefore lengthened at the elbow and wrist until a hand a little above a quarter to three leaves the elbow bent and a hand carried to the top of a turning wheel is still on it, by a fifth at most: 1.19 times for the default woman, 1.10 for the man.

![Hands on the wheel: straight, turning left, full right lock. Before and after, woman then man](people/seat-wheel.webp)

![Looking down, looking left along the arm, arm out of the window](people/seat-look.webp)

![Coffee in hand, a sip seen from the side, opening the water](people/seat-drinks.webp)

![Smoking, leaning out and looking back, standing through the roof (Sierra), and a view from a camera outside the door with the first-person body still drawn](people/seat-other.webp)

![The driver seen in chase view: the built shoulders before, the chosen character after](people/seat-outside.webp)

`npm run lab:hands` measures the held drinks in the lab; `npm run lab:cabin-hands` measures the seat in the real game and fails on the built arms and on world-space skinning. The views were taken in the real game on Chrome with ANGLE Metal, frames stepped by hand, with the hooks `lab/handsView.mjs` uses. That script reproduces the wheel, look, window and drink views, and its `EXTRA` variable (`&cabin=classic`, `&hold=off`, `&steady=off`) shows what each change replaced. The smoking, leaning, roof, outside, seated and mile-314 views were one-off captures from a session script that was not kept.

Still wrong or not looked at:

- **Straight, long arms, and a gap behind the back.** Fixed afterwards by moving the seat; see the next section.
- **Looking steeply down** shows the chest and collar, as it should, and at the very bottom the closed top of the neck.
- **Window arm.** A loosely closed hand held out in the air beside the door, arm nearly straight, not an elbow resting on the sill. Leaning out, the left hand floats by the door and the right goes over the top of the wheel; both were looked at from one angle only.
- **Smoking.** The cigarette is still placed by the built hand's frame and the avatar's fingertips are brought to it, so it sits at the first two fingertips rather than between the knuckles. The lighter hand was seen in one frame.
- **Drinking in the cabin.** At the sip the cup fills the view, as before. The rim still goes to where the built body's mouth was, about 4 cm from the avatar's; not visible from the eye, not measured. A meal and chips in the cabin were looked at once, on the woman, and no image was kept: the burger sits in a closed right hand; a chip hovers a centimetre or two above open, spread fingertips instead of being pinched.
- **Lock to lock** the rising forearm turns up to 70 degrees on the man. An elbow moves at most 2.7 cm a frame at 30 frames a second in the check; no pop was seen, but it was not filmed.
- The watch belonged to the built wrist and is gone for ready-made characters. The pedal foot stops short of the pedals on short legs (under the dash, not visible). The passenger and companion are unchanged.
- The roof view exists only on the Sierra and was captured by forcing that model in the harness.
- On foot, only coffee and water use the new solver. Door handles, bags, food, the bottle cap hand and smoking on foot are still the bridged pose.
- Frame cost: 10.1 ms a stepped frame with the avatar seated against 10.0 with the built body (Mac mini, Chrome ANGLE Metal, 1200 by 760, 200 frames). Not measured on other hardware.

### The seat, closer to the wheel

The driver's seat and camera moved 12 cm toward the wheel together (`driverSeat` in `src/cabinSystems.js`), which let the body sit up against the seat. The default woman's arms are 1.03 times their own length instead of 1.19, the man's 1.00 instead of 1.10, and the elbows bend. Wrists on the wheel are within 22 degrees; the limit is 25.

![The view at the wheel, before and after, woman then man](people/seat-closer.webp)

Checking it from outside showed a ready-made character getting out of the car standing, head through the roof. That was older than the seat and is fixed: see the development log.

![The driver from the passenger side, and getting out: before and after](people/seat-getout.webp)

Still open then: the window arm beside the door and the floating hands when leaning out (both fixed below); looking straight back shows the inside of the collar.

### Everything else a hand holds

The same solver now holds packets, boxes, chips, burgers, cigarettes, the lighter, the car door, a handlebar, a fishing rod and whatever a caller describes. A thing states its shape once and both the walking figure and the driver use it.

![Default woman: packet, lunch box, chip, burger held, burger bitten, cigarette. Before above, after below](people/hold-things-pf.webp)

![Default man, the same](people/hold-things-pm.webp)

![Handlebar, surfboard and fishing rod, woman then man](people/hold-gear.webp)

![In the car: arm along the door, cigarette, burger, leaning out](people/seat-hands.webp)

Measured on both defaults: wrists within 40 degrees of straight and 25 sideways, the hand within 1.2 cm of its place, elbows below the shoulder. A burger at the mouth is the tightest (35 to 37 degrees in the car).

Still wrong or not looked at: the thumb does not reach round to the far side of a packet or box and rests on its edge; a burger at the mouth fills the lower half of the driver's view; the surfboard carry, kayak paddle, dog lead and pier rail were not looked at in place. At Bubuey's these were: regulars with hands on the table and a cup held and raised, a box and a cup handed over the counter, and a server carrying a tray from underneath with both hands. Looking straight back still shows the inside of the collar.

### 19 December 2026 · Food and shore gear after PR #4

**At the wheel.** The driver takes a bite from the near slope of the bun and lowers the far edge by about 10°. The mouth and hand follow the shrinking portion. The burger keeps its mesh and portion sizes. The shared solver projects each finger against the actual cylinder angle across the palm, cached in 0.05 radian steps. A diagonal grip without this correction put the index fingertip up to 17 mm inside the cylinder.

![First bite on Highway 1 with pf, original on the left and revised pose on the right](people/remaining-bite.webp)

In the 1200 × 760 driver check, the highest projected burger vertex moved from about 53% down the frame to 74% for pf. The revised pm pose reached 75%. Both began with a fresh meal. The nearest rendered vertex was 1.9 mm from the lip midpoint and the right wrists bent 20° at the sample. The action label and lower steering wheel can still overlap the burger. The lab draws a paused frame, so the rear-view mirror can be dark. The pm wheel wrist also crossed 25° sideways with the other arm on the door at baseline. Allowing the palm to angle up to 0.36 radians across the rim brought it back to 23°.

**Packet and box.** The old thumb pad fell short of the opposite plane by 29–36 mm. Thick items now sit nearer the knuckles. The thumb solver guides the last joint around the back edge before bringing the pad onto the opposite face. The seated box tips toward the wearer. The probe checks the signed distance to the thumb side, depth within the package and travel from the last joint. This also covers the left hand during a chip bite.

![Each row compares old and new thumb contact on a packet and box for pf, then pm](people/remaining-grips.webp)

**In place.** Cal's arm went through the board with as much as 103 mm of missed reach. Carrying it from the upper rail keeps the elbow clear. Gus's wrist bent about 70° around a point disconnected from the moving lead. The dog now carries a short grip in the same mesh batch. Both promenade and scheduled dog walkers use its position. The wharf angler missed the supporting contact by up to 116 mm in the baseline sample. Standing closer puts one palm on the cap and the other on the crank during the reach. Light omits the crank and its reach.

![Pismo at noon, original on the left and revised on the right. Surfboard, dog lead and fishing station](people/remaining-pismo.webp)

The Pacific Grove paddle already met both hands through the stroke. The Santa Monica player cast pivoted about the feet, leaving the lower hand up to 111 mm short. The rod now rotates around that hand using Three.js Object3D.pivot. A single Line3 defines the cork and both contacts.

![Gardens paddle stroke and the two default players fishing on Santa Monica Pier](people/remaining-water.webp)

The stepped game check uses 960 × 600 views, 50 ms steps and actual streamed characters. It measures the nearest point on the equipment triangles to each solved palm, independent of the target supplied to the solver. The Pismo reel sample covers full contact, the paddle covers a stroke and the player tests use J to cast and retrieve. Counts are whole-scene samples from Chrome on Apple M2 and vary with streaming.

| View | Frames | Worst palm gap in mesh space | Max wrist bend | Calls | Triangles |
| --- | ---: | ---: | ---: | ---: | ---: |
| Pismo board | 26 | 4.2 mm | 22.3° | 555 | 1,504,347 |
| Pismo lead | 26 | 4.3 mm | 18.5° | 675 | 1,758,297 |
| Pismo cap and crank | 26 | 6.0 mm | 36.3° | 361 | 1,071,786 |
| Gardens paddle | 58 | 1.6 mm | 15.2° | 131 | 497,218 |
| Santa Monica cast pf | 15 | 2.3 mm | 18.3° | 66 | 710,176 |
| Santa Monica cast pm | 15 | 2.3 mm | 18.0° | 66 | 705,316 |

**Cost and limits.** The lead adds 48 presented triangles in the matched view, with no extra call. No added runtime asset bytes, loaders, licence changes or dependencies. The registered MIT Rocketbox avatars and clips still total 10,065,882 and 528,884 bytes respectively. Three.js 0.187's CCDIKSolver expects a SkinnedMesh and bone targets. The existing cached joint solver already has the wearer measurements, finger limits and local prop constraints. Only grip placement and shape inputs needed tuning. These are hand-authored approximations. The checks allow small skin intersections, especially at the rigid box lip. They do not validate garment fit, every crowd rig, real-time frame rate or a disconnected standalone build.

Run `npm run lab:hands`, `npm run lab:cabin-hands` and `npm run lab:gear-hands` with `REVIEW=<directory>` for the fixed views. The before images use the corresponding 4e439dc poses with the same cameras. See the [focused run record](../records/runs/people/remaining-hands.log).
