# Workshop scripts

The small scripts with which the native Malibu was built, tested, photographed and streamed on the owner's Mac mini, as they were at the checkpoint of 27 December 2026. They lived only on that disk, in `~/Wanderlust-native`.
They are kept so that another machine can go on. They are not part of the game, and nothing in it calls them. `$HOME` stands where the Mac's own path stood, so Python scripts need it filled in.

| Here | There | Does |
| --- | --- | --- |
| `build-1480c48.env` | `tools/` | Where Godot, its export template and the baked scenery lie. Load it first |
| `gd` | `tools/` | Godot with a time limit in seconds |
| `run/only.sh`, `run/shards.sh` | `tools/run/` | Some native tests, or all of them in four parts |
| `build.sh` | `work/fronts/` | Builds Malibu into `work/hw-build/MalibuOne`, in about 80 seconds |
| `etests.sh` | `work/molera/` | Atum World's own tests, one part after the other |
| `hedges/pin.sh` | `work/hedges/` | Commits and pushes the engine's branch and pins it here as a candidate |
| `audit/look.sh` | `work/audit/` | Pictures from any place: `look.sh NAME "s,off,up,s,off,up;..."`, from where and at what. `HOUR`, `RAIN` and `GAME` change the rest |
| `audit/cost_x.sh`, `audit/cost_glow.sh` | `work/audit/` | What a frame costs, by day and by night |
| `kerbs/`, `hedges/*.py` | `work/` | Lay what was measured over the photograph of January 2025, which itself stays out of Git |
| `streams.sh`, `serve-*.sh`, `update-bixby.sh` | `tools/`, `play/`, `play-bixby/` | The two games on the owner's own network. [How that works](../../docs/godot-stream.md) |

One heavy job at a time: that Mac has 8 GB.
