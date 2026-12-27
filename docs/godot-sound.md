# Sound in the native game

Everything but the music is a recording of the real thing or its nearest free
relative. Before 0.4 the sea, wind, tyres, motor, horn and indicator were
filtered noise and sine waves, and doors, steps, wipers, passing cars and
food made no sound at all.

## Where it comes from

`godot/sound/recipe.json` names 51 CC0 recordings from FSD50K with their
address, SHA-256, maker, the seconds used and how each is treated.
`godot/sound/sounds.bin` and `sounds.json` are the packed result, 7.4 MB, and
are committed so a build needs no network. To change a sound, edit the recipe
and pack again:

```sh
GODOT=/path/to/godot python3 ../atum-world/tools/sound_bank.py \
  godot/sound/recipe.json <folder for the recordings> godot/sound
```

The wind was recorded in a canyon. Until 24 December 2026 it came from a living
room's window, whose whistle and chirp came back every five seconds. Look at a
spectrogram of the whole mix after changing a loop: `AudioEffectRecord` on the
master bus, 20 seconds.

The build stops when the pack does not match the recipe or when `DATA.md`
does not credit a recording. Freesound and similar sites refuse automated
downloads, so do not script them. FSD50K is published for reuse.

Loops and breakers carry `"mend": true`: cracks in a recording, a pebble or a bad sample, give way to the sound beside them, or the same crack comes back every eleven seconds.

## Clicking, December 2026

The owner heard clicks while driving in the browser. `godot/tests/browser/try.mjs` with `TAPE=` records what leaves for the loudspeakers, and Atum World's `tools/play/clicks.py` counts in it. 34 seconds of the old page had 28 holes and 43 clicks, 33 seconds of the new one none until its last sample. The causes were sound that broke off with each late picture, the seams of the loops, and cracks in the surf's and the tyres' recordings. The last two were in the full game as well. Atum World #89 has the tools.

## Who plays what

| File | Plays |
| --- | --- |
| `pacific_sound.gd` | Sea, wind, rain, crickets, and the car's road, wind, motor and horn |
| `foley.gd` | Steps, doors, wipers, window, food and drink, shop, studio door, camera, gulls, passing cars |
| `music.gd` | The two music tracks |
| Atum World `audio/` | The bank, beds, short sounds, passing cars, outdoor bus and step detection |

`foley.gd` watches the trip and changes nothing in it. A door is heard because
its angle moved and a step because the drawn shoe landed. `game.used` says
what E was used on.

Levels are in dB(A), the number a sound meter would show at the ear.
Published measurements set most of them: about 67 in the car at 70 mph,
68 for a car passing at 50 km/h 7.5 m away, growing 9 dB for each doubling of
speed. The surf's level by distance, small sounds and the losses through
glass (24 dB shut) and walls (13 dB) are estimates.

Each breaker is one recorded wave, started early enough to be loudest as the
drawn swell breaks. A passing car's recording starts so that its loudest
moment meets the car's nearest one.

## Checks

`godot/tests/sound.gd` counts steps against strides, slams against doors,
wipes against blade strokes and waves against the swell, and requires real
traffic to be loudest when it is nearest. `shelter.gd` checks roofs and glass.

Nobody has yet compared this mix with Malibu by ear. The choice of
recordings rests on their descriptions, spectrograms and levels.

## Known gaps

- Other people's steps and voices are silent.
- Walls do not echo and buildings do not block the sea or the road.
- The electric window's sound is short because the drawn window takes 0.6 s,
  where a real one takes about 3.
- The motor is a pool pump's motor, raised in pitch with speed.
