# A body for the story camera

Atum World candidate 7d4e4807 carries the reusable figure, the compact conversion and a fixed-view lab. The game supplies the measured wheel angle and the transform above the ground or seat. No camera or input changes are in this checkpoint.

The original masters, model licence, fitting and motion are the [native Malibu sources](godot-malibu-people.md). Run the original Node bake first, then the [player conversion](../places/bixby/game/addons/anka_world/people/PLAYER.md). Include the [MIT notice](../places/bixby/game/assets/people/players/CREDITS.md) with the page. Keep the whole players folder in the engine pin, even when delivering the figures individually.

From places/bixby, check with `python3 engine.py` and `"$GODOT" --headless --path game --script ../tests/traveller.gd`. This places one foot on each side of a 12 cm step. The engine tests cover changing gaits, turning, steering, sitting and jumping. The assembled page still needs its shader recording and measurements on the target browser.
