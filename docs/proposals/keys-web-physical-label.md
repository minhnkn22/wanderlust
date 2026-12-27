# Proposal: Guard `keyboard_get_label_from_physical` on Web in `interface/keys.gd`

## Problem

In Godot 4.7.2 Web exports (Compatibility, no threads), `DisplayServer.keyboard_get_label_from_physical(key)` is unsupported and logs:

```text
ERROR: Not supported by this display server.
   at: keyboard_get_label_from_physical (servers/display/display_server.cpp:1228)
```

`addons/anka_world/interface/keys.gd` calls `keyboard_get_label_from_physical` inside `Keys._name()` whenever `DisplayServer.get_name() != "headless"`. Because HUDs call `keys.hint()` every frame, any row without an explicit `"shows"` override spams hundreds of console errors per second in Chrome.

## Proposed patch (Atum World)

```diff
--- a/addons/anka_world/interface/keys.gd
+++ b/addons/anka_world/interface/keys.gd
@@ -93,7 +93,7 @@ func cap(id: String) -> String:
 
 static func _name(key: int) -> String:
 	var label := 0
-	if DisplayServer.get_name() != "headless": label = DisplayServer.keyboard_get_label_from_physical(key)
+	if DisplayServer.get_name() != "headless" and not OS.has_feature("web"): label = DisplayServer.keyboard_get_label_from_physical(key)
 	return OS.get_keycode_string(label if label else key).replace("Escape", "Esc").replace("Slash", "/").replace("Comma", ",").replace("Period", ".")
```

## Local workaround

`places/bixby/game/story/hud.gd` provides `"shows"` on every key row so `Keys.cap()` returns before calling `_name()`.
