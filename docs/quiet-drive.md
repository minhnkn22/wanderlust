# The quiet drive

31 December 2026. For driving California end to end with the coast in view instead of panels.
Code: `places/bixby/game/story/hud.gd`. Test: `places/bixby/tests/quiet_drive.gd`.

**Not yet run.** The owner stopped Godot on the Mac mini while this was made. One headless start had
found a mistake in the test file, which is corrected, and nothing has run since. The commands are below.

## What the player sees

- After 8 s at 10 m/s (22 mph) or more the logo, gauges, map, guide, tips and keys fade out over 0.9 s. Below
  6 m/s (13 mph) they are back in a quarter of a second. Between the two speeds nothing changes, so a bend
  does not bring them back. H, T and I bring them back as well.
- The sign for the next place, the speed and the map and photograph credits stay. So do notices, the red gauges
  (any at 20% or less brings the bar back) and whatever can be done now, such as R at an empty battery. Food,
  sips and "N Cut to" wait for the panels.
- U hides every word and U brings them back. The key and its name are those of the Bixby view (`game/hud.gd`).
  Titles, the end, the curtain, the list of keys, the stops and notices still show. A title, a jump or an empty
  battery ends it. H also shows the credits. It is not saved.
- Shift + 6 stays the film camera. It was not enough for this: it draws a finder and hides notices with the rest.
- On a connected road the sign reads `9.9 mi Malibu`, below it `Pacific Coast Highway · Turn left on Cross Creek Road`.
  Directions too long for the sign open in the Coast guide for 8 s, and again within the last mile. The errand and
  the tip of an earlier stop are left out for as long as that road is driven.

## What the game sends

`hud_dict()` gives `through` while a connected road is driven, its approaches included:

    {"name": "Malibu", "metres": 16000.0, "road": "Pacific Coast Highway", "instruction": ""}

`metres` is what is left to that place. Only `name` is required. The same key already carries the progress of the
opening titles as a number, so set the dictionary after that line and only without a card:

    info["through"] = _shot
    if info.card.is_empty() and state() == "car":
        var leg := ...        # {} when no connected road is driven
        if not leg.is_empty(): info["through"] = leg

Without a dictionary the sign, the tip and the guide are as before, "N Ride ahead" included. While the errand at a stop
should be told, such as the arm and the photograph on Pacific Coast Highway, send no dictionary.

The stop that the story asks for is the line's, not the screen's. If the player drives past Pacific Coast Highway to
Fort Point without its errand, `line.current_stop()` still names it, and the old sign returns when the road ends.
The journey has to complete the stops that were driven past: `line.complete_stop(id, false)`, as `advance_cut()` does.

## Checks

Add this row to `places/bixby/tests/checks.json`:

    {"name": "quiet_drive", "passed": "^QUIET DRIVE OK"}

From `places/bixby`:

    python3 atum/tools/play/check.py tests/checks.json --only quiet_drive
    python3 atum/tools/play/check.py tests/checks.json --only lessons
    python3 atum/tools/play/check.py tests/checks.json --only next_stop
    python3 atum/tools/play/check.py tests/checks.json --only album
    "$GODOT" --path game --script "$PWD/tests/quiet_drive.gd" -- --proof FOLDER

The first is an invented road without town, packs or save. The last writes five views at 1280 × 720 and 2560 × 1440:
slow, cruising, long directions, hidden and all keys. To see the test fail, set `SETTLE` to 1000.

Look at these in the game, at 1× and 2×: leaving Santa Monica from 0 to 25 mph and on for 15 s, one stop at a light,
long directions over a bright sky, dusk, arrival at Fort Point with the end card, and U with the list of keys.

## Limits

- 10 m/s, 6 m/s, 8 s and the fades are chosen, not measured with players.
- The sign draws a straight arrow, or the flag within 160 m. `instruction` is text, and no turn is guessed from it.
- The list of keys had room for three columns and has four groups. It has four columns now.

## Given back

Nothing went to Atum World yet. All panels are its own, unchanged. The rule for when to step back is a few lines
tied to this screen. A second place that is driven would move it there, beside `interface/`.
