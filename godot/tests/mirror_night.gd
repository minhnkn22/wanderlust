extends "mirror_glass.gd"
# Use the glass suite's scene, camera checks, one-shot accounting and report.
# Give this probe its own output directory (glass.json + lossless frames).


func luma(image: Image, pixel: Vector2i) -> float:
	var c := image.get_pixelv(pixel)
	return 255.0 * (0.299 * c.r + 0.587 * c.g + 0.114 * c.b)


func median(values: Array) -> float:
	values.sort()
	return snappedf(values[values.size() / 2], 0.1)


func measure(label: String, pane: Dictionary, raw: Image, seat: Image, control: Image, night: bool):
	# Bin by *source* luma so a brighter flat fill cannot pass as detail.
	var bins := {}
	var max_change := 0.0
	for i in range(-20, 21):
		for j in range(-10, 11):
			var axis := Vector2(i * 0.02, j * 0.04)
			if not pane.view.side and absf(axis.x) < 0.14 and axis.y < 0.08:
				continue # rear-view mounting stem
			var point: Vector3 = pane.center - 2.0 * (axis.x * pane.view.across + axis.y * pane.view.up)
			var pixel := Vector2i(g.camera.unproject_position(g.car.to_global(point)))
			var curve := 0.175 if pane.view.side else 0.025
			var uv := Vector2(0.5, 0.5) + axis * (1.0 - curve * axis.length_squared())
			var source := luma(raw, Vector2i(uv * Vector2(raw.get_size())))
			var before := luma(control, pixel)
			var after := luma(seat, pixel)
			max_change = maxf(max_change, absf(after - before))
			var band := "light"
			if source < 5: band = "black"
			elif source < 18: band = "dark"
			elif source < 46: band = "shadow"
			if not bins.has(band):
				bins[band] = {"raw": [], "control": [], "shown": [], "gain": []}
			bins[band].raw.append(source)
			bins[band].control.append(before)
			bins[band].shown.append(after)
			bins[band].gain.append(after - before)
	var stats := {}
	for band in bins:
		var samples = bins[band]
		var count: int = samples.raw.size()
		if count < 12: continue
		stats[band] = {"count": count}
		for key in samples:
			stats[band][key] = median(samples[key])
	report[label].samples = stats
	report[label].max_change = snappedf(max_change, 0.1)
	print(label, " ", stats)
	if not night:
		check(stats.has("light") and stats.light.shown > 40, label + " missing daylight")
		check(max_change <= 2.0, label + " changed in daylight")
		return
	if stats.has("black"):
		check(stats.black.gain < 6, label + " black floor lifted")
	if stats.has("dark") and stats.has("shadow"):
		var spread: float = stats.shadow.raw - stats.dark.raw
		check(stats.shadow.shown - stats.dark.shown > spread * 0.5, label + " lost shadow separation")
	check(stats.has("shadow") or stats.has("dark"), label + " no visible shadow samples")
	for band in ["dark", "shadow"]:
		if stats.has(band):
			check(stats[band].gain > 2 and stats[band].gain < 18, label + " shadow gain " + band)


func exercise(site: int, id: String):
	var pane = panes[id]
	var glass: ShaderMaterial = pane.view.glass
	g.preset(site)
	g.driving = true
	g.view = 1
	g.yaw = LOOK[id].face
	g.pitch = 0.43 if id == "center" else 0.0
	if site == 4: g.press(KEY_V)
	for hour in [14, 21]:
		var label := "%s-%s-%s" % ["shop" if site == 1 else "pier-rain", hour, id]
		g.hour = hour
		await tick(true)
		for i in 3: await tick()
		var night: bool = hour == 21
		check(glass.get_shader_parameter("night") == float(night), label + " daylight binding")
		check(not pane.view.viewport.use_hdr_2d, label + " expected SDR viewport")
		if output.is_empty():
			print(label, " night=", glass.get_shader_parameter("night"))
			continue
		# Freeze all three one-shot textures. Only disable the shadow correction
		# on this pane for the paired frame. No world tick or new viewport.
		var raw: Image = pane.view.viewport.get_texture().get_image()
		var seat: Image = root.get_texture().get_image()
		report[label] = {}
		check(raw.save_png(output.path_join(label + "-raw.png")) == OK, label + " rear")
		check(seat.save_png(output.path_join(label + ".png")) == OK, label + " seat")
		glass.set_shader_parameter("night", 0.0)
		await RenderingServer.frame_post_draw
		var control: Image = root.get_texture().get_image()
		check(control.save_png(output.path_join(label + "-control.png")) == OK, label + " control")
		check(raw.get_data() == pane.view.viewport.get_texture().get_image().get_data(), label + " rear changed")
		measure(label, pane, raw, seat, control, night)
		glass.set_shader_parameter("night", float(night))
