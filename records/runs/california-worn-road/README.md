# The worn road · 1 January 2027

The road looked flat, the towns between Ventura and Pismo were plain and repeated five buildings, and Big Sur ran near 30 frames a second. This release, `v-1a1729f4c787`, works on all three. Route, lanes, road heights and saves are the same as in the [Open Coast build](../california-open-coast/README.md). The engine is [Atum World #143](https://github.com/anka-ventures-labs/atum-world/pull/143).

![Malibu, Santa Barbara and Pismo Beach, the release before on the left and this one on the right](towns.jpg)

## Why the road looked flat

It always had a scan with its own relief. What it lacked was use: the surface was equally dull everywhere, the relief was lost over half of it, and nothing had ever been repaired. The Hanoi district that we compared it with has relief maps too, and on top of them wheel tracks, oil, cracks and worn paint.

Highway 1 now has two wheel tracks in each lane, worn smoother, so a low sun shines in them. There is a line of oil between them, sealed and open cracks, square repairs, dust at the edge and paint that has gone where tyres cross it. This is drawn by rule and is not a survey of the real pavement. It covers the 206 converted sections, the 17 detailed stretches of Big Sur and the drive below the Golden Gate Bridge.

![Esalen, Kirk Creek and Point Sur, before on the left and after on the right](big-sur.jpg)

## Towns

There are sixteen styles instead of five, with several tones each, tile and hipped roofs, arches, painted boards without names, and long blocks divided into shops. Trees and shrubs stand beside the houses. [What is measured and what is invented](../../../places/bixby/sources/through/README.md#how-a-town-looks). The wide empty strips between the highway and the first houses in Santa Barbara and Goleta are still there.

## Speed

Land in the distance is drawn coarser, by about a pixel, and the browser no longer draws all land and trees a second time for depth alone. The released build and this one were open in Chrome on the M2 Air and were measured in turns at the same place and hour, six turns each. The laptop was busy with other work throughout, so the differences say more than the single figures. Milliseconds are medians for a whole frame, including the wait for the graphics chip.

| Place | Before | After | Triangles before and after |
| --- | ---: | ---: | --- |
| Esalen | 28.7 | 22.1 | 12.4 and 3.0 million |
| Nepenthe | 28.7 | 22.3 | 11.9 and 3.6 million |
| Big Sur village | 41.8 | 32.4 | 8.9 and 3.5 million |
| Point Sur | 31.8 | 25.7 | 8.4 and 2.0 million |
| Kirk Creek | 21.5 | 15.4 | 9.4 and 2.2 million |
| Santa Barbara | 15.8 | 10.5 | 2.9 and 1.1 million |
| Golden Gate Bridge from Marine Drive | 14.9 | 12.7 | 9.1 and 5.6 million |

In Santa Barbara a car of the traffic stood in view in the old build only. An earlier pair with a car in both gave 14.6 and 10.9 ms. On its own the worn road cost 0.4 ms at Malibu, and nothing that could be told from the noise at Kirk Creek. Sixty frames a second need 16.7 ms, so most of Big Sur still falls short on this laptop.

## A fault in our own test pages

During this work the new walls looked brown, and the styles were made paler to make up for it. The test pages had been patched by hand and had skipped the step that converts shaders for the browser's simple renderer. The helper now runs the same conversion and compares the result: 140 shaders equal the released ones byte for byte, and the eight others are those we changed. The styles have their first tones back. Nothing of this had been released.

## Release checks

These ran on `v-1a1729f4c787` with Godot 4.7.2 and Chrome on the M2 Air.

- [Native](release-native.txt): all 49 cases passed in one run. It began shortly before the last correction to one shader and to the tones of the houses. Neither is read by these cases, which run without a picture.
- The car was placed at each metre of the southern and northern approaches in both directions and was clear everywhere. Roads and footprints did not change.
- [Browser](browser-journey.json): 202 assertions in six runs at two pixel densities, no browser errors.
- [Save](save-update.json): a trip saved on the release before, `v-a87880014391`, reopened at the same station, 11,999.377 m, and drove on.
- The packed scripts equal the repository, and the packed shaders equal the merged engine after its own conversion for the browser.
- The [timings](timings.txt) above are from this build.
- The offline package has 11,172 files with matching checksums, and its 11,113 streamed files match the tested build. Served from its installed folder, it passed the coast and story runs in Chrome: 66 assertions, no errors.

Nobody has driven the whole road at normal speed on this build. The last such drive was on the builds of the same day before it.
