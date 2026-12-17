# Highway photograph sources

These eight references extend the [pier, bridge and street collection](photoNotes.md). The [catalogue](photos.json) contains the display captions, credits, licences and original file pages. Each image was checked visually. A camera position near the game route does not establish a matching lens, elevation or direction. Dates matter when comparing vegetation, road markings and structures.

## Locations

GPS coordinates come from camera tags (P1259) on Wikimedia Commons. Stations use the closest point on the registered road in the game, measured from Santa Monica. Offset is the approximate horizontal distance from that point to the tagged camera. For each tagged photo, call [`footpoint`](../sightlines.mjs) with [`registeredRoute()`](../registeredRoute.mjs) and `[latitude, longitude]`. The three untagged photographs show regional landscape features.

| Photograph | Latitude, longitude | Station | Offset | How to compare |
| --- | --- | ---: | ---: | --- |
| [oxnardRows](photos/oxnardRows.webp) | 34.182631, -119.156744 | 70959 m | 756 m | Use the rows to check bed width, exposed soil and the rhythm of the trees. The field lies well off the highway. |
| [ynezOaks](photos/ynezOaks.webp) | Untagged | — | — | North-facing slopes. Use the ratio of oak patches to golden pasture on the inland grade. This is a regional reference. |
| [lompocStreet](photos/lompocStreet.webp) | 34.638857, -120.457945 | 220813 m | 20 m | The sign confirms Ocean Avenue. Inspect the low median, branching signal arms and dense shade on the far side. A northbound game view approaches from the opposite side. |
| [rockyBridge](photos/rockyBridge.webp) | 36.37983, -121.9021 | 504947 m | 7 m | A close view of the span from its north end. Inspect the crossbeams between the two ribs. The game camera is farther from the road. This crossing is distinct from Bixby Creek. |
| [garrapata](photos/garrapata.webp) | Untagged | — | — | A view from the trail looking down toward the sea. Use this for rock tones, coastal plants and surf. The specific road bend is unverified. |
| [mossFields](photos/mossFields.webp) | Untagged | — | — | A local landscape reference for the Monterey Bay farms. The photographer did not identify the field or the crop. |
| [cruzRoad](photos/cruzRoad.webp) | 36.977817, -122.031892 | 599542 m | 10 m | The camera is above the carriageway. Compare the low divider, lane width, roadside vegetation and utility lines. |
| [davenport](photos/davenport.webp) | 37.00879, -122.193288 | 616576 m | 148 m | The photographer looks across San Vicente Beach from the seaward side of the highway. Check the flat bluff top, cliff colour and shoreline. The rock is a local landmark. |

## Credits

Keep the linked file page, credit and licence with each published photograph. The images are independent works. The CC BY-SA photographs retain their stated licences, including for adaptations. For multi-licensed works we use the CC BY-SA option. The photographer of the Santa Ynez image released it into the public domain on the linked page.

| Local image | Photographer | Terms | File and source |
| --- | --- | --- | --- |
| [oxnardRows](photos/oxnardRows.webp) | Chris English | [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/) | [Oxnard, CA, Strawberry Fields, 2012 - panoramio.jpg](https://commons.wikimedia.org/wiki/File:Oxnard%2C_CA%2C_Strawberry_Fields%2C_2012_-_panoramio.jpg) |
| [ynezOaks](photos/ynezOaks.webp) | Clyde frogg | [Public domain](https://creativecommons.org/publicdomain/mark/1.0/) | [North Slope Santa Ynez Mtns.jpg](https://commons.wikimedia.org/wiki/File:North_Slope_Santa_Ynez_Mtns.jpg) |
| [lompocStreet](photos/lompocStreet.webp) | Mona Eshaiker | [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/) | [Downtown Lompoc 2009.jpg](https://commons.wikimedia.org/wiki/File:Downtown_Lompoc_2009.jpg) |
| [rockyBridge](photos/rockyBridge.webp) | David Baron | [CC BY-SA 2.0](https://creativecommons.org/licenses/by-sa/2.0/) | [Rocky Creek Bridge (301057808).jpg](https://commons.wikimedia.org/wiki/File:Rocky_Creek_Bridge_%28301057808%29.jpg) |
| [garrapata](photos/garrapata.webp) | Joe Mabel | [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/) | [View from Garrapata Trail 02.jpg](https://commons.wikimedia.org/wiki/File:View_from_Garrapata_Trail_02.jpg) |
| [mossFields](photos/mossFields.webp) | FASTILY | [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/) | [FarmlandAtMossLanding3600ppx4.jpg](https://commons.wikimedia.org/wiki/File:FarmlandAtMossLanding3600ppx4.jpg) |
| [cruzRoad](photos/cruzRoad.webp) | Ponderosapine210 | [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/) | [California Highway 1 Santa Cruz.jpg](https://commons.wikimedia.org/wiki/File:California_Highway_1_Santa_Cruz.jpg) |
| [davenport](photos/davenport.webp) | Elaine with Grey Cats | [CC BY-SA 2.0](https://creativecommons.org/licenses/by-sa/2.0/) | [Shark Tooth Rock & Davenport Beach.jpg](https://commons.wikimedia.org/wiki/File:Shark_Tooth_Rock_%26_Davenport_Beach.jpg) |

## Reproduction

Each input is the 1,280 px thumbnail linked below. The WebP conversions retain the whole frame without tone or colour adjustments. Image metadata was removed and the credits stored separately. Check the packaged images by running `sha256sum --check` on the checksum lines from this directory.

```sh
convert input.jpg -auto-orient -resize '1200x980>' -strip -quality 89 photos/name.webp
```

<details>
<summary>Downloaded thumbnail sizes and SHA-256 checksums</summary>

| Thumbnail | Bytes | Input SHA-256 |
| --- | ---: | --- |
| [oxnardRows](https://thumb.wikimedia.org/wikipedia/commons/thumb/3/3b/Oxnard%2C_CA%2C_Strawberry_Fields%2C_2012_-_panoramio.jpg/1280px-Oxnard%2C_CA%2C_Strawberry_Fields%2C_2012_-_panoramio.jpg) | 340,801 | `e537ce038b4529955d7616454660876d9e344106f2b947a3ef63bea9a1550f5c` |
| [ynezOaks](https://thumb.wikimedia.org/wikipedia/commons/thumb/c/ca/North_Slope_Santa_Ynez_Mtns.jpg/1280px-North_Slope_Santa_Ynez_Mtns.jpg) | 121,990 | `0b5b3be40924f195a6b128043d186554cc81d3fe25ba4bd4c119ed3275f1b2d2` |
| [lompocStreet](https://thumb.wikimedia.org/wikipedia/commons/thumb/9/9b/Downtown_Lompoc_2009.jpg/1280px-Downtown_Lompoc_2009.jpg) | 318,061 | `5a9296841e62498043aa04e5b58afa9a5337e881214cbd2736acde1d8b1b20b3` |
| [rockyBridge](https://thumb.wikimedia.org/wikipedia/commons/thumb/a/aa/Rocky_Creek_Bridge_%28301057808%29.jpg/1280px-Rocky_Creek_Bridge_%28301057808%29.jpg) | 311,939 | `685abc7539d4eeb3cfac68484477d3647cede710aaa367ee67191393791b6cca` |
| [garrapata](https://thumb.wikimedia.org/wikipedia/commons/thumb/5/5e/View_from_Garrapata_Trail_02.jpg/1280px-View_from_Garrapata_Trail_02.jpg) | 341,245 | `4b90a561925874fe0f7a857f9d9109ae52f568b1f8f89642625778764f315bdf` |
| [mossFields](https://thumb.wikimedia.org/wikipedia/commons/thumb/d/d4/FarmlandAtMossLanding3600ppx4.jpg/1280px-FarmlandAtMossLanding3600ppx4.jpg) | 309,337 | `dffa03006ecd1305cc288841edeef97f25d5c8ca8178219d2fbdf575f033630e` |
| [cruzRoad](https://thumb.wikimedia.org/wikipedia/commons/thumb/4/4e/California_Highway_1_Santa_Cruz.jpg/1280px-California_Highway_1_Santa_Cruz.jpg) | 302,583 | `fea402ab8addc5511e410eb3fbf607620db35a6b5bd8e1cbff63147a53f60a8c` |
| [davenport](https://thumb.wikimedia.org/wikipedia/commons/thumb/1/1c/Shark_Tooth_Rock_%26_Davenport_Beach.jpg/1280px-Shark_Tooth_Rock_%26_Davenport_Beach.jpg) | 248,362 | `daed417d24adf31c612ccfd80a9978057589b38b450303aea0d146b7598b8429` |

</details>

Packaged WebPs

```text
cfafd1098a17650a5a462f20c5fe21521f600cb378e1f602e27edb9799813f84  photos/oxnardRows.webp
af069f8cb493de94db2267fa1c04b6766cdde3e63ac2c57edd9a0c9f4df6d490  photos/ynezOaks.webp
defed1318755208b8bfe6ce8bb25c6a6c8506fba60f4eb116f300a4c84f50861  photos/lompocStreet.webp
769ce308dfb45c9b96831ce865202c0d9e688b10c55f7f2d880ac0e45676f1e3  photos/rockyBridge.webp
866d866e4c7a316531ef09a464fa4b4be0a4e6205f4fa4c1abcec5a81b1db1af  photos/garrapata.webp
04d908a3a27b30368d861a53f8c0c296d03eecf886a88c5f0976b29c67f424a5  photos/mossFields.webp
4c968a733339492191f9bf96335f65af741c43e80e3a8df98937dd79025b124c  photos/cruzRoad.webp
b97ebbc5b34d813cfe5fce1f6ee2d27a2c6d827adf1c51c1360b369e007fa302  photos/davenport.webp
```
