extends RefCounted
## Base contract for thin mechanic adapters under `addons/anka_world/story/mechanics/`.
##
## Every adapter wraps an existing Atum World module without duplicating its rules,
## numbers or animation. A story game turns on built-in adapters by naming them in
## `manifest.json` `"mechanics"` (and place rows in `place.json`), or registers its
## own adapter in the same shape via `story_game.register_mechanic(name, adapter)`.

var id := ""
var game: Node3D = null
var config := {}


## Set up from the mechanic's config row and `place.json`. Called after cast & player are built.
func setup(host_game: Node3D, cfg: Dictionary, _place_data: Dictionary) -> void:
	game = host_game
	config = cfg.duplicate(true)


## Extra key/gamepad/touch rows for `interface/keys.gd`.
func keys() -> Array: return []


## Extra input states (beyond `"play"`) where shared keys (`move`, `look`, `use`, `run`, `tips`) should also work.
func shared_key_states() -> Dictionary: return {}


## Default player-facing words `{key: text or {"en": ..., "vi": ...}}` when a game's table does not override them.
func words() -> Dictionary: return {}


## Mission step handlers `{"kind:..." : Callable}` registered on `journey/step_host.gd`.
func steps() -> Dictionary: return {}


## Conditions for `journey/line.gd` `ask(words)`.
func ask(_words: PackedStringArray) -> bool: return false


## Results for `journey/line.gd` `perform(words)`.
func perform(_words: PackedStringArray) -> bool: return false


## Handle a key/gamepad/touch action press. Return true if handled.
func on_action(_action: String) -> bool: return false


## Whether a touch button for `action` can do something right now. Returning false hides that button.
func action_available(_action: String) -> bool: return true


## Action ids that should be highlighted on touch controls right now.
func action_calls() -> Array: return []


## Per-action live touch button overrides: `{"climb": {"short": "key.climb.drop"}}`.
func action_shows() -> Dictionary: return {}


## Optional goal mark or waypoint override for the current mission step. Return `{}` for default.
func goal_mark(_step: Dictionary) -> Dictionary: return {}


## Update interactive prompts in `game.spots` when gameplay is active.
func sync_spots() -> void: pass


## Advance the mechanic by `dt` seconds. Only the owning mechanic (`has_player()`) moves the player.
func step(_dt: float) -> void: pass


## True while this mechanic owns player movement and pose.
func has_player() -> bool: return false


## Input/touch state name while `has_player()` is true (defaults to `"play"`).
func input_state() -> String: return "play"


## Player pose, velocity, subject and camera settings while `has_player()` is true.
func player_position() -> Vector3: return game.walker.body if game != null else Vector3.ZERO
func player_yaw() -> float: return game.player.rotation.y if (game != null and game.player != null) else 0.0
func player_velocity() -> Vector3: return Vector3.ZERO
func player_subject() -> Node3D: return game.player if game != null else null
func player_seated() -> bool: return false
func camera_mode() -> String: return "walk"
func camera_state() -> Dictionary: return {}


## False while mid-action where saving cannot safely restore the trip.
func can_save() -> bool: return true


## Plain JSON-safe snapshot & restore.
func snapshot() -> Dictionary: return {}
func restore(_data: Dictionary) -> void: pass


## Release the player cleanly on `"scene"`, `"reset"`, `"load"`, `"leave"`, `"handover"` or `"gone"`.
func let_go(_reason: String) -> void: pass


## Clean up nodes and callables when the story game exits the tree.
func dispose() -> void:
	let_go("leave")
	game = null
