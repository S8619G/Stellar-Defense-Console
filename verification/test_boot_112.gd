extends SceneTree
## 1.1.2 checks: the startup scene (Boot) grows the window at once, shows the splash at
## full size, hands over to the console with no change (the console is the running game,
## its splash and quiet update check still run), and still works if background loading fails.
## Run with a display (run_checks.py --virtual-display) so the window can be sized.
const RadarConsoleScript := preload("res://scripts/RadarConsole.gd")
const BootScript := preload("res://scripts/Boot.gd")
var checks := 0
var failures := 0
var console: Node

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS ", label)
	else:
		failures += 1
		push_error("FAIL " + label)

func frames(n: int) -> void:
	for _i in range(n):
		await process_frame

func _on_node_added(node: Node) -> void:
	if node.get_parent() != root or not node.has_method("release_startup_hold"):
		return
	# Keep the test's own files, and point the startup check at a closed local port.
	node.set("settings_file", "user://boot112_settings.cfg")
	node.set("high_score_file", "user://boot112_scores.json")
	node.set("quit_dry_run", true)
	node.set("shell_dry_run", true)
	node.ready.connect(func() -> void:
		node.updater.api_url = "http://127.0.0.1:9/releases/latest"
		node.updater.state_file = "user://boot112_update_state.cfg"
		node.updater.set_check_at_startup(true), CONNECT_ONE_SHOT)
	console = node

func _wait_for_console(limit_frames: int) -> void:
	var n := 0
	while console == null and n < limit_frames:
		await process_frame
		n += 1

func _run() -> void:
	# Same window rule and screen share as the console.
	var same := true
	for size in [Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(1366, 728), Vector2i(3840, 2160), Vector2i(1280, 1024), Vector2i(800, 600)]:
		for fraction in [0.85, 0.6, 1.0]:
			if BootScript.window_size_for(size, fraction) != RadarConsoleScript.window_size_for(size, fraction):
				same = false
	check(same, "Boot uses the same window size rule as the console")
	var probe = RadarConsoleScript.new()
	check(is_equal_approx(BootScript.WINDOW_SCREEN_FRACTION, probe.window_screen_fraction), "Boot uses the console's share of the screen (%.2f)" % BootScript.WINDOW_SCREEN_FRACTION)
	probe.free()
	check(ProjectSettings.get_setting("application/run/main_scene", "") == "res://scenes/Boot.tscn", "The game starts with the Boot scene")
	check(int(ProjectSettings.get_setting("application/boot_splash/minimum_display_time", -1)) == 0, "The engine's own splash still shows only while loading")

	# Normal start, as the running game.
	node_added.connect(_on_node_added)
	var boot: Control = load("res://scenes/Boot.tscn").instantiate()
	DisplayServer.window_set_size(Vector2i(1600, 900))
	await frames(2)
	root.add_child(boot)
	current_scene = boot
	await process_frame
	var usable := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	var want := BootScript.window_size_for(usable.size, BootScript.WINDOW_SCREEN_FRACTION)
	check(DisplayServer.window_get_size() == want, "Window grows to its playing size at once (%s, wanted %s)" % [DisplayServer.window_get_size(), want])
	var layer: Node = boot.get_node_or_null("BootSplashLayer")
	var picture: TextureRect = boot.get_node_or_null("BootSplashLayer/BootSplashPicture")
	check(layer != null and picture != null and picture.texture != null, "Boot shows the splash picture straight away")
	if picture != null and picture.texture != null:
		check(picture.texture.resource_path == str(ProjectSettings.get_setting("application/boot_splash/image", "")), "Boot splash is the same picture as the engine splash")
		check(layer.layer > 90, "Boot splash is above the console's own splash during the handover")
	await _wait_for_console(600)
	check(console != null, "The console loads in the background and starts")
	if console == null:
		_finish()
		return
	check(current_scene == console, "The console is the running game after the handover")
	check(console.get_parent() == root, "The console sits at the top of the game")
	await frames(2)
	check(is_instance_valid(console.startup_splash) and console.startup_splash.visible, "The console's own splash takes over")
	check(console.startup_hold, "The first battle waits for the splash, as before")
	check(console.fitted_window_size == want, "The console keeps the same window size (no second jump)")
	await frames(BootScript.HANDOVER_FRAMES + 3)
	check(not is_instance_valid(boot), "The Boot scene is gone after the handover")
	check(console.startup_check_running or console.updater.busy or not console.updater.last_result.is_empty(), "The quiet update check still runs at startup")
	var waited := 0.0
	while not console.startup_finished and waited < 12.0:
		await create_timer(0.1).timeout
		waited += 0.1
	check(console.startup_finished and not console.startup_hold and console.contacts.is_processing(), "Battle starts after the splash (%.1f s)" % waited)
	console.queue_free()
	console = null
	await frames(3)

	# Fallback: if background loading is not available, Boot loads the console itself.
	var boot2: Control = load("res://scenes/Boot.tscn").instantiate()
	root.add_child(boot2)
	current_scene = boot2
	boot2._threaded = false
	await _wait_for_console(600)
	check(console != null and current_scene == console, "The console still starts if background loading fails")
	if console != null:
		await frames(BootScript.HANDOVER_FRAMES + 3)
		check(not is_instance_valid(boot2), "Boot is gone after the fallback start")
		console.queue_free()
		console = null
	await frames(3)
	_finish()

func _finish() -> void:
	print("BOOT112_RESULT checks=%d failures=%d" % [checks, failures])
	await create_timer(0.3).timeout
	quit(0 if failures == 0 else 1)
