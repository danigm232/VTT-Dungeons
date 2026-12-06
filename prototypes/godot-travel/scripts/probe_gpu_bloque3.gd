extends SceneTree
## Travel System 2D V3 Bloque 3/4 — Pure GPU 1920x1080 Forward+ Performance Probe (VSYNC_DISABLED).
## Measures exact apples-to-apples scenarios vs Bloque 2 + Bloque 3 Night/Storm/Campfire lighting.

func _initialize() -> void:
	_run.call_deferred()

func _measure(ctrl: TravelController, warm: int = 18, frames: int = 90) -> Dictionary:
	for _w in range(warm):
		ctrl._process(0.016)
		await process_frame
	var fts: Array[float] = []
	var dc_max := 0
	var ram_max := 0.0
	var vram_max := 0.0
	var t_prev := Time.get_ticks_usec()
	for _f in range(frames):
		ctrl._process(0.016)
		await process_frame
		var t_now := Time.get_ticks_usec()
		fts.append(float(t_now - t_prev) / 1000.0)
		t_prev = t_now
		dc_max = maxi(dc_max, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		ram_max = maxf(ram_max, Performance.get_monitor(Performance.MEMORY_STATIC) / (1024.0 * 1024.0))
		vram_max = maxf(vram_max, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / (1024.0 * 1024.0))
	fts.sort()
	var sum := 0.0
	for v in fts:
		sum += v
	var avg_ms := sum / float(maxi(1, fts.size()))
	var p95_ms := fts[mini(fts.size() - 1, int(floor(float(fts.size()) * 0.95)))]
	return {
		"fps_avg": snappedf(1000.0 / maxf(0.1, avg_ms), 0.1),
		"fps_p95": snappedf(1000.0 / maxf(0.1, p95_ms), 0.1),
		"ft_avg_ms": snappedf(avg_ms, 0.05),
		"ft_p95_ms": snappedf(p95_ms, 0.05),
		"draw_calls_max": dc_max,
		"ram_mb": snappedf(ram_max, 0.1),
		"vram_mb": snappedf(vram_max, 0.1),
	}

func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	root.size = Vector2i(1920, 1080)
	var packed := load("res://scenes/travel_stage.tscn") as PackedScene
	var ctrl := packed.instantiate()
	root.add_child(ctrl)
	current_scene = ctrl
	for _i in range(4):
		await process_frame

	var pres: TravelPresentation = ctrl.get("presentation")
	var pers: TravelPersistence = ctrl.get("persistence")
	var rules: TravelRules5e = ctrl.get("rules")

	var scenarios := [
		["P1.2 Bosque + Campamento (día)",     "P1", "outbound", 2.95, 11.0, "breeze", "auto", false],
		["P1.3 Gran mirador (día)",            "P1", "outbound", 6.00, 13.0, "clear",  "auto", false],
		["P1.3 Noche + Tormenta + Antorcha",   "P1", "outbound", 6.00, 22.5, "storm",  "auto", true],
		["P2.3 Aguas Termales + Vapor",        "P2", "outbound", 6.00, 15.0, "clear",  "low",  false],
		["P3.1 Bote nocturno + Farol + Retiro","P3", "return",   0.60, 22.25,"breeze", "low",  false],
		["R1.4 Pecio noche + tormenta",        "R1", "outbound", 3.68, 22.5, "storm",  "auto", false],
	]
	var results := []
	for sc in scenarios:
		pers.set_rowboat_location("retiro_pier", "")
		pers.set_pecio_narrative_state("discovered_intact", 1)
		ctrl.call("setup_session", {
			"route_id": sc[1], "direction": sc[2], "resume_km": float(sc[3]),
			"clock_seconds": int(float(sc[4]) * 3600.0), "weather": sc[5], "tide_override": sc[6],
			"world_state": pers.to_dict(),
		})
		if pres: pres.skip_active()
		if bool(sc[7]):
			rules.light_torch(1, 60.0)
		else:
			rules.extinguish_torches()
		var m := await _measure(ctrl, 18, 90)
		m["label"] = String(sc[0])
		results.append(m)
		print("GPU_B3 | %s | fps=%.1f (p95=%.1f) | ft=%.2fms (p95=%.2fms) | dc=%d | ram=%.1fMB | vram=%.1fMB" % [
			sc[0], m["fps_avg"], m["fps_p95"], m["ft_avg_ms"], m["ft_p95_ms"], m["draw_calls_max"], m["ram_mb"], m["vram_mb"],
		])

	var out_dir := ProjectSettings.globalize_path("res://../../output/travel-2d-v3-b3")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var f := FileAccess.open(out_dir.path_join("gpu_probe_b3.json"), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"resolution": "1920x1080", "vsync": false, "scenarios": results}, "  "))
		f.close()
	print("GPU_PROBE_B3_DONE")
	quit(0)
