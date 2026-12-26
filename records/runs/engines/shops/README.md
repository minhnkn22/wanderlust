# Lit shops on Malibu's highway

What this led to is in [the notes](../../../../docs/godot-hillside.md#shops).

![Before, left, and after](before-after.webp)

Taken before the repairs of the review, after which homes throw less light than here. Same stations and cameras, at two in the afternoon and at half past eight in the evening. All names are invented. An M2 Mac mini, Godot 4.7.2, Metal.

## Cost

Middle of 32 frames each at 1280 x 720 as the picture lab draws it, whole frames with the picture read back, at half past eight, the lamps behind the windows on and off by turns. One run on 26 December 2026.

| Look at | Lamps burning | With | Without |
| --- | --- | --- | --- |
| Shops, driving | 64 | 18.0 ms | 17.3 ms |
| Shops, from the pavement | 78 | 19.2 ms | 19.0 ms |
| Both sides, driving | 118 | 19.7 ms | 19.3 ms |

Along 1,300 m the script that places the lamps takes 0.013 ms in most frames and 5.5 ms in the longest, when a group of houses comes into reach.

## Do lamps and windows agree?

`tests/anka_glow_views.gd` of Atum World looks straight at 426 windows of two invented quarters, as homes, shops and houses with dark storeys: 422 are lit exactly when their lamp is, and as bright as it within 7% on the whole.
