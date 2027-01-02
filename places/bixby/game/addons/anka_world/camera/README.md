# camera

Shared cameras for walking, fighting, riding, driving, aiming and talking, with zero game names, scene files, autoloads or dependencies outside this folder (`tests/circles.py`: `camera needs nobody`). Units are metres, seconds, radians, Y up, forward is `-Z`.

| File | Does |
| --- | --- |
| `boom.gd` | Follow arm that feels to both sides (`whiskers`) and ahead of a turn (`foresight`), eases length and shoulder offset with critical damping, draws in fast for walls and lets out slowly. Existing callers keep working unchanged |
| `shoulder.gd` | Original foot camera over `boom.gd` and `walking/walker.gd`, nearer indoors, rising toward eyes when backed against a wall. Existing callers keep working unchanged |
| `sight.gd` | Analytic wall, box, ground and ceiling clearance cache for `boom.gd`, `view.gd`, `staging/cinema.gd` and `streets/ride.gd` (`fits()`, `reach()`) |
| `view.gd` | One data-driven camera rig that changes smoothly between walking, fighting, riding, driving, aiming and talking — or game-registered modes — without cuts, swings through the person or FOV jumps |
| `cutaway.gd` | Architectural cutaway plan (`Node3D`): lifts smoothly from eye level to an angled or top-down section cut of any single- or multi-storey building (authored meshes or `tools/interior` data), supports mouse, touch, keyboard and gamepad (`interface/keys.gd`), costs nothing while closed, and restores camera, lights, shadows and materials identically on close |
| `face_light.gd` | Optional shadowless night fill light (`Node3D`, off by default) on an isolated render layer (`1 << 21`) that reaches only marked faces and never walls or streets |

## Using `view.gd`

```gdscript
const View := preload("res://addons/anka_world/camera/view.gd")

var view := View.new()
view.apply_settings({"fov": 64.0, "sensitivity": 1.0, "invert_y": false, "shake": 1.0, "sway": 1.0, "fov_motion": 1.0})
view.add_mode("lookout", {"distance": 7.2, "height": 2.1, "side": 0.0, "fov": 70.0, "follow": 4.5, "tilt": [-0.9, 0.7]})
view.set_mode("walk")

func _unhandled_input(event: InputEvent) -> void:
    view.handle_input(event)  # mouse motion and touch drag

func _process(dt: float) -> void:
    view.turn_from_keys(keys, "look", state_name, dt)  # reads interface/keys.gd stick & deadzone
    view.step(dt, {
        "subject": player,              # reads player.eyes() and -global_basis.z when present
        "velocity": vel,
        "platform_velocity": deck_vel,  # zero lag/jitter when standing on a moving deck
        "clear": sight,                 # sight.gd, 1-arg clear(p)->bool, or 3-arg reach(from,ray,most)->float
        "ground_y": floor_y,            # or "ground_at": func(x, z) -> float
        "opponents": foes,              # for "fight" framing (1 or several)
        "aspect": width / height,       # of the picture; narrower than 1.3, the camera stands less to the side
    "bystanders": nearby_people,    # never inside a person or a head filling the lens
        "cinema": cinema,               # staging/cinema.gd handover & take-back
    })
    view.apply(camera)
    figure.visible_only_as_shadow = view.close()
```

### Modes as data

Built-in modes: `"walk"`, `"fight"`, `"ride"`, `"drive"`, `"aim"`, `"talk"`. Call `add_mode(name, spec)` to add a mode or tune an existing one, `mode_spec(name)` to read its data, and `set_mode(name)` to switch.

- **Transitions and mid-flight interruption**: distance, height, shoulder offset, FOV, level pitch bias, eye lift and tilt limits all use critically damped springs (`_damp`) so switching modes or breaking off a transition halfway never cuts, snaps pitch or jumps FOV. Front-to-back transitions (such as returning from a face-on conversation) orbit cylindrically around the person (`_orbit_lerp`) on the wall-clear side instead of passing through them.
- **Fighting (`"fight"`)**: shifts focus toward the weighted center of the player and opponent(s), scores oblique yaw angles for silhouette separation, wall room and keeping all nearby foes in front of the lens, and adapts distance and FOV by projecting fighter heads and feet into the frame so both player and multiple opponents stay visible even in a narrow street.
- **Riding and driving (`"ride"`, `"drive"`)**: tracks behind the moving subject using heading-rate feedforward plus `turn_lead` so the camera looks **into** the turn rather than lagging behind it, widens distance and FOV gently with speed, and filters terrain slope.
- **Aiming (`"aim"`)**: over either shoulder (`set_shoulder(+1/-1)`, `swap_shoulder()`). Before placing the shoulder eye, `_aim_shoulder_clearance()` probes inward along the shoulder offset so the forward aim ray (`aim_origin`, `aim_direction`, `aim_distance`) clears near corner walls instead of crossing them.
- **Talking (`"talk"`)**: when `state.cinema` (`staging/cinema.gd`) is playing, smoothly blends from the live gameplay pose into the opening shot (stopping immediately on internal shot cuts so cinema keeps crisp cuts) and takes back seamlessly from `cinema`'s final transform and FOV on end or skip via person-safe orbit interpolation. Without `cinema`, frames `state.speaker` over the clearest wall- and crowd-free shoulder.
- **Walls, ground and crowds**: delegates arm smoothing, side whiskers and turn foresight to `boom.gd` through a zero-allocation `_Clearance` adapter combining `clear`, `ground_y`/`ground_at`, bystander body/head capsules and opponent eye exclusion. Enforces hard non-penetration and a short `wall_grace` (`0.08 s`) so a wall never stands between camera and player for more than a moment, then lets out gently via `boom.let_out`.
- **Stairs and moving decks**: vertical focus is critically damped to absorb discrete stair risers without jitter, while horizontal focus anchors directly to the subject and vertical focus advances by `platform_velocity.y * dt` so standing on a moving ferry or lift has no lag or jitter.
- **Input, `interface/keys.gd` and comfort**: separate rates and sensitivity multipliers for mouse (`turn_mouse`), stick (`turn_stick` / `turn_from_keys`, honouring `keys.stick_deadzone` via duck-typing with no module preload) and touch (`turn_touch`), optional FOV-scaled turn gain, `invert_y`/`invert_x`, and `manual_hold` (`0.85 s`) so the player's hand always wins over automatic turns. `shake_scale`, `sway_scale` and `fov_scale` (`0.0..1.0`) turn shake/jolt/knock (including optional `fighting/eye.gd` `eye_fx` and `weapons/jolt.gd` `jolt_xform`), walk bob/turn roll, and all FOV changes down to nothing.
- **Frame-rate independence**: closed-form critically damped/exponential updates plus sub-stepping at `MAX_SUBSTEP := 1/60 s` (interpolating subject position, eyes and heading per substep) keep 20, 60 and 144 Hz aligned.

## Architectural cutaway plan (`cutaway.gd`)

Lifts the camera smoothly from eye level to an architectural cutaway above any single- or multi-storey building (authored `Node3D` meshes, `tools/interior` / `interior/furnished.gd` buildings, or custom `ShaderMaterial` rooms), and returns cleanly to eye level or to any tapped/selected room.

```gdscript
const Cutaway := preload("res://addons/anka_world/camera/cutaway.gd")

var cutaway := Cutaway.new()
add_child(cutaway)
cutaway.setup({
    "camera": camera,
    "building": house_root,
    "environment": env,
    "sun": sun,
    "storeys": [ground_storey, upper_storey],  # or flat floors/walls/ceiling_height for 1 floor
    "keys": keys,                              # optional duck-typed interface/keys.gd
    "keys_state": "cutaway",
    "on_refine": ladder.refine,                # optional supersampling via display/ladder.gd
})
cutaway.room_selected.connect(func(id, pos, yaw, storey): move_player(pos, yaw, storey))

func _input(event: InputEvent) -> void:
    if cutaway.handle_input(event): get_viewport().set_input_as_handled()

func _process(dt: float) -> void:
    if cutaway.step(dt): return                # returns false immediately when closed
```

- **Zero cost while closed**: `step(dt)` exits on its first check; table, section cap, fill light and sliced shaders are created lazily on first `lift()` and restored bit-for-bit on `lower()` / `cut_short()` (including mid-transition cancellation).
- **Multi-storey**: `set_storey(index)` / `step_storey(delta)` moves the single active cut plane, wall section cap, room picking and hanging-fixture culling cleanly between floors.
- **Shaders & Compatibility**: `Cutaway.sliced_code()` adds **0 texture samplers** to existing shaders; `BaseMaterial3D` stand-ins use at most **4 samplers** (albedo, normal, roughness, AO), staying well within Compatibility's 11-sampler cap. Solid cut walls get both backface section ink (`cull_disabled`) and an optional crisp wall-cap ribbon (`cut_cap_walls = true`), auto-detected or explicit ceiling-hung fixtures dissolve cleanly so nothing floats, and an optional smoothly ramped shadowless `overhead_fill` keeps unbaked rooms readable from above without a jump of light.
- **Input**: mouse drag/wheel/click, 1-finger touch orbit, 2-finger pinch zoom & slide, tap-to-room, and keyboard/gamepad actions via duck-typed `interface/keys.gd` (`toggle`, `close`, `orbit`, `pan`, `zoom_in`, `zoom_out`, `select`, `next_room`, `prev_room`, `storey_up`, `storey_down`).
- **Helpers**: `Cutaway.spec_from_furnished(place, camera)` builds a spec from `interior/furnished.gd`; `show_still(t, plan_view, storey)` places deterministic still frames for capture/tests.

## Night face light (`face_light.gd`)

Opt-in `Node3D` (`enabled := false` by default). Marks chosen character meshes onto an isolated light layer (`DEFAULT_LAYER := 1 << 21`, above Godot's 20 camera layers and `Surroundings.PAINT`) so walls and streets never receive it. Supports two modes:

1. **Close portrait fill (default, `wide = false`)**: one weak, shadowless, short-throw `OmniLight3D` (`throw_range := 3.2 m`, `max_energy := 0.48`) beside a single speaker face.
2. **Wide 60 m warm-key + cool-rim street/crowd fill (`use_street()` / `wide = true`, `rim_enabled = true`)**: warm key (`#ffe9d6`, `key_offset = (1.6, 1.1, 0.3)`) + cool back rim (`#b9cbe8`, `rim_offset = (-7.0, 3.5, -12.0)`, `rim_ratio = 0.5`), `throw_range = 60.0 m`, `attenuation = 0.55`, following nearby street lamps (`lerpf(lit_energy, dark_energy, unlit)` with `unlit` from `roadside/lamps.gd` `unlit_share()`). `start_watching()` / `add_crowd()` automatically mark meshes under any `Skeleton3D` or registered crowd node. A staged scene lighting its own faces passes `active = false` (or sets `enabled = false`).

```gdscript
const FaceLight := preload("res://addons/anka_world/camera/face_light.gd")

var face_light := FaceLight.new()
add_child(face_light)
face_light.use_street([crowd_node])       # 60 m warm key + cool rim, auto-watching Skeleton3D & crowds
face_light.enabled = true
face_light.update_street(camera.global_transform, night, lamps.unlit_share(eye), dt, not in_cinema)
```

The light resumes watching on tree re-entry unless you call `stop_watching()`. Registering a crowd drops references to freed roots.

## Existing `boom.gd`, `shoulder.gd` and `sight.gd`

```gdscript
camera.global_transform = shoulder.eye(walker, yaw, pitch, delta)
figure.visible_only_as_shadow = shoulder.close()
```

In a car, `streets/ride.gd` still offers `chase`, `wide`, `hood` and `seat` via `ride.next_view()`.

## Godot features and outside projects considered

| Feature / Project | Used? | Why |
| --- | --- | --- |
| `Camera3D` | **Yes** | `view.apply(camera)` writes transform and FOV; `staging/cinema.gd` owns its own `Camera3D` during talks |
| `OmniLight3D` (`light_cull_mask`) | **Yes** | Drives `face_light.gd` on an isolated light layer without shadows or volumetric fog |
| `SpringArm3D` | No | Casts one straight physics ray per physics tick: snaps instantaneously on corners/posts (no side whiskers, turn foresight, shoulder sidestep or gentle let-out), requires physics colliders in a `SceneTree` (incompatible with analytic `sight.gd` / `walking/ground.gd`), and cannot separate bystander head clearance from walls |
| `Tween` (`SceneTree.create_tween`) | No | Fixed-duration tweens break C1 velocity continuity when interrupted halfway, cannot chase moving targets or dynamic wall/framing limits, and require a `SceneTree` |
| `CameraAttributes` | No | Exposure and depth-of-field belong to `lighting/light_rig.gd` and the place's `WorldEnvironment`; not coupled here |
| **Phantom Camera** (`ramokz/phantom-camera`, MIT) | No | Ships as an `@tool` editor plugin with `class_name` globals and scene-node virtual-camera stacks (violating `addons/anka_world`'s no-plugin, no-autoload, no-`class_name`, `RefCounted`-first rules), delegates wall avoidance to `SpringArm3D`, and uses node-to-node tweens rather than one data-driven rig with multi-opponent fight framing, turn-lead riding, aim near-wall shoulder tuck and `staging/cinema.gd` handoff |

## Cost, limits and testing

- **Cost** (headless Godot 4.7.2 on the shared Linux test host, 4 alternating turns × 600 steps at 60 Hz in a narrow walled street):
  - Existing `shoulder.eye()`: `135–197 µs/frame` (baseline; up to ~760 µs under heavy shared CPU load)
  - `view.step()` walking: `274–595 µs/frame`
  - `view.step()` 1v3 swordfight + 4 bystanders + walls: `515–1,058 µs/frame`
  - Zero heap allocations per frame in the steady path (reusable `_Clearance` adapter and `PackedVector3Array`/`PackedFloat32Array` buffers; `boom.gd` itself retains small local loop arrays).
- **Limits**:
  - `view.gd` does not render weapon scopes, depth-of-field, screen-space shockwaves or first-person gun sway; games keep those in `weapons/` and pass `eye_fx` / `jolt_xform` as desired.
  - `face_light.gd` uses one `OmniLight3D` aimed at one face point; scenes with multiple seated speakers should still use `staging/light.gd`.
  - Verified headlessly in `tests/anka_camera.gd` (96 checks across a narrow walled street with 1v1/1v3 swordfights, corner aiming, stairs, bystanders and a `Cinema.talk` conversation, plus an open coast with hills, rider, car, moving ferry deck and custom mode; 14/14 hand-injected faults caught). **Not yet judged in rendered motion by a human player**, and real mouse/gamepad/touch hardware feel still needs live playtesting.
- **Provenance**: adapted from *Veil* `game/player/view.gd` and `people/v25/camera.gd` (`b904774bf96641cd735c638a4bce5ddfb75e11d7`) and *Novino* `game/place/shoulder.gd` and `game/place/faces.gd` (`6d14387a3fd987d353d53ddd926ccd06e0af8bed`).
