# Your vehicle

Make `/home/user/atum-world/assets/cars/<id>/` (body.glb.bin, sheet.json, README.md, CREDITS.md; cabin.glb.bin only if the brief says so) and `/home/user/atum-world/recipes/cars/<id>/` (scripts, `measured/` JSON, photographs.json) in the way of the Model Y: read `/home/user/atum-world/tools/vehicles/README.md`, PLAYBOOK.md "Cars from photographs", `recipes/cars/model_y/README.md`, `assets/cars/model_y/README.md` and its `sheet.json`, and the head of each module in tools/vehicles. Build from tools/vehicles, not from the Model Y's own drafts.

Order of work
1. Published sizes from VinFast (WebSearch via ToolSearch "select:WebSearch"; source beside each number) and photographs: list them, reject wrong model years, show cars and unclear licences. Write recipes/<id>/photographs.json with author, licence, page.
2. Mark the same corners in as many photographs as possible (wheel centres, lamp tips, shut-line ends, glass corners, badge, plate), solve cameras with photos.solve plus published lengths and mirrored pairs. Report the misses. exif focal lengths in the index give the start. Expect to repeat this. Save cameras.
3. Trace and solve character lines, seams, glass edges, lamp outlines. Fit few smooth sheets, cut panels with true gaps, wheels from a face-on or rectified photograph (count the spokes), lamps, mirrors, badges as shapes, cladding, underside plain dark.
4. pack.write into the GLB; sheet with real paint colours sampled from photographs (name each VinFast colour in `paints`: {name: {pigment, metal, flake}}), glass, lamps (drl, beam, tail, turn, brake) as separate finishes that light up. Parts at least: wheels with pivots and radius, hubs; plus doors for the VF 7.
5. `GODOT=$S/tools/godot.sh $S/venv/bin/python -m tools.vehicles.look ASSET OUT CAMERAS.json PHOTOS` (from /home/user/atum-world) draws it through the photographs' cameras. Look at every *_beside.jpg, fix, repeat: at least four rounds. Silhouette within 15 mm where two photographs agree is the aim; report what you reach.
6. Also `far.glb.bin`: at most 6,000 triangles with the same finishes, for traffic beyond 40 m (body.glb.bin itself: at most 180,000 triangles, 5 MB; the VF 7 may use what the Model Y uses).

VinFast's name and badge describe a real car here; model the badge as a plain shape. A first complete car early, then better: make the smallest full path (cameras, body, wheels, glass, GLB, look) run before refining anything.
If photographs of your vehicle have not arrived yet, do step 1's research, study the pipeline and prepare code; check the index every few minutes with one short `sleep` at a time.

News since this was written
- Photographs ARRIVE now, about five a minute, in this order: vf7, ocean_park, vf8, vf3, vf6, vf9, vf5, vfe34, limo, scooters, vinbus, minio, ecvan, lac_hong, lux_sa, lux_a, president, fadil. The whole list with titles is $S/photos/queue.txt. If the background process `tools/get.py` is not running (pgrep -f), restart it once with: cd $S/photos && setsid nohup python3 $S/tools/get.py queue.txt files > get.log 2>&1 &
- Read `addons/anka_world/vehicles/README.md` "What the sheet holds": the sheet needs `size`, `ends`, `lights`, `plates`, `paints`, `share`, `driver` (where the driver's eyes are), CREDITS.md in the form of the others; `tests/assets.gd` refuses a folder that lacks them. `python3 -m tools.vehicles.far FOLDER` makes far.glb.bin. tools/vehicles also has skim.fit (a sheet from outlines), crease.Creased (pressed folds), panels.bare, adopt.py.
- Work in $S/work/<id>/asset first and copy to atum-world/assets/cars/<id> only once it is recognisably THIS car in a picture beside a photograph. Never leave a folder there that tests/assets.gd refuses.
- Ground truth beats invention: a surface that no photograph shows is listed in README as invented.
- Do not run the whole tests/run.sh; run tests/assets.gd headless and what you touched. Do not edit shared modules without need; if you must, add, never change behaviour, and say so in your report.
- The container may restart: save scripts and measurements in files as you go (marks, cameras, traces as JSON in recipes/cars/<id>/measured), so that somebody else could take over.
