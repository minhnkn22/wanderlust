# The coast's boulders

24 December 2026, Godot 4.7.2 on an M2 Mac mini, 1280 by 720. Before: main after #63. After: branch feat/boulders.

- [places.webp](places.webp): the bank from the road and from the sea, the single stones, the point. Before on the left.
- [fixed-views.webp](fixed-views.webp): the three of the fifteen fixed views that changed: Carbon Beach, the pier and its bench. The other twelve differ by 0.03 of 255 or less. The one in rain once came to 0.14, because the build from before had drawn its drops at another moment.
- [near.webp](near.webp): among the stones.

## On the ground

`BOULDERS OK, 675 stones in 110 heaps, tops from -2.23 to 1.29 m`. The lower side of each is held against the drawn ground. Laid: 655 of 655 of the bank, 2 of 43 on the sand beside it,
9 of 27 at the point, 0 of 2 in its shallows, 9 of 9 read off the photograph. The rest would be under water, since the game's bed there is 1.5 m too deep. In the first version 69 hung over it.

## Cost

Whole frames, the stones shown and hidden in turn, middle of five.

| View | With | Without |
| --- | --- | --- |
| Bank from the road | 16.2 ms | 14.8 ms |
| In the middle of it | 14.4 ms | 13.7 ms |
| Whole bank from the pier | 18.5 ms | 17.4 ms |

The first version cost 3.5 to 5.6 ms: heaps of 40 m and the engine's own pace of thinning. The renderer's own clock had shown 0.02 to 0.6 ms for it.

One run printed `timeout waiting for fence` once, while other work was on the machine. It has not come back in the three runs since.

```sh
godot --path PROJECT --script godot/tests/boulders_views.gd -- --capture-trial OUT
```
