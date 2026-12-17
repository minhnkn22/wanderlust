# Coastal review · ground photographs

Run `node lab/coastalReview.mjs` from the project root after creating dist. Open **coast.html** beside the built game. `coast.html?station=503824&heading=325.125` starts at a particular route metre with an explicit compass bearing. `coast.html?mile=313.125` starts at a fractional mile facing up the route. Use one location parameter at a time. Position links encode route metres and heading. Driving opens the game at a corresponding mile, subject to its endpoint margins. It does not reproduce the exact camera pose. Whole-mile assessments use the existing local storage key and JSON export.

The top ten pairs are game revision comparisons at fixed locations. On a direct link, the nearest of those ten is selected upstairs. Scroll to **On location** for the chosen station. Choose a local screenshot to compare it alongside available photographs in the browser. Changing position drops the local capture. The Compare here button also transfers one game frame directly between two browser tabs on this origin. The frame stays on your device and out of the review log. Google Earth and Street View are optional outbound links. The page packages no Google imagery and makes no requests to those sites on load. Neither link guarantees that a street panorama is available, recent or facing the requested direction.

## What the evidence means

I reviewed contact sheets of the 54 local guide pictures, five additional Commons pictures, and the game comparison frames. The page contains 34 selected guide images and five additions. Of these 39, **19 have published camera coordinates** and 20 have manually chosen road anchors with a place or area association. Each has an editorial display radius along the route. The corrected alignment places contextual pictures at 99 of 452 whole mileposts. The earlier registration counted 100. A photograph of a beach or a neighborhood can be geographically relevant without showing the actual road.

The mint dot is the reported camera location of the first displayed photograph if the position fits in the north-up crop. The photograph's direction is unknown unless described in its caption. Sources can be old or mistagged. The point of view for Mugu Rock on Commons was near central Malibu, far from the subject. That coordinate was discarded in favor of the Point Mugu route anchor. The El Matador view is restricted to the beach area, even though the Western Malibu chapter uses it for a broader section. The hotel and guest-room interiors have no matched photographs in this report.

The central crop uses the game's 16 m USGS color atlas. It covers 1.28 km rather than the former whole-mile contact sheet's 1.792 km, so fractional positions can move continuously without empty edges. The gold line follows the survey polyline. In-game smoothing, lane offsets, edited intersections and district coordinates can differ. Altitudes use linear interpolation of game heights at 25 m intervals. Labels refer to estimated locations on a simplified game alignment. A tag on or close to the line does not establish a camera match. Check the geographic tie independently in areas where earlier routing differs. A bearing is clockwise from true north.

## Visual comparisons and next checks

| Station, m | Evidence and specific follow-up |
| --- | --- |
| 44,112 | The western Malibu game view has a straight open shoulder and low brush. The Point Mugu road photo shows a steep angular cut well beyond this camera. Compare the cut at Point Mugu separately. No photo is assigned to 44,112 m. |
| 187,268 | DillyLynn's northbound Gaviota photograph shows a heavy arched portal, dark interior and split carriageway. Check approach geometry here before applying hill shading. A sky-exposed road in the same position cannot reproduce this view. |
| 200,705 | Santa Ynez's fixed game view has green rolling hills and a regular line of shrubs. The regional July image has dry golden grass, clumps of dark oaks and a shadowed ridge. Compare season and slope direction, then tune tree clustering. |
| 441,800 | The fixed Big Sur scene has an open sea horizon and broad smooth hill. The McWay and Gorda pictures belong to different stretches. This gap needs a view near Lucia. |
| 503,824 | In the side view of Bixby Creek, the rib and paired supports read clearly. The game canyon is pale and smooth. Diliff's image reveals irregular sharply broken rock, dark vegetation and a narrow surf edge. Match material contrast first. The opposing camera bearings prevent a pixel overlay. |
| 563,300 | The game shows an agricultural verge and repeated sheds. The older Moss Landing aerial shows harbor blocks, channels and industry farther south. Use it to check water and land uses around Moss Landing, not to infer a particular farm at the fixed camera. |
| 643,830 | The game has coastal pasture and utility poles. Pescadero Marsh is farther north. Its water and flower patches are useful there and excluded here. |
| 724,200 | The game frame has uniform modern frontage with intermittent trees. The Palace of Fine Arts photo is a district detail. A matching pavement and façade reference for the actual approach remains outstanding. |

These assessments compare composition and visible differences. They do not prefill the player's review scores. The most valuable next captures are matched street headings, times and fields of view around the missing road segments.

## Sources and reproduction

`lab/sightlines.mjs` stores the new original URLs, SHA-256 values, credit and license in `originals`. For each new source below, download the original JPEG, verify the checksum and transcode to the same basename in `lab/sightlines` with `convert input.jpg -auto-orient -resize '960x750>' -strip -quality 85 output.webp`. The 5 derived WebPs take 604 kB together. Each retains its listed terms. Existing guide WebPs use the credits and notices in `src/builder/pacificPhotos.json` and DATA.md. Commons P1259 camera positions are structured data under CC0, rounded to six decimal places for the lab. Recheck each original description before adding a new picture. Provide an explicit editorial road anchor if a camera tag is absent or suspect.

| New picture on Wikimedia Commons | Credit | Terms |
| --- | --- | --- |
| [Santa Ynez Mountains, north slope](https://commons.wikimedia.org/wiki/File:North_Slope_Santa_Ynez_Mtns.jpg) | Clyde frogg | Public domain |
| [Gaviota Tunnel](https://commons.wikimedia.org/wiki/File:Gaviota-tunnel.jpg) | DillyLynn | [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/) |
| [Moss Landing aerial](https://commons.wikimedia.org/wiki/File:Moss_Landing_California_aerial_view.jpg) | U.S. Army Corps of Engineers | Public domain |
| [Pescadero Marsh](https://commons.wikimedia.org/wiki/File:Pescadero_Marsh.jpg) | Jooojay | [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/) |
| [Cliffs at Devil’s Slide](https://commons.wikimedia.org/wiki/File:Cliffs_at_devils_slide_california.jpg) | Lawrence Lansing | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) |

Run `node lab/mileReview.mjs`. The initial Chromium pass tested the old review log, deep links, photo decoding, the station picker and moving crop, the local file control, the absence of unrelated photos and the 360 px viewport. A relocated synthetic route checks the point projection. Whole-mile coordinate consistency against the original CSV tests the conversion only. It cannot validate real-world accuracy. Reassess the CSV baseline if the geographic tie changes. The initial self-contained comparison page grew from 24,886,580 to 31,087,251 bytes and loads independently from the game.
