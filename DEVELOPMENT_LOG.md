# Wanderlust development log

## Engine Lab · Golden Gate Hotel

Built [a playable split view and sequential renderer test](lab/engines/README.md) in a separate optional export. The shared block uses the existing Bush Street terrace, hotel, parked cars, player Model Y, clothed skinned traveler and sampled gait. The test page supplies one camera and controller to Three.js and Godot Web. Both import the same glTF bytes. Vehicle cornering and tire grip reuse production code. Lobby contact, the finite street and driving speed are test approximations. The production route and save system are unchanged.

The lab exposed differences in material import, texture filtering, focus and animation reset. Enabled vertex paint and mipmap generation in the Godot runtime adapter, kept input in the host page, baked the garment dye and restored the idle skeleton after movement. The build checks for invalid geometry bounds and compressed payloads. No engine migration decision follows from software-only measurements. See [test evidence](records/runs/engines/).

## Repository continuity

GitHub accepted the source and tag. Its separate release upload endpoint rejected the attachments, so the preserved build and ZIP files have their own archive branch. Follow [the recovery instructions](BACKUP.md) to reconstruct and verify the originals. The checkpoint command only sends committed changes to the verified private repository.

## Bush Street · baseline import

This is the first Git snapshot of the working game. Earlier exports are preserved separately. The entries below summarize existing project evidence without inventing a prior commit timeline.

- **Bush Street.** Matched the hotel and neighboring street proportions to an exterior reference. Linked raised pavement, lobby floor and contacts. Added a reversible curb parking maneuver. The walk test caught an impassable curb and the arrival test exposed the original lane stop. Both were corrected. [Lab](lab/bushStreet.md) · [Run logs including failed iterations](records/runs/bush).
- **Handling and terrain.** Arcade and simulation handling, suspension testing, city elevation and King City charging. [Driving comparison](lab/handling.md) · [Road dynamics](lab/roadDynamics.md).
- **California journey.** Connected driving, regional attractions, guide material, optional travel starts, piers and city bookends. [Central Coast](lab/central.md) · [Golden Journey](lab/golden.md) · [Pier 39](lab/pier39.md) · [Santa Monica](lab/pierStudy.md).
- **Opening and everyday life.** Dewey Street, character and vehicle setup, breakfast, parking, shops, daily needs, stays and checkpoints. [Opening](lab/opening.md) · [Coffeehouses](lab/coffeehouses.md) · [Motor courts](lab/motorCourts.md).
- **Foundation.** Browser-first rendering and offline distribution with portable content packs, reference comparisons and explicit asset provenance. [Architecture](ARCHITECTURE.md) · [Realism Lab](lab/README.md) · [Sources](DATA.md).

### Preservation checks

A clean source export installed with npm ci, passed the handling suite, built the game and ran the standalone Chromium drive and map without secondary network requests. The retained build includes the Bush Street source note added after the previous preview build. [Restore logs](records/runs/restore).

The import preserves 232 existing run records including temporary test failures, 45 historical export manifests backed by 2,459 verified file hashes, 167 separate review exports and the editable vehicle masters. See the [archive index](records/archive/exports.txt) and [release checksums](records/archive/SHA256SUMS). Generated dependency directories, temporary experiments, private environment settings and retired duplicate builds are excluded.

### Future entries

Add the milestone, implementation decisions, source and rights notes, repeatable checks, remaining gaps and release tag when applicable. Keep original evidence intact. A failing run documents an iteration, and the milestone entry should identify the final result.
