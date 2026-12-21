# Anka World integration

[Anka World](https://github.com/anka-ventures-labs/anka-world) owns reusable
native runtime systems and independent measurement tools. Wanderlust owns
Malibu's content, local coordinates, regional lighting decisions, actors,
gameplay, art, saved trips and the Mac packaging adapter. Each consumer
chooses when to upgrade. Public visibility does not make either project's
code or content freely licensed.

## Upgrade from a reviewed commit

Run these commands from Wanderlust with Node 24, Git and Godot 4.7.2. The
engine checkout is needed only for an upgrade. Replace REV with a full
engine commit hash.

```sh
node godot/engine.mjs
git -C ../anka-world fetch origin
node godot/engine.mjs update ../anka-world REV
git diff -- godot/anka-world.lock.json godot/malibu/addons/anka_world
node godot/check.mjs "$PROJECT"
```

The update copies the Git tree, never an engine worktree's pending edits.
Tests and builds check every file digest against the lock without network
access. Commit the lock and snapshot together. Reverting both returns to
a prior pin. Make shared changes in the engine first and validate them in
a standalone lab plus a real game. Keep third-party rights and geographic
data in the project that owns them.

## Current boundary

The player vehicle now uses the shared chassis directly. The observer for
the 15 fixed views records camera orientation, exposure diagnostics, frame
dimensions, simulated time and rain into metrics.json. It does no work
during ordinary play. The [previous native frames](../records/runs/engines/anka-world/previous.json)
were measured offline with the engine lab from Glass-aa1226e. Values
describe the rendered display, not physical luminance. Compare matched
subjects at the same time and camera and judge motion and detail by eye.

Three.js is historical evidence only. Preserve the playable edition and its
saves. A fresh world bake still uses JavaScript and browser extraction for
existing meshes, scans, poses and maps. This is a build-time dependency
of the game. The standalone engine has none of those imports. Move a
producer upstream only after testing a concrete replacement and retaining
asset provenance. No visual pass needs to reproduce an old browser pixel.

## First checkpoint

The initial snapshot passed the [native checks](../records/runs/engines/anka-world/verification.log).
The integration uses the same chassis tuning as the prior build, with
no profile or save migration. The original three addon files are identical
in the two initial engine commits. The second commit adds the independent
capture-folder tool. Full visual and package checks follow with M2.

The M1 export used the retained local scene cache and rebuilt the native
project with Node 24 and Godot 4.7.2. The signed macOS package contains
both compiled addon scripts. The checksum and isolated headless launch
passed with all 175 sections. This verifies packaging, not the new sky.

## Candidate pins and landing order

Engine PR #1 and game PR #42 are drafts. Use a published branch for
integration before landing, with the full commit hash and remote branch
name. The offline verification and the fixture test run at the start of
npm test. The importer reads local remote-tracking refs, so fetch first.

```sh
git -C ../anka-world fetch origin --prune
node godot/engine.mjs candidate ../anka-world REV feat/native-foundation
node godot/tests/engine.mjs
```

After the engine is merged, fetch again and run
`node godot/engine.mjs landed ../anka-world` before merging the game.
It must succeed for the actual pin. If a squash or rebase replaced the
revision, use the normal update command with the landed SHA, inspect the
diff and repeat verification. The normal updater only accepts commits
reachable from origin/main. Neither a passing digest check nor an open
engine PR proves that a revision has landed.

The review follow-up also added a CLI chart check to the engine smoke
suite. The draft pin is now 89c5ef9 after a metadata-only history update. Its only change to the vendored
runtime tree since the packaged M1 trial is the labelled license notice.
