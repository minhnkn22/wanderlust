# San Francisco · Pier 39

The [reference photo](https://commons.wikimedia.org/wiki/File:Pier_39_in_2021.jpg) looks toward the city. Compare the yellow gable, timber overpass, upper railings, lamps and flower tubs to [the main deck](./benchmarks/current/sfPier.webp). The comparison camera is lower. The game still has wider spacing, fewer visitors and a more uniform storefront rhythm. See [the field notes](../DATA.md#san-francisco-pier-39) for mapping and image credits.

The four captures below share the original district poses, times and weather. Both passes ran at 1280 × 720 with software WebGL and reported zero WebGL errors. Totals include the rest of the district and shadow passes. Triangle counts are submitted geometry, including instances. They measure work submitted, without predicting hardware frame rates.

| View | Original calls | New calls | Original triangles | New triangles |
|---|---:|---:|---:|---:|
| [Promenade](./benchmarks/current/sfPier.webp) | 125 | 244 | 377,198 | 785,699 |
| [Bakery](./benchmarks/current/sfOven.webp) | 97 | 204 | 323,973 | 936,254 |
| [Carousel](./benchmarks/current/sfCarousel.webp) | 57 | 114 | 229,319 | 476,529 |
| [K-Dock](./benchmarks/current/sfDocks.webp) | 134 | 149 | 394,688 | 701,692 |

The standalone HTML grew from 72,431,606 to 72,622,186 bytes, a 190,580 byte increase including notices. The production entry script is 62.94 MB before compression. The SF addition uses local game assets and requires no separate asset fetch.

The camera review exposed a post crossing the bakery menu and a blank side elevation by the carousel. Those were revised before the second capture. Colony instances are now bounded for camera culling, with a shorter display range on the lower setting. Follow up on the high cost of the bakery perspective and test laptop GPUs before expanding the number of pedestrians. The review covers the four specified views only.
