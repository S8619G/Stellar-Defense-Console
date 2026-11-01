extends SceneTree
## 1.1.2 hands-off fatigue runs: seeded all-auto battles with no input. PC_DIFF, PC_SEEDS
## (comma list), PC_MINUTES, PC_OUT; PC_FATIGUE=0 turns fatigue off (as 1.1.1);
## PC_PRESS=<seconds> simulates a player press that often (0 = never).
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var out := FileAccess.open(OS.get_environment("PC_OUT"), FileAccess.WRITE)
	for seed_text in OS.get_environment("PC_SEEDS").split(","):
		var line: String = await _battle(int(OS.get_environment("PC_DIFF")), int(seed_text), float(OS.get_environment("PC_MINUTES")), OS.get_environment("PC_FATIGUE") != "0", float(OS.get_environment("PC_PRESS")))
		out.store_line(line)
		out.flush()
	out.close()
	quit(0)

func _battle(difficulty: int, seed: int, minutes: float, fatigue: bool, press_every: float) -> String:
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
	c.fatigue_enabled = fatigue
	if OS.get_environment("PC_GAP") != "":
		c.gunship_pair_gap = float(OS.get_environment("PC_GAP"))
	var fatigue_at := -1.0
	var next_press := press_every
	c.rng.seed = seed
	c.reset_battle()
	var step := 1.0 / 30.0
	var t := 0.0
	while t < minutes * 60.0 and not c.is_defeated():
		c._process(step)
		t += step
		if press_every > 0.0 and t >= next_press:
			c.note_player_press()
			next_press += press_every
		if fatigue_at < 0.0 and c.fatigue_level() > 0.0:
			fatigue_at = t
	var line := "d%d s%d fatigue %s press %.0f time %.2f %s score %d wave %d fatigue_from %.1f jumps %d repairs %d" % [
		difficulty, seed, str(fatigue), press_every, t / 60.0, "DEFEATED" if c.is_defeated() else "ALIVE", c.score, c.wave,
		fatigue_at / 60.0, c.auto_jumps, c.auto_repairs]
	console.queue_free()
	await process_frame
	return line
