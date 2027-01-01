extends SceneTree
## 1.2.0 captures: the game in Spanish (run with SDC_LANGUAGE=es), driven by
## the real game code. CAP_DIR = output folder, CAP_W x CAP_H = window size.
## Saves battle_1..4.png, settings_game/system/about.png, controller.png, bonus.png,
## offline.png and score.png. Nothing goes online.
var console: Control
var c: Control
var dir := ""

func _initialize() -> void:
	call_deferred("_run")

func frames(n: int = 4) -> void:
	for i in range(n):
		await process_frame

func shot(name: String) -> void:
	for node in console.find_children("*", "CanvasItem", true, false):
		(node as CanvasItem).queue_redraw()
	await frames(3)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [dir, name])
	print("saved ", name)

func wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout

func _run() -> void:
	dir = OS.get_environment("CAP_DIR")
	await frames(4)
	var tag := str(OS.get_process_id())
	console = load("res://scenes/RadarConsole.tscn").instantiate()
	console.settings_file = "user://cap120_%s.cfg" % tag
	console.high_score_file = "user://cap120_%s.json" % tag
	console.controller_file = "user://cap120_pad_%s.cfg" % tag
	console.quit_dry_run = true
	console.shell_dry_run = true
	c = console.get_node("CenterContainer/Dome/Contacts")
	c.klaxon_enabled = false
	c.rng.seed = 120
	root.add_child(console)
	console.updater.api_url = "http://127.0.0.1:9/api/latest"
	await frames(10)
	# The console sizes its own window at start, so the wanted size is set after that.
	var want := Vector2i(int(OS.get_environment("CAP_W")), int(OS.get_environment("CAP_H")))
	root.mode = Window.MODE_WINDOWED
	root.borderless = true
	root.min_size = Vector2i.ZERO
	root.size = want
	await frames(10)
	var got := root.get_texture().get_image().get_size()
	if got != want:
		push_error("FAIL capture size %s, wanted %s" % [got, want])
		quit(1)
		return
	# A real battle, all automatic options on so it plays by itself, at 3x speed.
	c.auto_defense_battery = true
	c.auto_firewall = true
	c.auto_launch_interceptors = true
	c.auto_launch_gunships = true
	c.auto_rapid_repair = true
	Engine.time_scale = 3.0
	var marks := [10.0, 35.0, 70.0, 110.0]
	var last := 0.0
	for i in range(marks.size()):
		await wait(marks[i] - last)
		last = marks[i]
		await shot("battle_%d" % (i + 1))
	Engine.time_scale = 1.0
	# Missile bonus choice.
	c.missile_bonus_offer_open = true
	console.open_bonus_pick("RAPID", "DOUBLE", false)
	await wait(0.6)
	await shot("bonus")
	c.missile_bonus_offer_open = false
	console._drop_bonus_pick()
	await frames(4)
	# Settings tabs.
	console.open_settings()
	for i in range(3):
		console.settings_panel.show_tab(i)
		if i == 2:
			console.refresh_about()
		await wait(0.3)
		await shot(["settings_game", "settings_system", "settings_about"][i])
	console.open_controller_panel()
	await wait(0.4)
	await shot("controller")
	console.toggle_settings()
	await frames(4)
	if console.settings_open:
		console.toggle_settings()
	await frames(6)
	# Ship destroyed: the red SYSTEMS OFFLINE screen, then the score screen.
	c.apply_damage(c.hull + 10.0)
	await wait(1.6)
	await shot("offline")
	await wait(4.0)
	await shot("score")
	for p in ["user://cap120_%s.cfg" % tag, "user://cap120_%s.json" % tag, "user://cap120_pad_%s.cfg" % tag]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	quit()
