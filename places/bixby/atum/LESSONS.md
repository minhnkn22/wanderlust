# What earlier places taught

Each of these cost hours or was found by a player. Add yours in the change that fixes it: what was seen,
the cause, what to do. The first ones come from Malibu (Wanderlust, a coast road with a
car and a café). Mirasa (homes to walk through) and Veil of the Mandate also build on these engines.

## Looks

- **Check the silhouette from the road.** A coastal survey used broad rows of heights and a finer aerial image. The colour loaded properly, but the cut in a headland was missing. Match a fixed approach view to a road photograph before changing exposure. Fit the grade and the land to the same height survey, then put extra readings where the profile would miss the rock. Run a bridge and two neighbouring triangulation windows as well as the single view. An observation belonging to another arm of a winding road can reach a tile that has never seen that arm.
- **Read the accents on a sign, not only its letters.** Boards said CÔNG TRƯƠNG for CỔNG TRƯỜNG for days. A web font comes in parts, and the plain part has loose marks. Asked first, it sets a letter with two marks together from pieces that lie on each other, and nothing warns. Ask the part with the whole letters first, and check that each letter is one glyph. Marks also reach out of the height that a face says of itself: measure the ink.
- **Judge rows from the driver's seat.** A planting passed cover and clearance checks yet the bushes followed the survey lines in parallel. Move estimates within each cell, then sample the floor and check cover, paving and buildings again. Preserve surveyed crowns and the same positions when returning.
- **Measure the street wall at its door.** A six-metre building on a hillside looked four storeys high. Starting its ridge above the highest corner put a whole bank under the shop. Register the real outline and its elevation survey, keep the eaves clear of coarse terrain, and sample the ground under the entrance for the layout. Compare at driver height. Looking down at the roof hid the error.
- **Check the plant parcel and the view together.** A road could know thousands of plausible roots and draw no leaves. Ask for roots in the active world frame, share one renderer and check the actual near and far batches at a join. Use the packed plant atlas when measuring memory. With loose source pictures the same view charged the card many times as much for the leaves.

- **Walk to the side of the seat.** A mapped resting point and a surveyed walking route both ended in the middle of the same bench. Adding solid furniture made the last step impossible. Preserve the resting point, put the standing approach beside it, and test the walk in both directions. Use the seat slat for the seated body's origin and the actual tabletop for anything in reach.
- **Gaps make a row of houses real.** Not the windows: the garage before the house, the low wall, the hedge, and the strip of sea between two of them. All of it was in the survey.
- **Test the smallest one.** Doors looked right in twelve pictures. Asked for the lowest of all, the list said 75 centimetres.
- **Players name the parts made by eye.** In one sitting the owner called out hovering boats, a sitter inside a bench, a plastic
  cabin, a still sky and an odd wing mirror. Every one was a stand-in. Nothing measured was on the list.
- **Take the material before the light.** The pier looked wrong in every light until its boards got the
  reflectance read from an overcast photograph with a white thing in it for scale.
- **Haze was hiding the place.** A value left from an older renderer took 0.15 % of the light for each metre. The real one was near a sixth of it.
- **Judge light at four hours.** Noon, low sun, twilight and night, dry and wet. A fix for one hour broke another three times.
- **Colour of light through several steps.** Emission was read as if it were already linear and came out dim and red. Test a known colour through
  the whole chain.
- **Keep data pictures lossless.** A cloud map saved as lossy WebP gave a blocky sky, because its colour channels are numbers.
- **Generated tangents turn normal maps.** Skin and cloth were lit from 90 degrees away until tangents came from the texture layout.
- **Sharpening needs smooth edges first.** An upscaler makes stair steps clearer. Give it SMAA and 4x multisampling.
- **Grass costs most where none grows.** A carpet of cards went with the eye and did all its sums for every corner, also over the street, and threw the card away at the end. Seven draws of 68,000 triangles took 3.2 ms. Asking the map first and
  sharing the corners left 0.8. The largest difference across four views was one step of 255 in four pixels, within repeat-run variation. Hide each part of a street in turns and time the whole frame: what costs much and draws little is where to look.
- **Leaves belong with the solid things.** `ALPHA_ANTIALIASING_EDGE` in a leaf shader sends every leaf to the pass for transparent things. In open scrub that was 3 ms of a 17 ms frame, and with SMAA over the picture nobody could see it.
  Fewer triangles had saved nothing. Switch parts of a shader off while it runs before thinning out what it draws.
- **A photograph from above has shadows and crowns on it.** Drawn on the ground below trees that stand there again, they made it black. Take off a photograph whatever the game draws itself: light, roads, trees.
- **Average what is smaller than a pixel.** Ripples, leaves and boards alias into gravel and sparkle. Widen roughness by the slope that was lost.
- **Mirrors and glass show what is there.** Trim that reflects an open sky in a closed cabin looks like plastic. Let light in only through the measured
  windows.
- **Global bounce light is not free.** Godot's SDFGI broke leaf cards and drew wrong depths on Metal, and VoxelGI was rejected with measurements. The room solver in
  `environment/` costs under 1 ms. Screen-space bounce leaves dark specks on dim linings.
- **Lamps with moving shadows are dear.** Rectangle lights with shadows cost 12 ms in a street of lit windows, a plain lobe 0.2 ms.
- **Do not use a tiled scan for prints and stains.** The repeat shows on an open beach. Place each one.
- **Scans glitter without smaller copies.** Godot makes no mipmaps for pictures it was not told about, so asphalt sparkled from ten metres on.
  `tools/polyhaven.py` writes the setting beside each picture.
- **Do not spread real things evenly.** A stretched scan of a reef lay every 60 m along a beach that is clean sand in reality. Put the aerial photograph under the plan before
  asking for a better model: most of them had to go, and the ones that are there came out of a laser survey.
- **Ask for the whole frame, not for the renderer's own clock.** On Metal its measured time left out most of the work, so boulders that cost 5 ms seemed free. Show and hide the
  thing in turn and take the pace of whole frames, with `lab/pace.gd`.
- **Godot thins by the length of edges.** Scans keep their detail in the relief picture, so a `lod_bias` of 0.2 looked the same and took four fifths off the cost.
- **Invented ground finds what the eye does not.** Ellipses over the photograph looked right and were a third too wide, since blurring draws a foot out. A test with stones
  of known size showed it at once.
- **Ask which plants grow there.** Malibu's dunes had tufts of tall grass, as dunes have in pictures. Of all sightings within six kilometres not one is of such a grass. What grows
  there is flat, silver and green, and it took a minute to look up.
- **A photograph brings its own scale of colour.** Leaves cut from pictures come out in the light of that day. Bare sand beside them has a known brightness, so the light can be taken out.
- **A mat is not a flat bush.** Lit like a dome, a creeping plant was white on one side and black on the other. Its leaves look up, and it has to follow the ground.
- **One direction is not enough for a coast.** Laid along the mean of 2.5 km of shore, the tracks in the sand ran 29 degrees askew at both ends. Pictures looked right. A test that compared
  them with the shore at each place did not. Then a reviewer found that neighbouring stretches still disagreed by 45 cm on a bend, because each looked for its place along a straight line and
  not straight across to the shore.
- **A scan has ruts too.** The first try drew tyre tracks on top of a scan that already had them.
- **Seen from behind.** Signs read backwards and lettering showed through. Walk round every flat thing once.

- **The next place starts where the starter starts.** Malibu's finish took 65 commits and stayed in Malibu. Hanoi began with three flat colours and an empty sky, and most of its first days went into what Malibu had
  already solved. What makes any street believable belongs in what `new.py` makes, as stand-ins that say so, not in a list of modules to find.
- **A new module beside an old one forgets what the old one knew.** `fronts/` had no streaks under its sills though `architecture/` had drawn them for weeks, and nobody noticed until both were laid side by side. Before a second
  one of anything, read the first and share the rule: one include for wall ageing, one for worn paint.
- **Divide by the mean of the same thing.** Scans of walls were read as the screen shows them and divided by their mean in linear light. Paint that was measured to the percent came out 1.4 times too bright, burnt
  out, and looked like plain white plaster for two weeks. Draw a grey card with every new surface.
- **A number that a bare street passes is no bar.** Detail at 15 m looked like a good measure. A street of plain colours got as much there as Malibu, from its kerbs and shadows alone. Try a check on the worst picture you have
  before you trust it on a good one.
- **Paint a map of kinds only where it is asked.** The border between two kinds of ground wanders by half a metre, so that it is no staircase. Where the map said "road" beside a yard, puddles of asphalt lay in the yard.

- **A colour ramp eats a scan.** Mixing between a dark and a light tone by the scan's own light looks right at arm's length and kept a third of its contrast. Compute what a scan shows through your camera before you look for a finer one:
  2048 pixels in place of 1024 added a twentieth, taking the scan's light as it is doubled it.
- **The first thing that reads as writing or goods is judged first.** Once walls and ground held up, plain blocks behind a pane were what one saw. Nine pictures of real shelves cost 600 kB and an evening of a slow machine.
- **Far things need the air before them.** Hills without it stood like cut card, however good their colour. With the sky's own scattering they were ten kilometres away.
- **A thousand balls are not a hillside.** Bushes drawn as single lit balls looked like pebbles from afar. Scrub closes: light it nearly as level ground, and darken the ground under it.
- **A window at night is a lamp, and a pixel holds many.** Averaging a far wall gave a tower of lit flats the brown of its walls. Work out what light leaves the windows and add that, however small they are. And a room that is lit alike all over is a sheet of paper: hang one lamp in it.
- **What is decided for a cell must not be asked of a pixel.** Dark storeys were worked out from the height of each spot on the wall, and ended in black rectangles half way up a pane.
- **The end of the survey is a hole.** Past the box lay a brown void, and from a high road one sees it at once. Coarse heights and a satellite's picture fill it in an hour.
- **Godot turns the normal of a back face round by itself** where a shader has `cull_disabled`. Doing it again (`if (!FRONT_FACING) NORMAL = -NORMAL`) draws hair, leaves and cloth black from behind. Only a closed
  part that a mirror turned inside out wants it. Four squares facing four ways, drawn once, settle which case it is.
- **A cloth that writes `ALPHA = 1.0` is not solid.** The Compatibility renderer sorts such a shader with the see-through things. Its early depth pass, which would
  save it, is switched off on Apple, Adreno, Mali and PowerVR chips, so on phones and Macs the white sheer covered the grey drape before it. The software renderer
  of a cloud machine has the pass and showed nothing wrong. Give solid things a shader without `ALPHA`, and look at pictures from a real chip.
- **`BAKE_DISABLED` does not keep a lamp out of a VoxelGI.** Its bounces were in the lightmap already, came a second time, and rooms lit by lamps were up to 1.6 times as bright. Set
  `light_indirect_energy = 0` as well.
- **Contact shading draws a dotted line round every edge in the Compatibility renderer.** Godot's `ssao_enabled` is fine in Forward+. Turn it off where `RenderingServer.get_current_rendering_method()` is `gl_compatibility`,
  and look at pictures from both: a browser's never had it, so only the desktop's Compatibility pictures looked wrong.
- **One glaring spot can take the range of a whole picture.** Light in eight bits shares one scale. A few texels beside a lit strip were 51 where a wall is 0.03, and the ceiling kept six codes of 255: grey patches with hard edges, in four homes before
  anybody saw it. Ask how much one code changes an ordinary wall, not only the brightest place. `tools/roomlight` has `knee` and `check` for it.
- **Baked shade is too deep under cards.** Rays that start under a layer of hair hit it at once, and the head turns black in spots. Give shade a floor there.
- **Hold an explanation against a picture before telling it.** The shoulder of a car mirrored too little sky. The numbers said that the whole picture was too dark, and it was; made twice as bright, the shoulder was as dull against the wall as before.
  Next the lean of the panel was blamed, 30 degrees where about 50 would give that light. Measured over eight photographs the real panel cannot lean so far, and with its true creases the shoulder was as dull as before.
  What is left is what stands opposite. Three explanations, each with numbers, and two were wrong: change the suspected cause alone and look whether the thing goes away.
- **Know what you divide by.** The brightest part of a picture's upper third was taken for a white wall. In one picture it was the sky.
- **What is drawn nearer than it is bends between its corners.** A far road squeezed toward the eye rose above its own cars, and only from far enough up. Give long pieces corners close together, and paint what lies on one plane in order instead of stacking it in steps.
- **Move the eye before you call a backdrop done.** From where it was made everything fitted. From 8 m aside the painted skyline stood in front of the fields. Put a loud colour in place of the sky, and holes show themselves.
- **How far away something is counts from its middle.** Tar for the yards of a whole street was one mesh, 1.8 km long, and with a drawing distance of 700 m the first and the last of them lay bare while one stood in them. The paint on it, another mesh with another middle, was there. Cut what follows a road into pieces.
- **What stood there tells what did not.** Entrances to thirty yards were guessed from straight above, where a dropped kerb cannot be seen. The cars that had been surveyed along the same kerb for another purpose showed in a second which of them were wrong. Before guessing, ask what is known already about the same place.
- **Metres along a bend are not metres.** Laid out along the road, stalls 2.7 m apart are 1.7 m apart on the inside of a sharp curve, and every check that was done on the plan said they were free. Lay out along the road, but measure what has to fit in the world.
- **Who opens a gate meets what was behind it.** Poles without a body had stood at the back of the pavement since the beginning, and nobody could get there. With yards behind it one walks through them. When ground becomes open, ask of everything on it whether it is solid.

- **Two things oddly close together: ask the photograph again.** A lamp on a sign's mast stood two metres from a lamp post. The picture had one lamp there, on the post. A list that was read once has mistakes that show only when it is built.
- **A photograph from above tells how worn, not how bright.** In one that was developed for the eye asphalt was nearly as light as concrete. Keep its differences, and give each kind of ground the light that it is known to throw back: about 0.12 for worn asphalt, 0.33 for old concrete.
- **What is usual has to change slowly.** Each section cleaned its photograph by its own middle value, and a crossing was cut in two by a straight edge. Blend the middles of neighbouring sections.

- A painted roof covered the entire panoramic glass even though the glass node existed and the silhouette
  matched the photographs. A roof channel stopped short of the hatch seam, so two probes selected the
  same region. Require distinct regions, form the full inset before splitting at the centre, then cast rays
  through the finished opening. Check just below the glass too. A black backing strip can hide there.

- A smoother body fit moved a narrow bonnet return and left a black wedge in side view. The silhouette
  barely changed. Inspect transverse sections over the shared edge as well as the outline. Check both
  sides again after mesh reduction, where a long triangle can span several stations.

## Motion and feel

- **Take the way from the recording as well.** A walk on the spot, moved at an even speed, slides: a body goes faster and slower within each step. With the metres of every frame kept, the foot on the ground stays within a few centimetres.
- **A new rule for traffic is a new kind of standing still.** The car that drives by itself crept through its first red light: what frees a stuck car took waiting for being stuck. Look for everything that watches for a car that does not move.
- **Work out braking from the line, not from the car before.** A light treated as a standing car made drivers crawl up to it from a hundred metres away. An even braking to the line, begun half a second early, looks like a person.

- **A pose is checked at its ends, an arm goes wrong between them.** An arm on a window sill touched to the millimetre, and its elbow went 10 cm through door and glass on the way there: the one pose in between had been fitted to the woman and tried on the man. Measure the drawn skin on every few frames of the way, for every figure.
- **Between two frames blend points, not a turn and a way.** Where a bone's turn is told about the feet, half a turn with half a way throws the hand aside: 22 cm here, unseen in still pictures of whole frames. Look between the frames too.
- **Look at how a recorded motion begins and ends.** Motions of one set are said to share a stance, and one of them held a hand 79 degrees off it. Measure that for every bone, and lead over the ends.
- **Move bodies every drawn frame, not every physics tick.** At 55 frames a second a 60 Hz tick made clips change 20 times in two seconds and speed swing between 4 and 8 m/s.
  Test at 30, 55, 60 and 144.
- **Feet stand on what is drawn.** A height rule and the drawn slab differed by 3 to 21 cm. Bake the footing from the drawn mesh.
- **Ask a photograph for its date before asking it anything else.** The newest one of Malibu's beach, sharper than all others, showed ash where a row of houses had stood: it was taken after the fires of January 2025.
- **An empty place is a wrong place.** The beach had been measured to the decimetre, sand, stones, wrack and tide, and looked dead. A survey from the air shows how many people come and where they sit: near the dry edge and in clusters. Half of what lies there is within 1.8 m of the next thing, on a beach a kilometre long.
- **Whoever is set down later has to think of who is there already.** Everybody was solid, by the test's own radius, and still a trip saved on the empty sand at night went on at noon inside a ring of chairs. Save on every such place,
  load at another hour, and walk away with the game's own walker.
- **A right plan can stand at wrong heights.** Malibu's waterline agreed with the aerial photograph to a few metres while its road stood 2.3 m above the sea and the real one 5.5,
  and its sand fell to a flat bed that nobody had measured. Lay a few cross sections from a laser survey over the drawn ground before building on it.
- **Move the ground, and what kept its own height floats.** Umbrellas in Malibu got their height when a player came near. The bake that carried them into the native game had no
  player, so they hung at road level, unseen while the sand was nearly flat. Look for numbers where there should be a question to the ground.
- **Waves have to fit the depth.** Swell drawn for a steep bed laid a real, flatter one bare in patches far from the sand. A trough takes a share of the depth at most.
- **The surface of the sea is not ground.** Stones laid on it hung up to 1.1 m over the bed, and every picture looked right. Lay on the ground that is drawn and test the whole
  lower side of a thing against it. When measured things then drown, the bed is what was invented.
- **People do not move backwards in time.** Getting into a car is not getting out reversed. Watch footage, count seconds, then use captured motion.
- **Ease the hand, not the key.** Keys drive a target, the wheel and the view follow.
- **A camera should feel ahead.** Cutting between near and far at each obstacle was the most disliked thing in the café. Use `camera/boom.gd`.
- **What no hint names is not in the game.** A view from behind the car lay on V for days, in the list of all keys only. The player said there was none. Whatever changes how the whole game is seen belongs on the screen, says its name when it changes, and the first view is the one most people want.
- **A person who is in the way steps aside, and so do two of them.** Walkers that reversed on contact locked for good after half an hour. Run crowds for 30
  simulated minutes and count turns.
- **Never trap the player.** When a thing moves in an update, an older save can stand inside it. On load, step to the nearest open place.
- **Two polite cars wait for ever.** A departure that waits for a gap needs a plan for the car that is already beside it.
- **Nobody enters a junction without room behind it.** With one car standing in the middle, a town locks within two minutes. Plan as far as the next place to stand, and
  count everybody who was let in before, from every side. Count those too whose front has gone on and whose tail has not: one car on a side branch of 3 m closed a ring
  round a whole block.
- **Give a recovery a run-up.** A reset beside the goal counted as an arrival on the wrong side of the road.
- **Godot gives a gamepad arrows and nothing to choose with.** `ui_accept` is Enter and Space and `ui_cancel` is Escape, until a project adds the two buttons, so a menu can be walked through and not used. A test that sends the
  action instead of the button never sees it. Send the events of a real device. `interface/screen.gd` takes both buttons itself.
- **The first press of another device changes the screen.** The caps turn from Enter to A, the screen was built anew with them, and the button that was being pressed was gone before it was let go: the first press did nothing. Build
  nothing anew while something is held down.
- **A full rectangle is not one before it has a parent.** `set_anchors_preset(PRESET_FULL_RECT)` keeps the size a control has, so screens built in code stuck in the corner at no size, and no test of words or focus noticed. Use
  `set_anchors_and_offsets_preset` after `add_child`, and look at a picture first.
- **Done is not the same as told.** A story engine closes every step of an ended mission, also the ways that nobody went, so a journal that asked it gave away the other endings. Write down what began when it begins, and save that.
- **Words have no width before they are in the tree.** The tabs of the journal were measured just before they were added and lay over each other. Add first, then ask for the smallest size. And a list whose rows are only estimated cannot go to its end in one
  step: go, measure what came into sight, and go again.
- **No function in a static variable.** A lambda that a `static var` of a script still held when the game ended broke the memory of Godot 4.7.2: every picture was there, and the run ended with "double free or corruption". A bare
  script of ten lines does it too. Keep a value there, or empty it before `quit()`.

## Sound

- **Synthesised sounds are heard as fake at once.** Recordings, placed by dB(A) at the ear from published measurements.
- **Tie a sound to what is drawn.** The step when the shoe lands, the pass when the car is nearest, the breaker when the swell breaks.
- **A shore is a line, not a point.** Distance to the nearest water made the sea as loud behind a cliff as on its edge. Count each stretch of shore, with what the ground between takes from it.
- **Compare steps with no steps.** Steps that grow along a way over the ground looked thorough and missed a hill 14 m high. A slow version that takes every metre tells at once how good the quick one is.
- **Look at the mix as well as at the clip.** `AudioEffectRecord` on the master bus and a spectrogram of 20 seconds showed a chirp every 4.7 s and a whistle that wandered: the wind had been recorded at a living room's
  window. One loop is heard again and again, so take one with nothing in it that anybody could recognise.
- **Silence is a state.** Pause, mute, teleport and a despawned car each left something playing or remembered.

## Leaving

- **Work that nobody needs any more can keep a game from quitting.** After `wait_for_group_task_completion` helpers of the group may still wait for their turn, and Godot 4.7.2 then waits for ever. Call `threads.gd`'s `settle()` when the tree is left,
  and wait for every task, above all for a lambda. Three thousand tries to catch it by chance found nothing; reading the engine's source for the lock that both threads held found it in ten minutes.
- **A freeze that comes once in fifty runs comes once in four on a crowded machine.** Run six of the same test side by side on four cores. `anka_country` then hung in 71 of 262 runs without the repair and in none of 298 with it, which is a proof where fifty clean runs one
  after the other are not. Count as hung what has said OK and then used no processor time for four seconds: a slow run is not a hang.

## Speed

- **A thread that asks the card stops the game too.** Light copies of cars were read on another thread, and the street was slow for five to eight seconds all the same. `generate_scene()` puts every part on the card, and `surface_get_arrays()` asks it back, for which the card first finishes all its work: 0.4 to 1.2 ms, thirty times for each car. The clock of the main thread showed it under whatever call to the card came first in the frame, there the light. Read parts with `GLTFState.get_meshes()` and `ImporterMesh.get_surface_arrays()`, and give the card only what will be drawn.
- **What has been drawn makes the next upload wait.** With one finer car after the other, each new mesh waited 26 ms for the picture that still used the one before. The same meshes given in one frame cost next to nothing. Measure the frame in which something arrives, not only the thread that reads it.
- **Count each frame once.** A timer that counted two frames as one blamed 8 ms on mirrors that cost nothing. Use `lab/pace.gd`.
- **Swap one thing at a time.** 3.6 ms in the driver's seat was one shader working out each window twice. Fewer triangles saved 0.3 ms.
- **Look at draw calls after adding a second face.** Backs meant for road signs also went on 981 contact shadows and doubled the café's count.
- **A busy Mac lies.** Under heavy swap Metal timed out, frames came back black and tests hung. Repeat on a quiet machine before
  believing a failure or a saving. Run one job on the graphics device at a time.
- **Release the importer's data.** Freeing the glTF state as soon as the scene exists cut the peak by 134 MB for one model.
- **Reading a picture back is a wait, not a copy.** `get_image()` on a 1280 by 720 view cost 26 ms a frame on an M2, nearly all of it waiting for the card and turning formats. Asking for
  the bytes and taking them two frames later costs nothing that shows.
- **A saving is only a saving if the picture at the far end was looked at.** Shadows in Ocean Park fell from 8.0 to 2.1 million triangles, and three pictures at three, six and ten metres were the same as before. At 120 m every car floated: a limit of 90 m had left the shadows out, and trees lost theirs
  in a ring of twenty metres. The part that had been praised for it had saved nothing. Look at the distance where a rule begins and past it, and count again with one rule at a time turned off.
- **Count what throws a shadow, and into how many maps.** Godot asks for each of its four sun maps whether a node's box reaches into it, not where each copy in a MultiMesh stands. Three hundred cars in one node with a box round the whole world were drawn four times over. A plain hull made that cheap,
  and a true box spared another 7 to 16 per cent. `tools/play/cost.gd` tells shadows apart from what is seen.
- **Compare like with like before blaming the new part.** The streamed game ran at half the speed of the window beside it, because it was driving and the window stood still.
- **Leave it out and see.** Nobody guessed that shapes which never change cost a quarter of a fight's frame in the browser, or that the shadows of lamps cost nothing. Leaving one kind of drawing out while the game runs told both. See `tools/play/web/probe.js`.
- **The fastest build lacked people.** A speed batch left bystanders out of a practice yard that the player can look into, and every number was better for it. Only the pictures side by side showed it.
- **A removed file is not freed memory.** Taking a pack out of the browser's file system left its 363 MB standing until the browser tidied up. Giving the buffer itself away ends it at once.
- **Nothing on the screen for ten minutes was no hang.** On a Mac with a disk 97 % full the system's folder of shaders compiled for Godot was gone, probably cleared for space, and a large game spent 33 minutes of processor time making them again before its first picture. The next start took seconds. Look for `MTLCompilerService` before ending such a run, and start once to warm up before measuring.
- **What is loaded only while somebody holds it is loaded again and again.** Parked cars came near one by one, and each first of its kind was read anew because the last one had just gone. Keep one of each.

- **Another thread that asks the renderer waits for the next frame.** `Mesh.surface_get_arrays` in a worker cost a frame each time, and at the end of the game for ever. Keep the arrays beside the mesh. A test that never draws shows it.
- **Find the spikes, not the average.** Traffic took 17 ms a frame on average, and most of that was one search of half a second every now and then. Count how often a search over a whole town runs, and hold that number in a test.
- **A default may reserve for a crowd.** The first of 64 possible reflection probes took half a gigabyte on the card. Measure what the first one of anything costs.
- **What others may borrow needs a name.** The map that streets are paved by went from three channels to two, for half the memory. A place had read in the third where its water is, got nought everywhere, and a sheet lay over all its lakes without one error.
  Offer what a place may ask for by a name of its own, which fails aloud, and say of everything else that it is not to be lent.
- **A trial can fail for its own reason.** Four balls said that a reflection probe never reaches a clear coat. The probe could not see as far as the walls round it. Before believing a no, show that the trial can say yes: one ball of chrome was
  there, and it had mirrored nothing either.

## Tests and builds

- **A merge without conflicts can still join two things under one name.** Two branches each gave `streets/fleet.gd` a `_known`. Git put one declaration in and both uses, and every redraw forgot the drivers. After merging long branches list the names that each side added to the files both changed, and run the tests of those files before anything else.
- **Compare the triangles on both sides of a terrain join.** Two overlapping windows had exactly the same surveyed vertices. A square can be split on either diagonal, and far from the origin roundoff gave different answers. The gaps were beside the road and wheel tests missed them. Triangulate in a local frame with the same minute, nonlinear offset for each common grid point. Preserve the original coordinates in the mesh. Test the common faces and the unpaired outer edges in map space.
- **An interchange can cross itself.** At one place a wheel test read the road six metres below the bridge. Use the occupied height to choose among triangles at the same horizontal point. Cut the terrain for the lower road even when the nearest centreline belongs to the bridge.

- **Jolt counts every triangle in `intersect_shape`.** A car asked for 64 shapes around it, got 64 triangles of its own hull and drove past people as if nobody stood there. A street does the same to a blast. `Blow.around()` puts aside what fills the list and asks again.
- **A test that says OK may have looked at nothing.** The range's `--break` with a grenade had ended in a script error for days and passed. Print what was seen, and count it.
- **Godot leaves with 0 after a script error.** Look for `ERROR:` in the output and for a line that says it passed. `tools/play/check.py` does.
- **A game that hangs while it closes** may wait for work that nobody drew yet: see `addons/anka_world/threads.gd`. `gdb -p PID -batch -ex "thread apply all bt"` said so in a second.
- **An awaited test that breaks hangs.** Always bound the time.
- **Test in a copy with its own user folder.** Or a test writes over a real trip.
- **A trimmed copy hides needs.** A test passed by hand on the full game and failed in the runner, which left out the scenery.
- **Black pictures pass by eye in a folder of fifteen.** Let `verify_views.py` refuse flat, equal and mismatched ones.
- **Old caches come back.** An older scenery cache drew the browser's car inside the new one. Let a build refuse what it cannot use, and write
  the hash of the recipe into the result.
- **Test the packaged app.** Data that the export filter leaves out works in every other run.
- **Two settings make a Mac picture sharp,** one in the project and one in the preset. With either missing the app is stretched, and the editor does not show it.
- **Let dice build the test worlds.** Walking and measuring passed every test their author thought of, and two reviews still found nine and
  seven faults each. Random rooms, steps, cracks and doors, off the grid and at odd frame rates, found more in a minute.
- **A second opinion must not share the assumption.** The checker for furniture also let people in within a metre of the entrance, so it
  agreed that they could come through the wall. Write the check from what is true, not from how the code does it.
- **Never judge from the nearest cell alone.** Rounded to a grid, a point on the floor can lie in the wall, across a crack or a step higher.
  Look at the cells around it and test the way there.
- **Check a thing against the world, not against itself.** All house walls faced inwards, and pictures still looked like a town. A test compared their winding with their
  own normals, which were wrong as well. The one that holds asks whether there is a house behind the wall and a street in front.
- **Run a crowd for half an hour, with nobody allowed to vanish.** Traffic that passed for 150 seconds locked a whole town after eleven minutes.
- **A fault can hide another one.** Cars that vanished in plain sight kept a town flowing. Once they stayed, it locked. After a repair, run the long checks again.
- **Set it once and look again.** Each trial drew the light every frame, as games do. A place with a fixed hour set it once, and its shade was black: the sky had been
  read before its table was drawn.
- **Switch things off one by one.** Brown walls in the rain were blamed on the land's colour for a day. Grey cards in an empty world, and taking away one light after another, found a
  fixed fill of sunlight that stayed when the sun went.
- **Read what is left behind at exit.** Each car in traffic left two lamps in memory that it never used. Only the list of leaked objects showed it.
- **A tool that empties its output folder will one day get the wrong one.** Remove only what the tool itself has made, and know that from a mark in
  the file. Going by the name alone still deleted somebody else's `town.json`.
- **A path may be clear and the car on it not.** A line went round every house, and the body of the car cut the corner through one. Sweep the
  body, not its middle.
- **Test the ends.** Trips to a point 10 m into a street always arrived. Trips to the end of one never did, and called for rescue again and again.
- **Build the second town mirrored.** The same quarter turned, on a slope and with traffic on the left finds what one tidy grid hides.
- **Read what is drawn, not what should be.** A test of steering worked out the right angle by itself and compared it with itself. It passed with the steering taken out.
- **Take each optional thing away.** "Leave out what a car lacks" stood in the manual before anybody had left something out. A reviewer did, and four cuts broke the car.
- **A file of numbers says what they mean, somewhere.** A height model may hold feet, tenths, or keep its holes in a second file. The first version of a reader took all of them for
  metres, on a model where that happened to be true. Read unit, scale, offset and mask, and refuse a unit that you do not know.
- **A failed comparison can take the computer down.** A test compared two maps of 763,000 bytes with a function that writes out the difference. They matched for weeks. When one
  changed it took 11 GB, in each of four parts running side by side, and the machine restarted. Ask large data only whether it is equal, and stop side by side runs when memory is low.
- **A test that cannot fail.** `good = false` inside a lambda changes the lambda's own copy, so two tests of a place printed OK over their own FAIL lines for days. Hold the result in an array, and break each new test once on purpose.
- **Showing one line of a log hides the rest.** Two tests printed errors into a file of which only the line with PASS was shown. Look for errors in all of it.
- **What cannot be read must not be written over.** A save lost one entry, the game stopped halfway through reading it, and twelve seconds later saved over the rest. Fill in what
  is missing, keep what is not understood, and put away what is damaged.
- **An exception for walking off made a question about standing blind.** Whoever is too near a wall may step away from it, so a test of one point, which goes nowhere, always
  passed. People got out of the car into walls and into other cars.
- **Ask again after the wait.** Between the key and the dark screen the driver had got out, and the car was set down on them.
- **A tolerance is only as wide as what comes after it.** A car on its way round another could end 50 cm beside the lane, and the rule for waiting left 42. It stopped beside the car that it wanted to pass.
- **A step in the data is a step under somebody's foot.** One centimetre between two sources of the same ground made people stumble as they got out of the car.
- **Skipped starts are failures.** 126 runs of 150 were reported as all of them, until impossible starts were counted too.
- **Break the check, not only the code.** A test said that every credit was held, and passed with a false maker in it. Ask of each promise which false thing it would let through.
- **Let a handler call back.** Rounds were counted right through thousands of random runs, and doubled as soon as a game pulled the trigger from one of the gun's own signals.
- **Ask the thing to meet what it is aimed at.** A pole swing with good numbers passed beside its target, and through anybody who stood near.

- **What fills a gap must not show.** The dark block that stands in for a missing cabin came 4 cm through the doors of one car of five, which looked like a car with black doors.
- **Paint shows a dent of a third of a millimetre.** Thinning at 0.8 mm was invisible on every other surface.
- **Look at a thing from every distance that it is seen from.** At three metres the paint of a car was perfect. At eight its lighter copy let scraps of the inner panel through as black specks.
- **Glass in one mesh is drawn in the order of its triangles.** From outside, the far windows of an empty car were drawn over the near ones and looked like shards. They are left out.
- **Large triangles smear.** Shade is stored at corners. A door of two triangles spreads the dark of its gap over the whole panel, and a pane whose corners are hidden counts as hidden.
- **A video that says nothing about its order is held back.** H.264 without `max_num_reorder_frames` makes a browser keep five pictures, a sixth of a second. The low delay setting of the
  encoder writes it down.
- **Look at the whole screen, not only at the place.** A line down the middle of the picture was the credits, one letter wide, beside a key sheet that thought it was open. Every test read
  words and sizes and passed. The first picture with the interface on showed it.

- **A guess that fits clear air is wrong in haze.** The sky of Hanoi was deep blue with an aerosol depth of 0.45, and the number was in use all along. One term stood for all light that is scattered twice, tinted
  blue. An afternoon of counting photons in 60 lines of Python showed what was missing. Hold a model against a slow and simple one that cannot be wrong in the same way.
- **Two parts, one air.** The sky knew the haze, the distance had a fog of its own from another file, and both looked right alone.
- **Hide it and count.** Level ground cost two thirds of all draws, because it came in 64 m pieces of five finishes each and threw shadows on itself. Nobody had asked which part of the picture costs what.
- **Thinning ends in shards.** With one error for all, chrome strips and grilles grew into triangles across the doors. Leave out what nobody sees, hold paint tighter than the rest, and look at the far copy
  from as near as it is ever drawn, beside the whole one.
- **Never pack a scene on another thread while the main one waits for it.** Godot asks the main thread for something, and both wait for ever. Read there, pack here.

- **Solve the camera, and a photograph becomes a survey.** Nine corners of towers in one drone picture gave the storeys, bays, tree spacing and roof colours of a whole quarter in an afternoon. Until then all of it was guessed, and the villas had the wrong colour.
- **A corner on the map may not be the corner you see.** One tower would not fit at all until it was drawn from above: what looked like its corner was the next wing's. When a fit is bad by one mark, draw the plan before you touch the solver.
- **Try many starts, and forbid a camera under the ground.** A plan with its towers hanging down fits as well as one with them standing up, seen from the other side.
- **Fold the storeys onto one another.** The median of twenty-four storeys has no curtains, washing or trees left, and its period is known to a centimetre.
- **Level ground gets twice the light of a wall under a grey sky.** Pavers judged by a white wall came out nearly white.
- **A lamp has one brightness, daylight another.** Office lights set for the night shone as white panes at noon. Whatever glows needs to know how bright it is outside.
- **Light the ground alone, and trees stay black.** Pools under far lamps cost nothing and looked right from the air. From a car the crowns beside them were holes in the picture until one small map of lamplight reached leaves and walls too.
- **One broken pixel lights the whole lens.** With glow switched on, a kerb seen edge-on a street away became a white ball over the lake. It was put down to a leaf, and the next picture, at another size, seemed to prove it. Hide things one by one, and measure the same pixel at the same size before calling it mended.
- **A shader may read the wrong name and say nothing.** Godot takes a uniform for a local or parameter of the same name, also from an included file. With another type it does not compile. With the same type it draws with
  the wrong number. `tests/shader_names.py` looks for such names.
- **Types are for threads as well.** A test crashed once in some fifty runs, in a function that only reads. Where Godot 4.7.2 does not know the types in `a - b` it notes how to do it the first time the line runs, in the script all threads share,
  and a second thread that comes in that moment calls an address that is not there yet. Three thousand functions of one untyped line, each called by eight threads, failed in 2 of 6 runs, and in none of 6 with types. In whatever `add_group_task` runs,
  give a type to all that comes out of a Dictionary, an Array or a call on a plain Object. The crash report of macOS named the place: `otool` shows a call through an empty register. It is [godotengine/godot#124010](https://github.com/godotengine/godot/issues/124010), and a fix is under way there.
- **Without a screen, threads may not make meshes.** Godot's stand-in renderer loses count of them, and a test fails once in ten runs. Make the arrays on other threads and the mesh on the first.
- **Work on other threads may not run in a node's own method.** Godot refuses to free an object while one of its methods runs elsewhere, and what it lent may be gone. Hand a static function copies and things that are counted.
- **A bridge is two places on one spot.** Whatever asks by x and z alone gets the wrong one: getting out of a car, its handle, railings, other cars. Pass the height, and test each on the deck and below it.
- **Two points a centimetre apart have no direction.** Bends measured from neighbour to neighbour slowed a whole highway to 25 km/h, and nobody saw it as an error. Measure over metres, and look at the speeds.
- **An invented place has to obey what real places obey.** A test road that leaned with its hill was not found, rightly: roads are cut level.
- **Packed arrays are shared, not copied.** In GDScript `var mine := other.y` and a write to `mine[0]` changes both. A ground lost its valleys when the town wrote its roads into "its own" copy. `duplicate()` before the first write.
- **A mesh asked for its arrays asks the graphics card.** On another thread that waits for the first one, and if the first one waits for the thread, the game stands still for ever, and only with a screen. Keep the arrays from before
  they became a mesh, and wait with `Threads.finish()`.
- **A safe wait beside the unsafe one is not enough.** `Threads.finish()` was there and one script of ten used it. The others were harmless until somebody moved one more line to the other thread, and the whole suite passed, for without a screen
  nobody has to answer. Make the safe way the only one and let a test read the scripts for the other. And look into a render that was ended for doing nothing: it had happened once before and was put down to a full machine.
- **Forward+ can wait for ever for a shader that is not in the cache.** The game stands still with an idle processor. Godot has one worker for each core, all four waited for the same new shader, and compiling it needed a free one. A changed blank line in a
  shader was enough, and with a warm cache it never happens. `worker_pool/max_threads=16` under `[threading]` in `project.godot` cured it. More cores make it rarer, not impossible.
- **Two that touch need one answer between them.** Hills gave way to each of two neighbours, one cell short of its edge as usual, and stood up as a wall exactly on the line between them. Ask about all of them together.
- **Look only as far as one looks.** A car slowed down for a tight turn a kilometre ahead, since the first turn on its way was counted before the distance was. It crept there at 9 km/h, and every other test drove past no such turn.
- **A test that saves finds what the last one saved.** A measurement began where an earlier run had ended. Give each run a folder of its own and take it away.
- **Tests that know numbers find nothing.** After the road was widened a dozen tests failed on coordinates, and between them three told of real faults: a charger that no longer knew its car, a car that thought itself stuck while its
  driver was getting in, a stop too close to the end of the road. Write tests in terms of the kerb and the lane, and only the real ones are left.
- **A place measured anew has old trips in it.** After a road was widened a saved player stood inside a fuel pump, and a saved car had its door against a parked one. The test of old trips had passed, for it saved them with the new
  game. Keep real files that the last release wrote, write into each save which layout it belongs to, and move everybody the way the things around them were moved.
- A page tested with stand-ins for the browser passed every check, and the first real export showed that it never wrote down its start times: inside the start a second `boot` hid the first. Export a game with one box, open it in a real browser as a desktop and as an emulated phone, and read the state back, before calling a page done.

## Sources

- **A height raster is not a height.** Google's 2.5D buildings gave every tower of a Hanoi quarter 97 m, with 25 or with 38 floors, a glass tower of 186 m only 60, and halls of 21 m 33.
  Low houses come out right on average and wrong one by one. `tools/streets/raster.py` prints the comparison: read it before one number is used.
- **Compare like with like.** That raster first seemed to need a factor of 1.5, fitted on storeys. The buildings with known storeys were lecture halls, whose storeys are half as high again.
  A thousand houses with published storeys gave another factor, and heights in metres gave none. Fit on two unlike groups before believing a factor.
- **A map of houses is years old.** Along one beach road several houses were gone and seven stood on no map. The laser knows: an outline without height is gone, a height without outline is new.
- **What stands high lies beside itself on the map.** The outlines of a light station on a rock were 5 to 7 m off, all the same way, since whoever drew them had a picture taken at an angle. The laser saw no roof
  where the map had the house, and it was nearly written off as hidden by trees. Move the outline before giving up on the survey.
- **A bare slope fits a shed roof to three centimetres.** How well a shape fits says nothing about whether anything stands there. A house under trees had got its roof from the hillside between them, 9 cm off, which looked better than any real one beside it. Ask first what the survey itself calls soil, and how much of the outline stands over it.
- **A measure of a whole house condemns it for one tree.** An inn 50 m long was thrown out for a redwood over its end. Judge what is left when the tree is gone.
- **Look at what was seen beside what was made, the worst first.** Four roofs began under the ground and ten new houses were trees. All tests had passed, and one sheet of pictures showed both in a minute.
- **Cleaning once may uncover more to clean.** Half a palm stood on a roof because the other half, higher still, was cut off after it had been judged. Repeat until nothing changes.
- **A pattern that is fine on the ground is a flaw on a wall.** Shade sampled in a small pattern looks soft underfoot. Read for a wall it became dark streaks two metres high, and was first taken for dirt, then for the house's own
  shadow. Average over exactly one repeat of the pattern.
- **Registers of houses are registers of people.** Footprints came with addresses and tax data in the same file. Take ring and id in the request itself, so that the rest never reaches the disk. Here it had, and a note said it had not.
- **A map carries the names of those who drew it.** Ask for it without them (`out;`, not `out meta;`), before it goes into a public repository.
- **What a survey sees is not always what it says.** It called a bridge a row of tall trees and a cliff a forest. Look at the tallest things first.
- **A bird 80 m up is a tree to a laser.** One echo on a bare ridge became a redwood that could be seen for miles. `growth.py` drops columns that no tree could be.
- **What no instrument has seen is still a decision.** Neither laser nor photograph sees the floor of a wood, so for months it was the grey of the open ground beside it, and the most beautiful stretch of the road looked unfinished.
  Say that it is a guess, take from others who counted what grows there, and put it there.
- **A scan with one dark spot is a grid.** The spot marched up the hill in rows as soon as nothing covered it. Look at a new ground bare, from a walker's height, along a slope.
- **What lies past the edge of a map is a decision.** A texture repeats its last value there, and a rock at the edge became five kilometres without sea. Say what is beyond, and look at a survey that ends in the worst place.
- **A rule of towns is wrong in the open.** "All that touches a pavement is as high as it" holds for a block. In the country everything touches.
- **What is let go is still held by somebody.** A rig kept every material it had ever lit, and a ride stood in a town that was gone. Hold loosely, and test the jump to a far place, not only the drive to the next.
- **A failure must have an end.** A stretch that could not be read left a road into nothing. Break one file on purpose in a test, and decide what the player sees.
- **The map's bridge is longer than the bridge.** People draw it from sign to sign, and the ground beside its ends was dug away. Take the length from an inventory or a survey.
- **Public books know every plain bridge.** Year, spans, widths, down to 6 metres long. Measure by hand only the ones that people come to see.
- **The map's road is beside the road.** Up to 8 m in the hills. Lay it over the photograph before anything stands beside it.
- **Follow the paint, not the edge.** From above a verge looks like asphalt, and a road found by its edges lay 2 m off for a kilometre without looking wrong. Its yellow line is one thing only. Pull the road straight beside a ruler: then it shows.
- **What is seen ends somewhere.** Past the last place where a line was seen, its correction went on for 300 m as if it had been. Let it fade, and test with a picture that ends too soon.
- **Test at both ends.** Sampling every four metres looked right along a kilometre and missed the corner in the last three, where a junction comes.
- **A photograph from the air counts cars.** Where they stand, which way they lie, how many drive. Read them off before you invent any.
- **Local beats beautiful.** A sky from elsewhere is fine as light. A building from elsewhere is wrong at a glance.
- **Expiring addresses.** Dated map snapshots vanish. Keep the original bytes and their hash.
- **The map gives the plan, not the sizes.** Of 464 streets in five towns ten had a width, and in Saigon 8 of 149 houses had a height. Count the guesses and replace the ones in view.
- **Cut the map at the box.** It hands out whole streets, and one ran for kilometres past the edge.
- **Terms decide first.** The most detailed free cars forbade passing them on, or were another model year.
- **A free licence can be a mistake.** A model may be offered as open by somebody who does not own it. Parts named after another car or a game, or an interior of another make, leave open where it came from. Take one whose origin is clear.
  Leave it, however good it looks.
- **Published sizes find the maker's slips.** Of five shared car models none had the right height and width at once. One was too low by a tenth.
- **A car, and most things, can be built from pictures and published sizes.** Cameras first, then lines, then surfaces. See `tools/vehicles/README.md`.
- **A free licence is only as good as who gave it.** A model with a clean label carried the file names of a well known game. Read the names inside every file, and what cannot be
  proved is not used.
- **Marks hide.** Makers' names sat on hand stops, magazine floors, grips and in normal maps alone, and one was smeared and not gone. Draw every side near, in light that does not burn out.
- **A test script that does not compile can still print OK.** Godot went on with what it had, no check ran, and the last line said all is well. Look for `ERROR:` in the output before the word OK.
- **Right numbers can play flat.** Bullets, kick and drop were within a percent, and a sniper shot felt like a click. What was missing lay between: the wait, the wander, the eye that loses the picture, and something to see where it
  lands. Film the whole act from the player's eye, not the parts.
- **Let the player see the hit.** A bolt that works itself after the shot takes the eye away just when the bullet arrives. It is worked when the button is let go.
- **Play it wrong.** The range passed every shot it was told to fire. By hand a gun put away while firing went on by itself, and a late click threw out a live round. Feed a test the keys and the mouse, too early, too late and in the
  middle of something else.
- **Hands can be read from photographs.** Millions of public-domain pictures have captions to search, and a free finder gives 21 points of a hand. One picture is wrong by some ten degrees a joint and may make up hidden fingers. Look
  at each, throw out the bad ones and take the middle of many. That beat closing a fist by eye.
- **If no real hand holds it like that, the thing is wrong.** Three weapons would not sit in the hand. A crossbow had wings where the hand goes and a minigun a hoop from a film. Real pictures showed it at once.
- **`TriangleMesh` drops small triangles.** In metres most of a gun's are too small for it and rays go through. Give it centimetres.
- **A headless `MultiMesh` keeps nothing.** A test that reads its places back proves nothing. Test the numbers before they are written.
- **Weigh again after something gave way.** A wall on its last two bricks stood, because the load was looked at once. And when each brick hung on one neighbour only, three shots brought all of it down. Load goes over every joint
  that leads to the ground, and is looked at until nothing gives.
- **Ask what makes a check fail.** "Every gun breaks things" passed for a stun gun that hit nothing, because crates cracked while they settled. A check looks at what was aimed at, and first that it was whole.
- **Run a test with threads forty times.** One run in twelve failed. A thread was inside a function of the thing that was being freed. What runs beside the game is static and gets all it needs handed over.
- **Test sizes far apart.** Joints were measured on shapes shrunk by two in a hundred. At 0.6 m nobody could tell, at 1 m nothing held together.
- **Many shapes on one body: change them out of the world.** Taking 580 bricks from a standing wall cost 61 ms, for the engine made the body anew after each. With the body out of its space meanwhile it cost 3.
- **Look at the fixes too.** Pushes were capped one by one. Once all blows of a frame came together, a shotgun threw shards at 84 m/s. The second look found it, the tests did not.
- **No error is not a pass.** A test of the tests looked for `ERROR:` and called a crash "missed". Ask for the OK line and for no error.
- **Count, do not remember.** A note said six long cracks and four short ones. Unrolled about the hole the photograph had five and five. Write the number down while looking, with the address beside it.
- **Outside of its own update a skeleton tells of the clip, not of the body.** `get_bone_global_pose` gave the pose before the physics, so checks of a fall looked at somebody standing. Take the pose in the signal `skeleton_updated`.
- **An addon has a convention for bones.** One took each bone's Y for the way of the limb. With bones that rest unturned the arms reached the wrong way in a fall, and it looked nearly right. Test with both kinds.
- **Measure what is drawn, not what is reckoned.** Nobody's limbs jumped, said the test, and it was right about the physics. On the screen people flashed up metres away for one frame each time they got up.
- **Test the second time.** The first fall was fine. After one get-up a clock that was never set back kept people on their feet for ever. Do everything twice, break it off in the middle, and do it beside a wall, on a slope and at a ledge.
- **Look for a place, do not push into one.** Moving a body until it no longer touches put people under the ground beside a bench and on top of tables. Test a handful of places for room and take the nearest, or wait.
- **People need a moment.** Feet that step the instant somebody is shoved look like a machine. A fifth of a second made it human.
- **Search a motion library by what goes wrong in life.** Falls, limps and get-ups were in the free recordings all along, under words nobody had looked for.
- **A width is a source too.** A highway got the width that a browser game had guessed, and kept it through two engines: 12.6 m instead of 25. Nobody asked, for each part of it looked right. Lay one photograph over the plan of
  anything that was taken over from earlier work, before more is built beside it.
- **Put a matt patch in the open before you repaint a wall.** White fronts were too dark under cloud. Their paint, their dirt and the picture's curve were all suspected in turn. Two patches of a known tone, one upright and one level, showed in one picture that it was the light.
- **Wait for a thread in one way only.** A second way, three lines long, stood the game still a few hours after the rule was written down, and every test without a screen was green. The rule is a test now.
- **A line says where, not how.** Seams within millimetres of the photographs say nothing about how the panel between them leans, and gloss shows direction and nothing else. Measure that too, from what it mirrors, in more than one
  photograph: an edge that stays in its place is metal, one that moves is a mirrored roof. It gives sharp creases. It does not make another car of it.
- **A switch that says off may not be all of it.** A stream ran at half speed for a day with the engine's drawing loop switched off. Reading a picture back leaves work behind, and the engine draws everything to get it done. Timing
  the parts found nothing. A stack sample of the running game, `sample PID 5` on a Mac, showed the same call at two places in ten seconds.
- **A guess that suits one place is a mistake in the next.** Two to four storeys are right for a street in a town. Along a road through a wood it put blocks of flats beside the lodges, and nobody noticed, since the number was in no
  list of the place. Look at the tallest things of every new piece from the road, and ask of each number that nobody measured where it came from.
- **A thing that is stretched is stretched in all its parts.** A tree of twice its height has leaves of twice their length. When something looks like a toy, look at the size of its smallest part first.
- **Let the surest sign lead, not correct.** A road was first looked for by its asphalt and then moved under its yellow line. In the shade of trees the first search went 9 m into the verge, and the line was out of reach
  for the second. But first ask whose sign it is: beside a second road the only yellow line drew both roads onto itself. Ask the sharpest measure first and let the others fill in between. And measure the result again on the picture it came from: how far the finished road lies from the line that is still seen.
- **What stands for a thing from afar has to be made of the same things.** A tree in one picture let the sun through its trunk as through its leaves. One in ten kinds showed it: the first with a long bare trunk.
- **Beside each other only if all fit.** Three steps of a build at once wanted 12 GB on a computer with 8. Each needed a quarter of a minute alone, and together they had done nothing after four. Look at the memory of one
  before starting three, and let a picture stay in bytes until it is worked on.
- **Trace the light before you tune the shade.** Whether a corner is too dark cannot be told by looking when three things darken it at once. Eighteen spots in a yard of boxes and two hundred lines that follow rays gave a number for each setting, and showed that the famous one, contact shade, did next to nothing and the other did all.
- **Ask who never got it.** The map of the sky over the streets lay there for days, and ground and houses read it. Trees, tables and people did not, because nobody had bound them.
- **Asking again helps only if the wrong answer is forgotten.** A photograph that broke off was read again four times, each time out of the library's own memory. Test a repair of the network with a server that really breaks off.
- **Look at a thing while it happens, not only at how it ends.** A test asked whether a saved game had built the right place, and it had, after building two others first. Write down what is done in what order, and ask about that.
- **Read what a tool counts, and drive over what it built.** A town reported one road on another level, among ten other numbers. It was the bridge of the main road, and both lanes turned round before it. A tool should name what it leaves out, not
  count it, and a new stretch is looked at from the wheel, with every bridge from its side, before anything else is done with it.
- **Two that meet are measured alike.** A better way to find a road went into the newest stretch alone, and it met its neighbour, traced the old way, with a kink of 1.8 m. Mended there, the next line had one of 2.2. When a measure gets better, whatever touches
  the new piece is measured again, and one test goes over every line that there is, not only over the new one.
- **Look up what happened to the very thing.** A windscreen was about to crack in every crash, as in films. The report on the same car after the same crash says: windscreen, none; windows, none. It took ten minutes to find
  and gave the depth at six places, the way of the wheels and photographs from all sides as well.
- **A fault that everything sees means the test is broken.** 59 of 58 faults were seen, because the copy without a fault failed too. Run that one first, and count it apart.
- **A fix gets the same look as what it mends.** The second look at a review's fixes found a new hole in one: a fast car went straight through a wall that it met off its middle. The shallowest side of an overlap is the side it
  came through only as long as it moves slowly. Try each new rule for contact at 8 and at 40 m/s, in the middle and at the edge.
- **A sign means nothing where it was never tried.** To the infrared, green is what lives. In deep shadow bare rock is as green, since only the blue sky shines there. Before a rule decides over a million points, look at what it says of the ones it is for.
- **Do not let two effects share one job.** The dark under cars was made lighter because light found on the screen gave the rest, and that was measured from the side, by day. From behind, where a player sits, it gives nothing, by night it is off, and the cars floated. Whatever must be there is whole by itself. What comes on top may be too much.
- **Break the neighbour's wall too, in the test.** Houses fell, holes opened, and every test town had its houses standing alone. In a town with houses wall to wall the neighbour lost its side, a second hole at a corner shut the first, and on a hill no car got through at all. Whoever writes
  the test builds the town that the code was thought out for. Let somebody else build the next one.
- **Read what the map already says before inventing.** Three circles in an outline were three tanks, and `surface=concrete` stood on the bridges from the first day. Both were thrown away, and what was drawn in their place had been guessed. For each new kind
  of thing list all that its source says of it, and what of that nobody uses yet.
- **Let a thing end where it was seen to end.** Water left an edge as fast as a plain formula said, and landed a metre and a half beside the foot that a survey had, since the edge that is drawn is not quite the real one. What is known at both ends
  is solved for what lies between. An invented cliff in a test showed it, and not the picture, which looked right.
- **After new data, import before looking.** A forest floor still lay on a beach although the file was already free of it: the picture came out of the engine's store of the day before. One look at the numbers in the file shows which of the two is wrong.
- **Ask a test what it does not ask.** A curtain missed its foot by 80 centimetres in a test that passed: it looked at the height where the water lands and at the side, and never at how far. For each number that a tool is given, one line of the test holds it against what comes out.
- **Look at it from where nobody stands.** From the road the surf was fine for eight stretches of coast. From above it stood across the shore in even stripes, and a bridge that carried its road well enough stood on a dam. One look from the air for each new kind of thing, before the players find a way up there.
- **An optional tag that is missing says nothing.** A bridge without `layer` was still a bridge. Where a tool of others leans on a tag, give it what the rest of the entry already says, and test with an entry that has the least.
- **Two sources that differ tell which one is wrong.** The map had a bridge of 69 m and the inventory one of 80, and nobody compared them, so the road dived into the gorge at its end for three stretches. It showed when a second map of the same bridge gave it another height. Print both numbers where they meet, and look at the profile of a road and not only at the road.
- **What lies in pieces side by side is reckoned as one.** Nine maps each knew the right waves for themselves, and at every line between two a crest would have jumped by up to half a wave. A test that only asks whether both have a file does not see that. Hold the numbers of both sides against each other on the line itself, also where nobody owns the ground. Handing numbers on from one piece to the next looked like the cure and only moved the jump to where the test did not look: the first piece never learns from the second. Go round until nothing changes, and test that a thing cut up is the thing in one piece.
- **The builders drew it.** What a laser from the air cannot see below a deck stood in a public journal of 1939, with every span to the inch. Look for who built a thing and where they wrote of it before guessing from photographs, and lay the drawing over the survey: where both know a line, they check each other.
- **What is called a height is a difference.** A sheet of heights of plants had trees on a bare rock, because the ground it counted from was not ours. Ask of every such number from where it was measured, and hold it against the other half when that exists.
- **Try a new rule on the old places before it is one.** A rule that took 25,000 points of rock out of seven stretches took 360,000 out of three others, where the survey was of another year. The count alone gave it away. Print how much a cure changes, for every place that has it, and look at the one that is out of line.
- **A good library has a bad file.** Tracks shone like wet brick through eight stretches, and light, rain and colour were all looked at first. The scan's own roughness was nought in every pixel, as published. When a surface looks wrong, print the least, the mean and the greatest of each of its pictures before touching the light, and let the tool that fetches look once so that nobody else has to.

## Vehicle reflections

- **A silhouette cannot locate the top of a curved pane.** The VF 7 roof followed the side photograph while
  its centre dipped almost 36 mm below the glass to either side. Fit sections as well as outlines, identify
  estimates, then check the glass crown and the adjoining pillar seals on the reduced mesh.
- **Compare reflections before and after export.** The VF 7 bonnet developed bright specks despite less
  than a millimetre of height error in the central sample. A very thin triangle had been given a sideways
  normal during repair. Test the three original directions for agreement before trusting its face normal.
  On dark wheels check the direction of the sidewalls before adjusting the material or baking shade.
- **Look along a crease and across its inner slope.** Preserving the VF 7 bonnet ridges alone left
  a sharp change in the reflections where the ridges fade into the centre. Inspect both sides of
  the packed car and sample the inner slopes separately. The bend across the crest itself is intentional.
- **Charge for lighting only when its inputs change.** Paint packing can change while the geometry
  used by the ray tracer stays identical. Check the input arrays, plan, tracing code, executable and
  saved result. Include the outside shell when testing whether the cabin still gets the same light.
- **Record which part touched each measured contour.** A search strip for the VF 7 roof picked up
  the neighbouring aerial. Keep the full score for comparison, then test the fin and roof separately.
  Reject tangent planes when the interior pixel falls on the traced edge. A zero normal can make an
  arbitrarily bad surface look exact.
- **Check how often a reflection reverses.** Several independent adjustments to the VF 7 tail
  matched the outline yet made the panel look dented beside the lamp. Fit one continuous section
  and measure total change of reflected elevation on short, unbroken strips of the exported paint.

- **Measure both sides of a join.** The VF 7 had no hole above the windscreen yet the
  roof rose 24 mm in the next 15 mm. Follow the actual glass edge across the car, then check
  every sample between the glass and roof. A side outline and a single section both missed it.
- **Check the simplified centre under moving light.** Preserving only the bonnet ridges left
  visible facets where the surface was shallow. Inspect the packed normals under a moving
  stripe and compare with the fitted surface before spending triangles.
- **Use one source for glass transmission.** Changing the VF 7 window tint left two old
  sets of values in the cabin. Read each opening and the daylight bake from the finish
  used to draw the pane. Recheck the rain grid against the exported glass after every refit.

## VF 7 reflections · 28 December 2026

- **Check the light across a join.** The first rounded bonnet passed the height test.
  A painted strip tucked under the two sheets still turned a reflected ray by up to
  26° in a quarter millimetre. Keep its tucked positions and take shading directions
  from the common curved section. Inspect the transition obliquely from both sides.
- **Test the actual simplified doors.** Identical left and right source skins produced
  very different reflections. First follow the measured line above each handle, then
  check the broad panel below. Sparse fixed vertices still allowed long triangles
  through a highlight. Keep the sampled patches and recheck cost after lighting.

## On the road · 29 December 2026

- **Move the probe past the shop.** White flares at the corners of signs turned into black cars
  several frames later. Taking the cars out left the flares. Reading the lettering in isolation
  found a non-finite colour on Vulkan llvmpipe where both texture gradients disappeared at the
  clamp. One such sample spread through the street reflection. A limit on emission alone still
  failed. Keep linear mipmaps on the lettering atlas and try `tests/atlas_colours.gd` with a display.
  A constant coloured board has to stay that colour right into the corners.
  The empty seat and wheel in a traffic car also use a constant texture coordinate. Check both
  a furnished player cabin and a traffic copy with the same camera. Only the latter flared.
- **Roll the finished tyre all the way round.** Four poses missed flat spots. Take all referenced
  rubber vertices in the plane of rotation, about the axle from the sheet. On their convex hull,
  the nearest supporting line and furthest corner give the two limits. Keep any intentional loaded
  axle height separate. Then check the moving car on a bend. The two sides travel different distances.
- **Check the assembled variant.** Replacing one named wheel or lamp must leave its siblings in
  place. Use the game's merge rules before building the distance copies. Make and check a base
  before its variant, including when the build starts by asking for the variant alone.
- **Look back through the windscreen.** In a furnished cabin a traffic pose brought along a second
  wheel and two seats. Keep just the person there. Use the pose's hand position relative to the
  eyes and the cabin's steering pivot to align them. Check the view from the pavement, from the
  driver's seat and after parking. Occupancy and ignition can change independently.
- **Try every plate that can appear in play.** The alternate tall plate entered a tailgate by
  31 mm from the centre plane where the long one reached 6 mm. A coarse probe missed peaks between
  samples. Take extrema inside the plate rectangle. Check median depth independently so a fix cannot
  leave the plate floating.
- **Measure the ground twice.** A wheel with a correct rolling radius can still lose 46 mm at a
  distance change. Compare the lowest referenced tread vertex on each simplified wheel with the same
  tyre at rest. Keep the loaded suspension datum. A single translation of the car moves the other
  three wheels as well.
- **Sparse neighbourhoods need a real vote.** Two missing samples in a three-neighbour query
  can agree on the same sentinel index. A tyre acquired a headlamp finish that way. Use real
  neighbours only, fall back to the closest one on a tie and invalidate caches that recorded the
  old vote.

## Compare the visible edge

An entrance fitted to a photograph appeared too tall in a second photograph.
The check projected a mark below the head instead of the built soffit. Verify the
physical underside in the scene, carry the camera roll through capture and reserve
independent points for a second view. A good fit to the first elevation can hide
a depth error. Keep newer mapped buildings if an older photograph shows open sky.


- **Ask every wall for its face.** A thing made of thousands of triangles can hide one that is missing or inside out for years. Stand in it, beside it, under it and above it, look all around, and ask of the first thing on each line of sight whether it turns its face to you. It costs half a minute
  without a screen. Ask the order of its corners and not the normals that shade it, which are rounded over edges: that mistake cost an hour and a cure for nothing. And break the maker once on purpose, to see that the question is a real one.
- **Some walls are not a surface.** Stones a metre long, each of another colour, are things, and no picture that repeats looks like them. Lay them one by one, and let the scan be only the skin of each.
- **A map can be younger than the ground.** A road that was moved after a landslide lies on the map where it is now, and in the survey where it was. Both are right, for their day. Ask of each source from when it is, look for the old road beside the new one, whose height is measured, and say what was
  moved since instead of bending the road to an old hill.
- **Everything ends somewhere, also the background.** One sheet of hills did for the first eight places and ended below the ninth, where fog, sea and near slopes hid the edge from every picture that was looked at. What is made once for a whole world needs a number for how far it goes, and a tool that adds the
  next before one gets there. A list kept by hand is the place where it will be forgotten.
- **Two points in one place are a question for everybody.** Which of them stays cannot be decided by one road looking at itself: the other road that joins there has to get the same answer. Whenever one thing is dropped for another, ask who else holds on to it.
- **A frame that fits one half.** A house was measured in squares along its walls, and where it bent the other half became a staircase. Nothing was wrong with the points, the outline or the numbers for how far it was off, which looked good. Count the parts: when a thing needs far more of them than a person
  would draw, it is looked at from the wrong side.
- **Take out what belonged to what you take out.** With the invented houses went their walls, but bushes from their balconies hung in the air, a fence stood before every shop, and palms lost their crowns or their trunks because one of the two reached into a new wall. Whatever goes, ask what stood on it, before it and half in it, and walk
  past all of it once.
- **A road tells how bright a tree is.** Trees took their green from an aerial photograph and shone like lamps; brought to the green of photographs of leaves they shone yellow. Both were read off pictures that somebody had stretched to please. In the same picture lay four kilometres of asphalt, whose brightness is known, and deep shadows, which show nothing
  but air. Between those two every crown had its true tone, half of what had been believed. Before tuning a colour by eye, look for something in the picture whose colour is known.
- **A rim is not a tree.** To find trees in a hedge, where none is the highest, the search was told to look also beside the tops. In a real town that looked right, and an invented tree alone on a lawn grew two more on its own edge. Test a rule that finds more on the thing of which there is only one, broad and narrow, and on a row that is perfectly level.
- **A tile has to see as far as its answer reaches.** Heights were measured a square at a time with six metres of overlap, while the ground below a wood is carried on over twenty-five and smoothed over eight more. Two trees side by side at a seam came out six metres apart in height. Add up how far each step looks, and compare two tiles with one that holds both: they must
  agree to the last bit.
- **When a picture comes back black, look at the machine first.** Frames timed out as soon as trees were in, and did so without them too: the computer was out of memory. Take away what you suspect, and measure again, before mending it.
- **A corner can bring more than it has.** Now and then a hill of bushes lit up green for one moment. With several samples a pixel, a leaf that covers a sliver of one is asked in the middle, where it is not, and what its corners hold is carried on a hundred times beyond them: depth in the plant, shade and colour, each times the
  other. Clamp in `fragment()` whatever a corner brings that has a range. It had been in the game for weeks. A still picture is a poor witness of what happens once a second: watch from one spot (`lab/flashes.gd`). To find the material, stop the clock and hide one after the other.
- **Ask the picture whether the numbers agree with it.** Lamps were to burn behind the windows that a shader draws lit, by the same dice in the script. The same formula gave another answer in one window of ten: a hash multiplies its last bits by thousands, and a compiler takes two factors together that the source keeps apart. Reading the code said that both
  were equal. A camera that looks at every window once, and asks "bright or dark?", takes seconds and found it, and later that some homes threw nearly three times what they showed. Do that wherever a script and a shader decide the same thing, or decide it once and hand it over.
- **A window by night is brighter than its picture.** Light worked out from what the pane shows was right by the book and hardly to be seen on the pavement: the picture shows a lit shop some ten times as bright as the road, and really it is a hundred. What is drawn darker to spare the eye must not light its surroundings darker as well.
- **What repeats gives a road away, not what is coarse.** The scan of asphalt was sharp to the millimetre and had one crack in it, which lay across the lane every 1.9 metres for four kilometres. A picture of the real road at 7 cm a pixel, over a scan in which nothing stands out, looks better than a finer scan alone. Choose scans in which
  the eye finds nothing to recognise.
- **Disasters are photographed better than ordinary days.** The best free picture of a Californian highway was taken after a fire, ten times finer than the yearly survey. It shows people's misfortune too. Take from it what the road is like, and leave the rest where it is.
- **Look at each kind of weather after changing any surface.** In rain the trees beyond a hundred metres stood black in white mist. Their shader brought its own air, which nobody had turned on, and a shader that writes `FOG` at all gets none of the scene's. In sunshine they had only looked a little dark, and that was taken for
  a matter of colour.
- **Whoever draws a thing also says how high it is.** A yard and a kerb both knew the ground at a way in. One had stopped drawing it and still answered first, so people walked five centimetres above what they saw. Ask the one that is drawn, and test feet against the triangles on the screen, not against a second table.
- **Test the ends.** A kerb was checked at every metre but for its last eight, because the numbers there "are different". A car on it jumped ten centimetres exactly there. Leave nothing out of a test for being awkward: go across it.
- **What moves in a world leaves somebody standing.** When entrances went to where they really are, a saved car stood in what had become a wall. After moving anything one can stand in, load a trip that stopped there.
- **Follow what is long, do not collect it.** Walls and hedges were read as cells and joined afterwards, and came out as crumbs, cut wherever a height changed. Walking along the street and asking at each half metre what stands beside it gives one wall and one hedge.
- **A clipped hedge is a roof to a laser.** Flat, dense and sharp at its rim. Only a photograph with infrared tells them apart, and only the laser tells a hedge from a lawn. Take both.
- **Lay what was read over the photograph, a hundred metres to a row.** Seven such pictures showed every mistake in a minute that no count had shown: rims of trees, parked cars, a garage that no map has.
- **What was seen beats what was made up.** An invented garage opened onto a real hedge seven metres before it. Whenever something measured is added, ask what invented things it stands in the way of.
- **A browser is another renderer, not a slower one.** Our pictures came out dark because it takes colours as finished, not because it is weak. Lay the same views of both beside each other first, then look for speed.
- **Freezes and slowness are different faults.** Malibu ran at 30 frames a second and still stood still for ten seconds at dusk, because a shader is made when it is first needed. Let the game show all it has once, by day, night and in the rain, write down what it asked for, and make that while the files travel. A dense screen asks for others: go round twice.
- **Find out what a frame waits for before changing what it draws.** A quarter of the time went to a question to the graphics card that nobody needed, and to looking 170 times a frame for files that were not there.
- **Safari waits a tenth of a second for each shader that comes too late, Chrome hardly at all.** The same page that passed in Chrome stood still for up to six seconds there. The list of shaders must be complete, down to what only the mirrors draw, and in the order in which a drive needs them. After that the longest pause was 0.2 s.
- **While something is still coming, the world must stand still.** A curtain only hides. Behind it a car drove on and saved its trip.
- **Set the density of the screen in the test.** Linux says 1, a Mac 2, many phones 3. Panels that did not ask were right on every build machine and half as large on the player's.
  The test has to reckon the point itself: one that asks the function under test agrees with whatever that answers.
- **Look at the pictures after the measurements pass.** 16,000 checks were green while the keys of a talk ran off the smallest window, because the talk was only tried with fingers.
- **Test at the player's window size.** At 1280 by 720 all was well. On a Retina screen the game filled two thirds of the page.
- **Listen as well.** The browser build was silent, and nothing had complained.
- **Look at a whole drive, from outside too.** Every number was good while trees lay across the road and all far cars were white. Six standing views had shown neither, and the owner saw both within minutes. A picture every five seconds, side by side on one sheet, shows it at a glance.
- **Drive toward the sun.** Every test drive had the sun behind it. The first player who drove toward it saw rings on the road within minutes. Go round each place at eight in the morning and at five, both ways.
- **Compare at the player's pixels.** A dense screen takes another way through the renderer. All pictures at 1280 by 720 were right while a Retina screen had a flat grey sky.
- **Prove a cause by making it worse.** More bias did not help against the rings, and less than none made them go. That told in one picture that the road lies upside down, after two good guesses had been wrong.
- **What comes back at the same place is in the data.** Two drives with the fault at the same three points of the road ruled out chance, memory and the browser, and led to one number of each tree.
- **Press every key in the browser too.** The guide behind "?" had never opened there, and no test in the app could know. A test that plays a trip in Chrome found it within a minute.
- **A click has more than one maker.** "A clicking noise while driving" was three faults at once: sound that broke off with every late picture, the seam of each loop, and cracks in the field recordings that came round every eleven seconds. Mending the first alone would have left nine clicks a minute. Record what leaves for the loudspeakers, count, mend, and count again.
- **Ease the picture, not the car.** A wheel that turned too jerkily was mended by easing the key before it reached the car, which already eases it in its rack. The hands looked right and the car answered 250 ms late instead of 80. Smooth what is drawn after the physics, never what goes into it, and measure how long a key takes to half and to nine tenths of the turn.
- **What is on the glass is half of the picture.** Of two versions of one place the older looked better to its player, though its houses were boxes: it had a map, a speedometer, a card with a photograph
  and one hand in its type, and the newer had lines of white text. Put the panels in before you judge the scenery, and judge both in one picture.
- **A box as round as it is wide has a seam.** A `StyleBoxFlat` whose corners meet draws a line down the middle. Draw a circle.
- **Try it in a fresh checkout.** Fonts worked on the machine that made them, since the editor had imported them there long ago. Nothing else had. What an engine ships should load as it lies there.
- **Weigh a panel by hiding it.** Two runs one after another said that new panels cost nothing, then that they cost half, since other work shared the machine. One run in which a key hides and shows them every five seconds said it at once:
  33 ms a frame without, 50 with. A drawing on the glass is cheap when it lies still: move it, and do not draw it anew.
- **A saving is measured where it hurts.** Shaders kept in store cost a gigabyte, and a drive of half a minute in the morning used none of them. Without them the game had once stood still for ten seconds at dusk. Before you take something away that seems unused, find out who asked for it, and test there.
- **Never pack a sky for the graphics card.** A block of 4 by 4 points has four shades between two colours. On sand, bark, cloth and faces nobody sees it. The edge of a cloud, which is nothing but shades, came out in shreds, and a comparison by numbers over large fields passed it. Look at full size.
- **A survey may take a hall for ground.** The bare ground of a town at 2 m had some large flat roofs in it, five metres over the yard beside them, and only a table of heights across that yard showed it. In a town the smoother model at 10 m was the better one. Lay two models over each other before you believe either.
- **Solve the camera of a picture before measuring in it.** Sizes read off a photograph by eye were 10 to 25 cm out. Six corners of a window, a door and a ceiling give the place and the lens of the camera, and then the model can be laid over the picture and looked at from exactly there. What is wrong shows as a doubled edge.
- **Let cloth fall, do not shape it.** A duvet drawn as a rounded box with ripples looked like plastic at every setting. The same duvet dropped on its bed in a simulation of six seconds hangs in folds that nobody would think of. Give it all it can touch: without the frame of the bed it hung between mattress and boards.
- **A test that waits for a picture must be able to give up.** One wrong word on the command line left a window open that held the only graphics card of four people for six minutes. Any script that opens a window ends by itself.
- **Small leaves on large cards are large leaves.** Trees 40 m off looked like maples with leaves of a metre, though the picture on each card had two hundred fine ones: from there a card is one blot. Halve the card and double their number before you touch the picture.
- **Bins and a downspout make a house.** A bungalow of the right shape and light still passed for a model until it had a gutter with its pipe, an electric meter, a vent under the ridge, three bins and shrubs along its wall. It took an hour, and more than any finer plaster did.
- **Shade is warm where walls stand close.** With the sky as its only light a shaded yard turns violet. A quarter of the light there has come back from sunlit ground and walls.
- **Parse before you queue.** A misspelt line cost two minutes of waiting for the shared graphics card. `--headless --check-only --script FILE` says it in a second and needs no window.
- **Read the picture, then give up the pixel.** `discard` before `texture()` leaves the neighbours of that pixel without a step, and a browser then reads the smallest copy, which is half there everywhere. Trees that traded places wore rectangles of dots. One set of nodes hidden at a time, and the size of the strip in metres, told which pane it was.
- **Count the triangles of what repeats.** A café's furniture came to 186,000 triangles and 17 MB, and three things made two thirds of it: tiles, pickets and boards, each a box with edges rounded by 3 mm. Round what a hand touches and a camera comes close to. What stands in rows by the hundred is a plain box.
- **Look at every shader of many instances in the Compatibility renderer.** A car drawn by `MultiMesh` got neither its custom channel nor its corners' colour there, and was black. Texture coordinates arrive. Nobody had looked, because the lab ran Forward+.
- **The Compatibility renderer tones each lamp alone.** It draws the sun, then every further lamp in a pass of its own, tones each and adds them up. A lamp that stands in for bounced light, shining on a white wall the sun already lights, pushes it past white, and boards and joints are gone. Give such lamps four tenths there, or keep them off what the sun reaches. Asking the viewport for light brighter than white (`use_hdr_2d`) changes nothing.
- **Look at the pictures of every run, also when its checks are green.** Two faults of one night passed 24 checks: a whole café without its room, because a warm-up left a camera's layers switched off, and twelve kilometres of coast in plain grey, because a shader with sixteen pictures does not compile in a browser. A check that a thing is there does not say that it is drawn. Let the test fail on what the browser's console says of shaders, too.
- **The sky of Godot's own Compatibility renderer lacks the last curve to the screen on a Mac.** A sky shader that writes `vec3(0.1, 0.2, 0.4)` comes out as just those numbers, not as 0.35, 0.49, 0.67 (4.7.2, also with one line of shader and no place at all), so the sky is deep blue and a haze in front of it a pale band. Nothing in a place is wrong then. Compare skies in Forward+ or in the browser.
- **Judge the browser's light in the browser.** Desktop Compatibility burns out whatever is pale in the sun; the page does not, because `tools/play/web/renderer.js` adds sun and sky before it tones them. A café had its paint darkened by a quarter against a fault that only its desktop pictures had, and stood grey in the page. And the mending was nearly written a second time: before you mend the renderer, read the head of `renderer.js`, which lists what is mended.
- **A room's light that is baked lets no sun in.** A real sun over a thin roof leaked onto the floor of a closed room wherever the shadow's two steps were coarse. `interior/furnished.gd` with baked light draws by its pages alone: no sun, no leak, the same in both renderers. What the tool gives white without its drawn pictures (timber, stone) takes its tone and a scanned grain through `tint` and `picture` of the baked material.
- **A builder names roles, not slots.** `s.box("boards", ...)` in a new archetype fails with a bare `KeyError`: a slot is the name a plan uses, and the drawing takes the role behind it (`"joinery.white"`). A colour that no role has yet is a new role in `finishes.py`.
- **Along a front counts from the left of whoever looks at it.** A house plan measured from its west wall and a front that looks north run opposite ways. The first hotel had its door where the window belonged until its plan was mirrored (`u = width - x`) at the one place that hands it to `terrace.build`.
- **A flat ground says nothing about a room upstairs.** Floors were rectangles "of which the first counts", so the guest room over the lobby put feet on the lobby's ceiling or under its own floor. `low` and `high` on floors and blocks keep storeys apart; a host asks `Ground.STOREYS` before it hands over an upper storey.
- **Hold the street against the survey, not against the eye.** Bumps in a street looked like a wrong trace of its kerbs. The heights along its line, read as a gradient every 4 m, said it in a minute: 6, 3, 8, 6 %. They came from a bank beside it on a coarse grid. The laser's own ground points, one raster of 280 kB, then put street, hill and houses at one height.
- **Blotches on a wall at night may be the light, not the wall.** A lobby's walls looked like camouflage after dark and its stairs wore bands. The baked page held a fire a thousand times brighter than the walls, which kept codes 1 to 14 of 255, and night multiplied them by four. Read the page's scale before touching a texture: a scale of 25 beside one of 0.14 says it. `tools/interior` now hands the bake's `knee` on.
- **A front needs to be told where its ledges are.** Weathering drawn by noise sits anywhere and reads as dirt on a lens. Rain marks belong under sills and cornices and splash at the foot: the mesh knows both distances when it is built and costs two numbers a point to say so.
- **A badge survives every repaint.** Two of six shared cars carry their maker's emblem as geometry of the body, under no name of its own, and a whole model twelve metres from the camera shows it. Look at each shared model from a metre before a place uses it near a pavement; leave it out until its recipe drops the part.
- **Hold the street against the survey, not against the eye.** Bumps in a street looked like a wrong trace of its kerbs. The heights along its line, read as a gradient every 4 m, said it in a minute: 6, 3, 8, 6 %. They came from a bank beside it on a coarse grid. The laser's own ground points, one raster of 280 kB, then put street, hill and houses at one height.
- **A shader counts from the world's zero.** Plants around a house looked flat for a day, each crown with shelves in it. They were their own pictures from afar, because the eye was told in the house's frame. Whatever goes into a uniform and is compared with `MODEL_MATRIX` is a place in the world. A place is tried away from zero, and turned.
- **A tree is not stretched, it is chosen.** Stretched from slender to broad, a crown lies in plates and its leaves are as long as an arm. Two shapes of each kind, and each tree takes the nearer one, mended it at no cost in the frame.
- **A city knows its trees.** Many publish kind, place and height class of every street tree. The laser has crown and height but no kind, the photograph a colour: together nothing about a street tree is guessed but its boughs.
- **Along a front counts from the left of whoever looks at it.** A house plan measured from its west wall and a front that looks north run opposite ways. The first hotel had its door where the window belonged until its plan was mirrored (`u = width - x`) at the one place that hands it to `terrace.build`.
- **A flat ground says nothing about a room upstairs.** Floors were rectangles "of which the first counts", so the guest room over the lobby put feet on the lobby's ceiling or under its own floor. `low` and `high` on floors and blocks keep storeys apart; a host asks `Ground.STOREYS` before it hands over an upper storey.

- **What is thinner than a dot of the screen must be drawn a dot wide and fainter.** A hanger of 7 cm at a kilometre, a truss bar at two: as triangles of their true size they are a row of sparks that changes with every step. A strand turned to the eye, never under a dot and a half wide, with its true share of the dot as its opacity, is the same grey line in every frame (`streets/strand.gdshader`). The same holds for a boxed bar that is right from 50 m: seen from 1.5 km it flickers, so it has a strand twin that takes over. Two pictures a step apart, subtracted, show what would flicker; a single picture never does.
- **A file that the game reads by itself must not end in a name Godot imports.** `bridge.glb` was a scene after the export and unreadable as bytes in the browser, while the desktop read it happily. `bridge.glb.bin`, as the arch bridge's pieces are named, travels as it is.
- **Let a car drive itself past everything that is hard.** 200 parked cars, 100 poles and 2,700 trunks beside 3.5 km of streets looked right in every picture. A car that drove there and back by itself, asked at each step whether it touched a wall, named the four that stood in a lane, in three seconds and without a window.
- **Play every step of every stop by a test, in order and out of order, and from saves.** Checking markers alone misses steps whose conditions never hold or that nag after work was already done; keep steps and lessons in data without place or key names so the game answers plain words and the engine stays reusable across unrelated domains.
- **A page patched by hand must go through every step of the build.** To save minutes, changed shaders were laid straight into an unpacked browser build. `display/simple_files.gd` turns every shader there for the simple renderer, and these went in unturned. Walls came out dark and too colourful, and the styles were made paler to hide it. Turning them the same way, checked by comparing the untouched shaders with the released ones byte for byte, also showed a picture of colours read inside a macro, in a file that does not declare it: nothing turns such a line.

## A city on foot · 30 December 2026

- **Play the whole route a day late.** Markers passed while 22 of 119 steps failed on the first walk, some through mistakes in the test. Let the host perform the action. Outside opening hours check the person, path and marker together. Start again from an older save with missing fields.
- **A call proves little about its result.** A kick broke only when a drawn trail asked for a missing bone. Check the limb, the frames and the sound at the listener. Watch a fight at ten pictures per second to see blocked sightlines and prompts that flicker. Give each key one meaning in combat.
- **Pose from contact points.** A recorded seat fitted one mount. Solve from saddle, stirrups and reins for every size. Write a scene in the local frame of its place and draw every shot in the final geometry. Test sightlines along the camera path as well as at its ends.
- **Give each system its own dice.** Adding a random draw for scenery changed a distant encounter. Pass a separately seeded generator to each system, including losses during sleep.
- **One decision feeds both the warning and the action.** Score visible signs at the observer's actual distance. Drive the meter and reaction from that result. Distinguish a remembered outfit from a live hunt. Change clothes, hide until the timer expires, get seen again and test capture separately.
- **One owner ends a scene.** A periodic check brought a departed actor back between departure and the mission noticing. Commit the outcome before the next scan. Remove dismissed actors from groups and active lists together so a later change of mind cannot re-enlist them.
- **Reconcile the merge against each side.** Four settings vanished from one data file without a conflict. Compare keys and values after merging and replay the route that consumes them.
- **Index extent, then test distance.** A map can see a building whose centre is off the map. Register every covered cell, include negative coordinates, deduplicate and test the closest point. Keep a reusable hit buffer. A nearby point may still be upstairs or behind a door.
- **Navigation proposes a route. Physics decides contact.** Raising decks without raising the navigation bake left pursuers on the wrong floor. Check for stairs before treating a terrace as an isolated roof. Sweep moving bodies, including following mounts, instead of moving straight to a waypoint. For reach, test an unsnapped spot within arm's length on each side of a real wall. In a batched collider accept only the hit shape that belongs to the intended prop.
- **Wake stationary actors too.** The camera can turn while an actor stands still. A twelve-frame recheck bounded that delay in one crowd. Refresh facing on a new path, held poses on action changes and detail from the active camera. Let distant falls finish and keep exposure checks live during pursuit.
- **Cut shadow cost separately from lamp coverage.** A smaller light pool darkened shops. Keep the visible reach and compare night frames as well as daytime counters. Reduce shadow work and distant geometry separately. Keep the collision and moving doors when swapping static shells.
- **Measure teardown twice.** In a combined M2 Metal run at 1280×720 and half internal scale, medium video memory went from 1,910 to 1,495 MiB. After releasing the scene and waiting 20 frames, the two exits went from 1,403 and 1,430 to 543 and 561 MiB. Release cached meshes, material references, face arrays and unused shapes. Rebuilding got slower. Peak process memory barely changed, GPU timing was unavailable and both builds logged a shutdown shader leak. These are whole-scene observations on unified memory.
- **On Metal, making is free and giving back waits.** A uniform set, a texture that was bound in one, or the last hold on a font: whatever frees a texture makes that picture wait until the card has finished, 30 to 45 ms on an M2 at 30 pictures a second, be it one or a hundred. A local variable that went out of scope did it here. Hang empty pictures early and change only numbers later, keep what was used, and give it back at a cut. To find it, print where the time of each slow picture went (own steps, the engine's frame, the drawing) and delay one suspect by some pictures: the peak moves with the guilty one.
- **Every size of a font is a texture.** Ninety names, each in the size that fits it, took 430 MB in letters, of which nobody saw anything because they were given back after a second. Four sizes and a scale look the same.
- **Count retained sound bytes at entry and in use.** A packed bank held 26.44 MiB before lazy loading, then zero at entry and 6.25 MiB in a busy street. Check the identity of a live loop while evicting an idle effect and compare bytes after reload. A stopped player can still own its stream. Let the mixer drain before inspecting leaks. Bank savings alone predict neither whole-scene startup nor peak memory.
- **A small fragment loop can silence a depth pass on Chrome ANGLE / NVIDIA OpenGL ES.** `for (int i = 0; i < 2; i++)` in `fronts/front.gdshaderinc` (`anka_bills`) linked cleanly in Godot's Compatibility depth-only and shadow variants on Chrome 159 (`--use-angle=gl-egl`, GeForce GTX 1650) and then emitted zero vertices with no GL error, leaving near walls out of the depth buffer and shadow map while desktop `llvmpipe` and Vulkan ANGLE drew them. Unrolling the two iterations into two helper calls fixed all views without changing the math.
- **Browser `user://` writes are lost on close or reload without a synchronous mirror and serialized `IDBFS` flush.** Godot 4.7.2's single-threaded Web export writes saves only into MEMFS; `GodotFS.sync()` runs asynchronously later and drops any concurrent call (`Already syncing!`), losing up to 100% of `pagehide` saves and resurrecting deletes. Patching `GodotFS.sync()` to queue one follow-up flush (`window.atumSyncFS`) and mirroring verified `ATUMKEEP` bytes and deletion tombstones synchronously to `localStorage` can recover an interrupted write on the next visit if the mirror accepted it. Keep the previous mirror when quota runs out. The packer’s promise tells us whether the flush completed. A transaction in another database does not.
- **A covered window is not drawn, and says nothing.** On macOS, with the window behind another or the display asleep, the game runs on and a picture of a viewport is black or an older one. 126 pictures looked finished by their number and were not. Call `RenderingServer.force_draw(false)` before taking one, and let the tool compare it with the empty place.
- **Right ends do not make a right line.** Live reins met bit and hand to 0.000 mm and ran through the neck between. Test what lies between two contacts against the thing it must go round, skinned as it stands, and look at it.
