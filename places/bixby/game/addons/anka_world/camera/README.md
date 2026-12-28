# camera

`boom.gd` follows a person through rooms. It feels to both sides of the arm, so it shortens before a corner arrives instead of when it crosses, and it eases length and shoulder offset. While the view turns it feels further round in that direction, by as much as the easing lags, and it measures along the line to the shoulder eye, so neither a window nor a door post ends up in front of the lens. Call `place()` once per drawn frame with a function that says whether a camera fits at a point. Call `reset()` before a cut. A `dt` of zero asks for the same eye again without moving on. When `length` drops below about 0.7 m the eye is in the person's back: draw them as a shadow only until there is room.

`shoulder.gd` is the whole view of a game on foot: over somebody's shoulder with `boom.gd`, nearer in a room, low behind them when they look up. It takes the `walker.gd` that moves them, whose `facing` turns to where they go. `close()` says when there is no room behind them. With a wall at their back the eye comes up to their own height and stays on their side. `sight.gd` tells either of them, and the views of `streets/ride.gd`, what the eye may not get into: walls and boxes as high as they are, the ground, and the ceilings of rooms. It answers for a whole ray at once: 0.04 to 0.1 ms a frame with all the rays of a boom on an M2.

```gdscript
camera.global_transform = shoulder.eye(walker, yaw, pitch, delta)
figure.visible_only_as_shadow = shoulder.close()
```

In a car, `ride.view` is `chase`, `wide`, `hood` or `seat`, and `ride.next_view()` goes on to the next.
