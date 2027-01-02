# Staging

Attach `cinema.gd` to a `Node3D` in the gameplay viewport. Call
`play(scene, factory, frame, resolve, controls = null) -> bool` with a single
scene from the host's book, or build a conversation scene on the fly with
`Cinema.talk(cast, lines, options)`. Tick it once per frame with `tick(seconds)`.
A second `play()` while busy returns `false`. Keep skip/hurry input and the
clock outside the optional `controls` subtree, whose process mode is disabled
during playback.

All additions beyond the original shot player are off or zero by default so
existing callers keep their exact behaviour.

## Host callbacks and properties

- `frame(place_id) -> Transform3D` supplies a rigid world frame. A missing or
  singular frame rejects the scene. All scene points are local metres, Y up.
- `factory(tag, descriptor) -> Node3D` returns a new unparented actor per tag.
  The stage owns and frees these nodes. A null result rolls back the cast.
- `resolve(token) -> String` supplies dialogue and captions in whatever
  language is shown. The host draws `speaker`, `words` and `caption` above the
  letterbox and `Curtain` layer (default `1`). Call `refresh()` after a live
  language change; under reading-time fit, current and upcoming lines extend
  without restarting the shot clock.
- `clear` (default `null`): optional wall check, matching `camera/boom.gd`.
  Accepts an object with `reach(from, ray, most) -> float` (such as
  `camera/sight.gd`), a 1-arg `clear(point) -> bool` callable, or a 3-arg
  `reach(from, ray, most) -> float` callable. Pulls the camera to the near side
  of any wall between `look` and the eye, keeping `wall_margin` (default
  `0.15` m). Without `clear`, camera positions are untouched.
- `eye_of` (optional `Callable`): `func(tag, actor) -> float` (metres above
  actor origin) or `Vector3` (world eye). Overrides `cast[tag].eye` and
  `scene.face` when resolving a face tag.
- `read_time` (optional `Callable`): `func(text) -> float`. Overrides
  `Cinema.reading(text)` (`1.3 + text.length() * 0.056`) and enables
  reading-time stretching and beat remapping.
- `hurry()` advances to the next line in the current shot, or to the next shot
  when no lines remain (finishing normally on the last shot), firing
  intermediate marks and advancing walks. Ignored for `hurry_guard` (default
  `0.4` s) after each cut or previous hurry. `request_skip()` (twice within
  2.5 s, shown via `asks()`) and `skip()` skip the whole scene as before.
- `mark(kind, row)` forwards `pose`, `act`, `fall`, `cue` and `eyes`.
- `placed(left)` and `left` (`Dictionary` of `tag -> Transform3D`) report the
  final world transform of every placed actor on both normal end and `skip()`,
  fast-forwarding remaining `put` and `go` steps on skip so nobody jumps back
  or ends inside another. Emitted right before `finished(skipped)`. `abort()`
  clears `left` without emitting `placed` or `finished`.

## Scene and shot fields

- Scene: `place`, `cast` (`tag -> {name?, eye?, ...}`), `shots`, `face`
  (default `1.5` m eye height), `night`, `light_mask`, `layer`, `fit_reading`
  (default `false`), `reading` (`{base, per_char}`), `drift` (default `0.0` m).
- Shot: `put` (`[tag, XZ|XYZ, yaw_deg, pose?]`, zero yaw faces `+Z`), `go`
  (`[tag, point, m/s]`), `hide`, `show`, `eyes` (`[tag, tag]`), timed `act`,
  `pose`, `fall`, `cue` (`[second, ...]`), `says` (`[tag, token, seconds?]`,
  after `lead`, default `0.35` s), `time` (minimum seconds), `text` (caption
  token), `fade` (`"in"`, `"out"`, `"both"`), `title` (closes curtain), `lamp`,
  `drift`, `cam` (`{from, to?, look, then?, fov?, fov_to?, drift?}`), `insert`
  (`{at, to?, cam}`).
- Reading-time fit: when `fit_reading`, `reading` or `read_time` is active,
  each line stays at least as long as the shown language takes to read, and all
  timed marks and `insert` boundaries move piecewise-linearly with the stretched
  lines while preserving the shot's tail. No language names appear in code.
- Drift and inserts: `drift` adds a deterministic sinusoidal offset in stage
  axes (`t = shot_time + shot_index * 3.0`), identical at any frame rate and
  zero by default. `insert.to` returns to the main camera after the cutaway;
  omitting `to` keeps the insert until shot end.

## Self-filming talks (`Cinema.talk` / `talk.gd`)

`Cinema.talk(cast, lines, options = {}) -> Dictionary` builds a `cinema.play`
scene from who stands where and what they say:

- `cast`: `tag -> {at?: XZ|XYZ|Vector3, yaw?: deg, eye?: m, pose?, name?, ...}`.
  Missing positions get default facing spots; missing yaws face the other
  speakers.
- `lines`: array of `[tag, token, seconds?]` or
  `{who, text?|line?, to?, time?}` (if `text` and `line` are omitted, the row
  itself is passed to `resolve`).
- `options`: `place`, `face`, `side` (`+1` prefers `+Z`, `-1` flips),
  `fov_wide` (`38`), `fov_close` (`34`), `lead` (`0.35`), `cut_lead` (`0.12`),
  `fade`, `drift`, `fit_reading`, `reading`, `night`, `light_mask`, `layer`.
- Shot 0 frames everyone in a wide shot; later shots cut to whoever speaks,
  holding consecutive lines by the same speaker on one shot to avoid jump cuts.
  All cameras stay on one side of the 180-degree line, frame faces by each
  person's `eye` height (sitting, standing or mounted) with eyes in the upper
  part, and add `eyes` gaze marks. Each `cam` names in `faces` who has to be in
  it: everybody for the wide shot, the speaker for the others.

## Narrow pictures

Talks are framed for a wide picture. A picture narrower than `FRAMED` (1.3 wide
to 1 high, such as a phone that stands at 0.46) is framed again for each shot,
line and shape, in `_fit()`, and only when a `cam` has `faces`:

1. As made, if every face with its head and shoulders is inside the picture
   (`sees(eye, look, fov, shape, points)`).
2. Further back along the same line of sight, by 1.15 to `BACK_MOST` (1.6)
   times the distance, if that is enough and no wall is in the way.
3. Otherwise the one who speaks alone, from the side of the line where the
   camera was, far enough for the shoulders (at least `ALONE`, 1.9 m), with the
   eyes in the upper third. The next line of someone else is their own shot.

The decision is kept for the whole shot and line, so nothing jumps while it is
seen. A narrow picture has no bars: they close a picture of `FRAMED` or wider,
as before. `aspect()` is the shape of the camera's viewport. Authored shots
without `faces` are drawn as written at every shape. `camera/view.gd` still
blends from the game's camera for its first half second, and that move is not
framed again.

## Example

```gdscript
const Cinema := preload("res://addons/anka_world/staging/cinema.gd")

var scene := Cinema.talk(
	{"ana": {"at": [-0.55, 0, 0], "eye": 1.12, "name": "Ana", "pose": "sit"},
	 "bo":  {"at": [0.55, 0, 0],  "eye": 1.72, "name": "Bo"}},
	[["ana", "line_1", 1.5], ["bo", "line_2", 1.5]],
	{"place": "kitchen", "fit_reading": true, "drift": 0.012})
cinema.clear = sight
cinema.placed.connect(func(left): host.place_cast(left))
cinema.play(scene, host.make_actor, host.frame, host.resolve, host.controls)
```

## Portrait lighting

Set scene `night` or supply `light_mask` to enable three shadowless omni lights
(`light.gd`). Tune shot `lamp` strength or use `light.gd` alone via `new(mask)`
and `aim(camera, focus, strength)`.

## Cost and limits

- Runtime cost per tick is O(moving actors + timed marks in the current shot)
  plus one `clear` ray query per frame when `clear` is set. `Cinema.talk()`
  runs once when building the scene in O(cast^2 + lines).
- `talk.gd` assumes speakers stay near their starting positions during the
  talk; if an actor walks far mid-conversation, author a cut or a wide shot.
- Wall clearance pulls the camera straight toward `look` along the same line of
  sight; it does not re-stage the shot on the opposite side of a pillar or wall.
- Reading time is estimated from character count unless the host supplies
  `read_time` (for scripts whose characters carry more words per letter).
- No sets, wardrobe, props, ground height queries, character intro cards or
  mission logic are included.
- Provenances: shot grammar, ease, bars, `hurry()`, wall ray, deterministic
  drift and returning `insert.to` from *Veil* `game/cinema.gd` and
  `game/sets/cutaways.gd`; self-filming `talk()`, reading-time beat remapping
  and end-of-scene cast placement from *Novino* `game/place/scenes.gd`.
- Checked headlessly in `tests/anka_staging.gd` and `tests/anka_scenes.gd`
  (two invented settings: a narrow kitchen with unlike heights, a wall and two
  languages; three people on a hillside with one on horseback, hurried and
  skipped). `_test_shapes` plays both at six shapes of window, from 2560 by
  1080 to 195 by 422, and checks at every tenth of a second that whoever speaks
  is in the picture, that a shot of several shows all of them unless it shows
  one speaker alone, and that nothing is framed again at 16 by 9.
- Framing again costs one to five `sees()` tests of five points per face when
  a shot, a line or the shape changes, and nothing in the frames between.
