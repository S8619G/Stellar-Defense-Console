extends SceneTree
## 1.1.2: seeded all-auto battles with Gunship pair flying on (PC_GAP=0.07) or off (PC_GAP=0,
## identical to 1.1.1). PC_DIFF, PC_SEEDS (comma list), PC_MINUTES, PC_OUT.
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var out := FileAccess.open(OS.get_environment("PC_OUT"), FileAccess.WRITE)
	for seed_text in OS.get_environment("PC_SEEDS").split(","):
		var line: String = await _battle(int(OS.get_environment("PC_DIFF")), int(seed_text), float(OS.get_environment("PC_MINUTES")), float(OS.get_environment("PC_GAP")))
		out.store_line(line)
		out.flush()
	out.close()
	quit(0)

func _battle(difficulty: int, seed: int, minutes: float, gap: float) -> String:
	var console: Control = load("res://scenes/RadarConsole.tscn").instantiate()
	console.high_score_file = "user://pc_scores_%d.json" % OS.get_process_id()
	console.settings_file = "user://pc_settings_%d.cfg" % OS.get_process_id()
	console.quit_dry_run = true
	console.shell_dry_run = true
	var c: Control = console.get_node("CenterContainer/Dome/Contacts")
	root.add_child(console)
	await process_frame
	c.set_process(false)
	c.klaxon_enabled = false
	c.arrival_sound_enabled = false
	c.launch_sound_enabled = false
	c.wave_cues_enabled = false
	c.auto_spawn = true
	c.difficulty = difficulty
	for p in c.get_property_list():
		var n: String = p.name
		if n.begins_with("auto_") and n != "auto_spawn" and p.type == TYPE_BOOL:
			c.set(n, true)
	c.gunship_pair_gap = gap
	c.rng.seed = seed
	c.reset_battle()
	var step := 1.0 / 30.0
	var t := 0.0
	var pair_seconds := 0.0
	while t < minutes * 60.0 and not c.is_defeated():
		c._process(step)
		t += step
		var out_now := 0
		for k in c.contacts:
			if k.kind == "gunship" and not c.is_tender(k):
				out_now += 1
		if out_now >= 2:
			pair_seconds += step
	var line := "d%d s%d gap %.2f time %.2f %s score %d wave %d nuke_launches %d nukes_stopped %d nukes_hit_us %d gs_lost %d gs_returned %d gs_missile_hits %d pair_s %.0f" % [
		difficulty, seed, gap, t / 60.0, "DEFEATED" if c.is_defeated() else "ALIVE", c.score, c.wave,
		c.nuclear_launches, c.nuclear_intercepts, c.nuclear_hits, c.gunships_lost, c.gunships_returned, c.gunship_missile_hits, pair_seconds]
	console.queue_free()
	await process_frame
	return line
