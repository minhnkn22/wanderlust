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
