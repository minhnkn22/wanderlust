# Malibu One native release comparison

The [build guide](../../../../godot/README.md) reproduces this separate 2.9 km evaluation. [Checks](native-checks.log), [timing](driving.log), [native camera and rendering counts](metrics.json) and [archive digest](SHA256.txt) apply to the local trial. The digest identifies this particular ad hoc signed export. Signing and generated resources may change the bytes on a rebuild.

Godot 4.7.2 Forward+ on Apple M2 Metal, 1280 × 720. The ad hoc signed universal Mac app was unpacked, verified with codesign, then launched with --capture and the dummy audio driver. No engine errors were recorded. These are actual framebuffers converted to WebP, without HUD. The browser side uses previously recorded Three.js frames with matching camera poses. Exact time within a wave, actors, lights, reflections and resolution differ.

| View | Browser | Native |
| --- | --- | --- |
| Driver | [Day](../../malibu/roadside/after/15444-14-normal-driver.webp) | [Day](15444-14-normal-driver.webp) |
| Driver | [Night](../../malibu/roadside/after/15444-21-normal-driver.webp) | [Night](15444-21-normal-driver.webp) |
| On foot | [Day](../../malibu/roadside/after/15444-14-normal-walk.webp) | [Day](15444-14-normal-walk.webp) |
| On foot | [Night](../../malibu/roadside/after/15444-21-normal-walk.webp) | [Night](15444-21-normal-walk.webp) |
| Carbon Beach | [Surf](../../malibu-shore/after/carbon.webp) | [Surf](carbon.webp) |
| Pier | [Evening](../../malibu-shore/after/pier.webp) | [Evening](pier.webp) |

Additional views show the [station](forecourt.webp), [turnout](front.webp), [charger](charger.webp), [till](inside.webp), [wheel](wheel.webp), [road](coast.webp), [rain](rain.webp), [pier entrance](boardwalk.webp) and [bench](bench.webp). Run `node godot/gallery.mjs records/runs/engines/malibu /tmp/Compare.html` from the root to generate a local comparison.

## Decision

Keep the browser release. The app demonstrates real native gameplay and rendering. The browser has denser roadside detail, a more gradual wet-sand transition, different exposure and more complete traffic, activities and interactions. Poses are sampled, vehicle entry is simplified, and the touchscreen is a schematic instrument. The native save is independent. The campaign, long-distance regions, browser apps and save migration are outside this comparison. No lossless migration or equivalent performance is established.
