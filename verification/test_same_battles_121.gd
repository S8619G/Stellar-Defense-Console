extends SceneTree
## 1.2.1 checks: 1.2.1 changes only drawing and wording, so the same seeded battles give
## the same score, wave and contact count as 1.2.0, in English and in Spanish.
## The expected numbers were recorded from the published 1.2.0 with this same script
## (10-minute battles, Normal seeds 1 and 2, Hard seed 3, all automatic help on, hull held full).
const Language = preload("res://scripts/Language.gd")
## seed, difficulty -> [score, wave, contacts made] in 1.2.0.
const EXPECTED := {"1/1": [17450, 4, 553], "2/1": [15290, 4, 517], "3/2": [20617, 3, 682]}
const RUNS := [[1, 1], [2, 1], [3, 2]]
const SECONDS := 600
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS ", label)
	else:
		failures += 1
		push_error("FAIL " + label)

func _run() -> void:
	for i in range(3):
		await process_frame
	var tag := str(OS.get_process_id())
	var console = load("res://scenes/RadarConsole.tscn").instantiate()
	console.settings_file = "user://sm121_%s.cfg" % tag
	console.high_score_file = "user://sm121_%s.json" % tag
	console.controller_file = "user://sm121_pad_%s.cfg" % tag
	console.quit_dry_run = true
	console.session_log_enabled = false
	var c = console.get_node("CenterContainer/Dome/Contacts")
	c.klaxon_enabled = false
	c.arrival_sound_enabled = false
	c.launch_sound_enabled = false
	root.add_child(console)
	await process_frame
	c.set_process(false)
	console.set_process(false)
	c.auto_defense_battery = true
	c.auto_firewall = true
	c.auto_launch_interceptors = true
	c.auto_launch_gunships = true
	c.auto_rapid_repair = true
	var got := {}
	for lang in ["en", "es"]:
		Language.apply(lang)
		for run in RUNS:
			c.rng.seed = run[0]
			c.difficulty = run[1]
			c.reset_battle()
			for i in range(SECONDS * 20):
				c._process(0.05)
				c.hull = c.max_hull
				c.missile_bonus_offer_open = false
			var key := "%d/%d" % run
			var result := [c.score, c.wave, c.next_id]
			print("RUN %s %s score %d wave %d contacts %d" % [lang, key, result[0], result[1], result[2]])
			if got.has(key):
				check(got[key] == result, "Seed %s gives the same battle in Spanish and English %s" % [key, str(result)])
			got[key] = result
			if EXPECTED.has(key):
				check(EXPECTED[key] == result, "Seed %s gives the same battle as 1.2.0 %s, 1.2.0 %s" % [key, str(result), str(EXPECTED[key])])
	check(EXPECTED.size() == RUNS.size(), "1.2.0 results are recorded for every run")
	Language.apply("en")
	print("SM121_RESULT checks=%d failures=%d" % [checks, failures])
	console.free()
	quit(1 if failures > 0 else 0)
