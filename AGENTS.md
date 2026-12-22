# Wanderlust repository instructions

These rules apply to every change in this project. Read VISION.md and ARCHITECTURE.md before planning a feature. Follow the [World Builder guide](WORLD_BUILDER.md) for place content. Preserve the user's browser-first, free-asset path and ability to move to a different renderer later.

## Reuse is a design requirement

Atum World is the physical simulation foundation for the Atum ecosystem.
Read [the contribution guide](docs/atum-world.md) when planning engine work.
Every meaningful improvement should become reusable wherever physically
appropriate. Record the upstream contribution or explain what stays local
and what second use would justify extraction. Verify pinned upgrades in
the new setting and an earlier one. Keep the world-building playbook current.

- Build the smallest useful reusable system and ship it in a playable location. Before coding, identify what already exists, what will be shared, what belongs to the region and what is unique to this place. Inspect the asset catalog and existing recipes first.
- Before implementing a substantial engine feature or asset from scratch, check the current engine, its maintained extensions, compatible open-source projects and free asset catalogs. Prefer a proven fit. Verify primary-source licensing for downloadable browser use, offline support, integration cost, fidelity and measured size. Record the choice and any gaps with the feature notes. Apply the same checks before adding a dependency. See [the room reuse review](lab/reuseReview.md).
- Treat Malibu as the proving ground for a global road trip. A second location using supported features must be addable with data and assets alone. Never copy a district, business, vehicle, actor, item or gameplay loop to get a variant.
- Separate geographic input, regional rules, reusable recipes, generated placement, simulation, rendering, audio and UI. Use stable IDs, metres, seconds, explicit coordinate frames, deterministic seeds and versioned data. Keep renderer-independent decisions testable without WebGL.
- Place names, coordinates, brands, traffic side, currency, language and local styling belong in content or regional packs. Keep location and array-index special cases out of shared gameplay. When touching legacy hardcoding, extract the relevant rule into the owning layer. Avoid speculative abstractions.
- Give each object one authoritative definition. Derive visuals, collisions, walkable surfaces, entrances, seats, interaction anchors, map pins, navigation and audio zones from it. Store lasting state independently of streamed meshes. Preserve existing saves and stable destinations.
- Reserve bespoke work for genuine landmarks and local character. Isolate overrides behind the same interfaces and record what is measured, inferred or invented. A landmark must never require its own copy of shared mechanics.
- Register reusable assets and their provenance, license, scale, orientation, placement, performance costs and reproducible conversion where applicable. Keep source masters portable. Use only permitted assets. No paid assets or hosted GPU dependency without approval.

## Evidence required for completion

1. Prove a new shared feature in at least two materially different contexts. For a world generator, test a new, reordered or moved data-only fixture. Avoid relying on screenshots alone.
2. Validate data, IDs, supported asset references and spatial constraints before shipping. Test access from the street, collisions, use, exit and state continuity where relevant. Exercise old locations alongside new ones.
3. Keep fixed-view comparisons, load size and render costs in the Realism Lab for visual work. Check performance on representative hardware before claiming a frame rate. Preserve low-cost fallbacks, the static build and offline core.
4. Run relevant focused checks, the regression suite and production build. Update documentation, source notices and tests with the change. Report what was reused, the remaining hand-authored work and any unverified assumptions.

## Continuity and GitHub backups

- Read PROJECT_STATE.md and the latest DEVELOPMENT_LOG.md entry before making changes. Update both when a milestone changes the game, architecture, known gaps or verification results. Preserve relevant reviewed run logs in records/runs.
- At each completed checkpoint, review and commit only relevant files, then run `npm run backup:github` for the private minhnkn22/wanderlust repository following BACKUP.md. Verify the remote commit, record failures honestly and preserve local work if access is unavailable. Respect subsequent user requests to work locally or defer a push.
- Keep source masters, required runtime assets, license notices and reproducible world inputs in version control. Exclude secrets, personal saves, dependency caches and generated builds. Keep large playable snapshots and legacy exports separate from main. Preserve the initial historical archive branch and milestone tag.
