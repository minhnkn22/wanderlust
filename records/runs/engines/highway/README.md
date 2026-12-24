# Malibu's highway at its true width

What this led to is in [the notes](../../../../docs/godot-highway.md).

![Before, left, and after](before-after.webp)

Same stations, same hour, with the camera in the driver's lane or on the pavement. As the lane and the pavement lie further out, so does the camera. An M2 Mac mini, Godot 4.7.2, Metal.

![Cars found along both kerbs](photograph.jpg)

What the finder saw: both kerbs of the first 1,450 m, straightened, out of NOAA's aerial photograph of 2010 (public domain). Each yellow frame is a car it found. Some dark ones under trees and in shadow are guesses, and now and then two cars got one frame.

## Cost

Middle of 20 frames each, at 1280 x 720 as the picture lab draws it, parked cars hidden and shown. Longest step is the longest a frame waited for the parked cars while moving along them.

| Look at | Hidden | Shown | Longest step |
| --- | --- | --- | --- |
| Where they stand closest, driving | 19.8 ms | 22.2 ms | 0.8 ms |
| On the sea side, driving | 19.5 ms | 21.3 ms | 0.9 ms |
| Both kerbs full, near the pier | 21.6 ms | 25.1 ms | 2.8 ms |
| On the pavement | 18.1 ms | 21.2 ms | 1.8 ms |
| From above | 19.2 ms | 20.6 ms | 0.4 ms |

These are times of a whole frame with its picture read back, so they are longer than in the game.

## Tests

`highway` goes along all four lanes metre by metre, compares every parked car with every other, runs into them from the side, crosses the road on foot, gets out from between them and goes on with seven older trips. The other native tests and the repository's own pass too. The 15 fixed views were looked at one by one.
