# Hidden window · 22 December 2026

A minimised or covered window keeps the game running and draws nothing. The
sky field, the ground cover mask and the room solver each prepare a picture
over several drawn frames, and they counted calls instead. A window hidden at
launch or while travelling came back with black ground. It lasted about two
seconds until the sun had moved a step, or as long as the game was paused.
Three portraits with a black pier deck led to it.

| Mean ground luminance after hiding | Before | After | Drawn throughout |
| --- | --- | --- | --- |
| Launch at the pier | 0.002 | 0.234 | 0.234 |
| Return at the café | 0.096 | 0.096 | 0.096 |
| Return at the pier | 0.002 | 0.234 | 0.234 |

The clock was held. Drawing was paused with render_loop_enabled, the same
switch in the main loop that a hidden window takes. A window minimised by
hand was not tested.

    "$GODOT" --path "$PROJECT" --audio-driver Dummy \
      --script "$PWD/godot/tests/hidden_window.gd"

Upstream: `environment/drawn.gd` in Atum World, used by the field, cover mask
and room solver. Its rendered checks for all three update 60 to 200 times
without drawing first. On the old code the field and cover checks fail.
