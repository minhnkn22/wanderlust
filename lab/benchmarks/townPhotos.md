# Town street photographs

These six photographs complement the [coast and highway references](highwayPhotos.md). All are separate works for visual comparison in the [gallery](README.md). The game loads no photographs from this collection while driving. Preserve the creator, source and licence with each image.

## Camera positions and scope

Coordinates are camera tags (P1259) from the linked Wikimedia Commons file descriptions. For each tag, call [footpoint](../sightlines.mjs) with [registeredRoute()](../registeredRoute.mjs) and the latitude and longitude. Station is distance along the registered road from Santa Monica to the closest point. Offset is distance from that point to the camera. Tags may have been placed by hand. A location match does not establish the camera lens, height or viewing direction.

| Photograph | Latitude, longitude | Station | Offset | Comparison |
| --- | --- | ---: | ---: | --- |
| [oxnardTransit](photos/oxnardTransit.webp) | 34.199586, -119.176708 | 73942 m | 59 m | The camera is east of the boulevard. Compare material colours, palm height and the crossing. The station building is a local reference only. |
| [lompocCorner](photos/lompocCorner.webp) | 34.638902, -120.458012 | 220813 m | 20 m | Looking north across West Ocean toward the northwest corner. The green canopy turns the corner, with a dentil cornice and recessed panels above it. Check the arcing signal arm against the building. |
| [lompocRow](photos/lompocRow.webp) | 34.638902, -120.458012 | 220813 m | 20 m | The same camera tag as the corner view. The west arm continues straight as the northbound highway turns right. Compare frontage widths, canopy depths and the exposed concrete median. |
| [guadalupeRoyal](photos/guadalupeRoyal.webp) | Untagged | — | — | Local facade reference. Compare the blue trim, marquee projection, parapets and street lamp. The photograph predates later changes and has no camera tag. |
| [pismoCypress](photos/pismoCypress.webp) | 35.138619, -120.640703 | 295744 m | 111 m | A nearby street on the seaward side of Dolliver. Compare street wall height, parking and palms. The pavement and lane count apply to Cypress. |
| [cruzMission](photos/cruzMission.webp) | 36.977068, -122.031058 | 599620 m | 69 m | The 300 block, just off the main route. Compare historic siding, trim, stairs and roof overhang. This is a different block from the boulevard camera. |

The photographs of Lompoc share a 21 July 2010 EXIF capture minute and the same Panoramio coordinates. The corner image shows the Lilley Building and Sue’s Place signs. The [OpenFreeMap](https://openfreemap.org/) zoom 14 tile 2709/6509 used by the street survey places Sue’s Place north of West Ocean Avenue and west of North H Street. The same adjacent storefront is visible in both frames. This supports the inferred directions above. The existing [2009 view](photos/lompocStreet.webp) faces the other way. None of these photographs verifies present-day shop names, lane paint or signal timing.

## Credits

For the Santa Cruz image we use the Creative Commons option of the dual licence. Each WebP retains the terms linked in its row. All are whole-frame resizes. We used no additional retouching.

| Local image | Photographer | Licence | Original file |
| --- | --- | --- | --- |
| [oxnardTransit](photos/oxnardTransit.webp) | Fettlemap | [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/) | [Oxnard Transit Center portal.jpg](https://commons.wikimedia.org/wiki/File:Oxnard_Transit_Center_portal.jpg) |
| [lompocCorner](photos/lompocCorner.webp) | Thomas Camargo | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) | [Lompoc CA - panoramio - Thomas Camargo (4).jpg](https://commons.wikimedia.org/wiki/File:Lompoc_CA_-_panoramio_-_Thomas_Camargo_%284%29.jpg) |
| [lompocRow](photos/lompocRow.webp) | Thomas Camargo | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) | [Lompoc CA - panoramio - Thomas Camargo (3).jpg](https://commons.wikimedia.org/wiki/File:Lompoc_CA_-_panoramio_-_Thomas_Camargo_%283%29.jpg) |
| [guadalupeRoyal](photos/guadalupeRoyal.webp) | PunkToad | [CC BY 2.0](https://creativecommons.org/licenses/by/2.0/) | [Royal Theater (Guadalupe CA).jpg](https://commons.wikimedia.org/wiki/File:Royal_Theater_%28Guadalupe_CA%29.jpg) |
| [pismoCypress](photos/pismoCypress.webp) | Tony Webster | [CC BY 2.0](https://creativecommons.org/licenses/by/2.0/) | [Pedicab (Bicycle Pedal Cab) in Pismo Beach, California (32853350638).jpg](https://commons.wikimedia.org/wiki/File:Pedicab_%28Bicycle_Pedal_Cab%29_in_Pismo_Beach%2C_California_%2832853350638%29.jpg) |
| [cruzMission](photos/cruzMission.webp) | Eugene Zelenko | [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/) | [USA-Santa Cruz-303-305-307 Mission Street.jpg](https://commons.wikimedia.org/wiki/File:USA-Santa_Cruz-303-305-307_Mission_Street.jpg) |

## Reproduction

Download each 1,280 px thumbnail below. Check the input hash, then run this conversion in the gallery directory with the corresponding name. The metadata is recorded separately in [photos.json](photos.json).

```sh
convert input.jpg -auto-orient -resize '1200x980>' -strip -quality 89 photos/name.webp
```

| Thumbnail | Bytes | SHA-256 |
| --- | ---: | --- |
| [oxnardTransit](https://thumb.wikimedia.org/wikipedia/commons/thumb/d/de/Oxnard_Transit_Center_portal.jpg/1280px-Oxnard_Transit_Center_portal.jpg) | 319,883 | `a93d3ca1af1014f51873ce9c0aa2a666021222bf08c0d626b030ec107de4f8f6` |
| [lompocCorner](https://thumb.wikimedia.org/wikipedia/commons/thumb/6/6d/Lompoc_CA_-_panoramio_-_Thomas_Camargo_%284%29.jpg/1280px-Lompoc_CA_-_panoramio_-_Thomas_Camargo_%284%29.jpg) | 309,815 | `8a718e9febf61148cf98b8f862b25b9c3a1205feebbb2010cbdc4909b47561f5` |
| [lompocRow](https://thumb.wikimedia.org/wikipedia/commons/thumb/5/56/Lompoc_CA_-_panoramio_-_Thomas_Camargo_%283%29.jpg/1280px-Lompoc_CA_-_panoramio_-_Thomas_Camargo_%283%29.jpg) | 265,650 | `05a4df3bd2ed051e0bfd6f1ba9feafa1e81a8258e181202ee5ee072df65f25f7` |
| [guadalupeRoyal](https://thumb.wikimedia.org/wikipedia/commons/thumb/f/fc/Royal_Theater_%28Guadalupe_CA%29.jpg/1280px-Royal_Theater_%28Guadalupe_CA%29.jpg) | 264,165 | `51c5a1269a548f05e6ecbae6ab2aad3a84ec6f74f404c2e7b71b8b7c2a6af269` |
| [pismoCypress](https://thumb.wikimedia.org/wikipedia/commons/thumb/5/53/Pedicab_%28Bicycle_Pedal_Cab%29_in_Pismo_Beach%2C_California_%2832853350638%29.jpg/1280px-Pedicab_%28Bicycle_Pedal_Cab%29_in_Pismo_Beach%2C_California_%2832853350638%29.jpg) | 335,908 | `4f6945572fccf0c38fde5dfbd778623fe0f6d2c580841c6609065e2c92635dc1` |
| [cruzMission](https://thumb.wikimedia.org/wikipedia/commons/thumb/0/0b/USA-Santa_Cruz-303-305-307_Mission_Street.jpg/1280px-USA-Santa_Cruz-303-305-307_Mission_Street.jpg) | 273,280 | `2f3b84e92e0ef20c5eb852ffe026c06ed02cb132f8f1179f0f788082de4cfb2b` |

Use `sha256sum --check` on the following lines to verify the shipped files.

```text
3045e2aa3fb0e7439635b4566ddd40712811d4bf20d27239ad601cc316acd64c  photos/oxnardTransit.webp
55d6d67b31a58827bece55ea2f895e3a7d38a9b6f04e70446e292f26b950498f  photos/lompocCorner.webp
051cdaa48db9ba1b3e593f36855572bc085cae6de3c9a528bd57e123039c3cac  photos/lompocRow.webp
bf045473fd69e72248c3bea266e2f8a21f2efb6b2a39066f9e3b45f00819455a  photos/guadalupeRoyal.webp
03171fba420302fbaca956c667c5eac8dea142adc905aa1cd3d3be7a2e6a9f79  photos/pismoCypress.webp
10902b67f0f7cb1d983d98c2c72438ed61c90177d2b3d40a4aab95180224647e  photos/cruzMission.webp
```
