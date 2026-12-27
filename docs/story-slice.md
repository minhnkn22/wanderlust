# Story Slice 1

Slice 1 implements the playable story logic in `places/bixby/game` without renaming the folder or touching Bixby's scene or saves.

## First proof: room in the browser

- Scene: `places/bixby/game/story.tscn` (`story.gd`), save prefix `user://story-preview-v1`.
- Room shell: `places/bixby/game/story/shells/sm_dewey.tscn` (plain untextured blocks with collision and named anchors: `spawn`, `bed`, `desk`, `door`, `bay`).
- Street fixture: `places/bixby/game/data/story/town/` built by `places/bixby/sources/story/build_fixtures.py` using Atum World's `tools/streets/build.py`.
- Export script: `places/bixby/tools/story_web.py` (Godot 4.7.2 Compatibility, no threads, excluding Bixby stretches and unused assets).

## What is real and what is a model

- Real logic: Atum World `Town`, `Walker`, `Keep`, `Keys`, `Legend`, `LightRig`, and `Clock`.
- Model stand-ins: plain untextured block venue shells in `places/bixby/game/story/shells/` and an invented 220 m model street. Every model street is labelled in its credit and status line.

Full story flow, tests, measurements, and visual replacement anchor list will be added as the slice completes.
