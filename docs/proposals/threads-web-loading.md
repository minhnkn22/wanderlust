# Proposal: Run `Threads.loading` inline on threadless Web exports

## Problem

`addons/anka_world/threads.gd` checks `DisplayServer.get_name() != "headless"` before calling `WorkerThreadPool.add_task(work)`. `streets/town.gd` uses `Threads.loading` inside `_start()` and waits with `Threads.finish()` inside `fill()`.

In Godot 4.7.2 Web exports built with `variant/thread_support=false`, `DisplayServer.get_name()` is `"web"`, not `"headless"`, and polling `WorkerThreadPool.is_task_completed()` on the single browser thread risks stalling `Town.fill()`.

## Proposed patch (Atum World)

```diff
--- a/addons/anka_world/threads.gd
+++ b/addons/anka_world/threads.gd
@@ -42,7 +42,7 @@ static func _answer() -> void:
 ## A task that makes meshes, or loads a scene that has some. Godot's stand-in for a renderer, without a screen, loses count of meshes that two threads make at once, and a test failed by
 ## chance once in a few runs. There it is done at once and in place, and the task is only something to wait for.
 static func loading(work: Callable) -> int:
-	if DisplayServer.get_name() != "headless": return WorkerThreadPool.add_task(work)
+	if DisplayServer.get_name() != "headless" and not OS.has_feature("web"): return WorkerThreadPool.add_task(work)
 	work.call()
 	return WorkerThreadPool.add_task(_nothing)
```

## Local workaround

`places/bixby/game/story.gd` loads the eight small sections (44 KB total) of the Slice 1 model street synchronously via `Town._read()` on web builds instead of calling `town.fill()`.
