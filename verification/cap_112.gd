extends SceneTree
## 1.1.2 captures for Stephen: Gunships flying as a pair (and a group of three), driven by
## the real game code. CAP_DIR = output folder, CAP_SCENE = nuke | carrier | three | about
## (about: the ABOUT tab with the 1.1.2 What's new lines, window CAP_W x CAP_H, saved as about.png).
## Frames are saved every 1/30 s of battle time as f0000.png, f0001.png, ...
var console: Control
var c: Control
var dir := ""
var frame := 0
const DT := 1.0 / 30.0

func _initialize() -> void:
	call_deferred("_run")

func frames(n: int = 4) -> void:
	for i in range(n):
		await process_frame

func shot() -> void:
	c.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/f%04d.png" % [dir, frame])
	frame += 1

func fresh() -> void:
	console = load("res://scenes/RadarConsole.tscn").instantiate()
	console.settings_file = "user://cap112.cfg"
	console.high_score_file = "user://cap112.json"
	console.quit_dry_run = true
	console.shell_dry_run = true
	c = console.get_node("CenterContainer/Dome/Contacts")
	c.klaxon_enabled = false
	c.arrival_sound_enabled = false
	c.launch_sound_enabled = false
	c.wave_cues_enabled = false
	root.add_child(console)
	await frames(3)
	c.difficulty = 1
	c.auto_spawn = false
	c.waves_enabled = false
	c.carrier_weapons_enabled = false
	c.own_weapons_enabled = false
	c.siege_enabled = false
	c.fighter_losses_enabled = false
	for p in c.get_property_list():
		if String(p.name).begins_with("auto_") and p.type == TYPE_BOOL:
			c.set(p.name, false)
	c.rng.seed = 112
	c.reset_battle()
	c.safe_remaining = 0.0
	await frames(30)
	c.set_process(false)

func carrier(pos: Vector3) -> Dictionary:
	var b: Dictionary = c.find_contact(c.spawn_contact("unknown", "unknown"))
	c._identify_carrier(b)
	b.position = pos
	b.velocity = Vector3.ZERO
	b.nuclear_launched = true
	b.drone_timer = 999.0
	b.missile_timer = 999.0
	b.heavy_timer = 999.0
	return b

func add_nuke(at: Vector3, origin_id: String) -> String:
	var id: String = c._new_id("N")
	c.contacts.append({"id": id, "kind": "nuke", "faction": "hostile", "position": at, "age": 3.0,
		"origin_id": origin_id, "target_position": c.own_ship_position,
		"launch_distance": at.distance_to(c.own_ship_position), "speed_bonus": 0.0})
	return id

func step(seconds: float, hold_carrier: Dictionary = {}) -> void:
	var t := 0.0
	while t < seconds:
		c._process(DT)
		if not hold_carrier.is_empty():
			hold_carrier.position = hold_carrier.get("hold_at", hold_carrier.position)
			hold_carrier.nuclear_launched = true
			hold_carrier.drone_timer = 999.0
			hold_carrier.heavy_timer = 999.0
			hold_carrier.missile_timer = 999.0
		await shot()
		if OS.get_environment("CAP_DEBUG") == "1" and frame % 15 == 0:
			var line := "f%d" % frame
			for k in c.contacts:
				if k.kind in ["gunship", "nuke"]:
					line += " | %s %s %s hits=%s fire=%.2f" % [k.id, k.get("phase", ""), str(k.position), str(k.get("nuke_hits")), float(k.get("nuke_fire_remaining", 0.0))]
			print(line)
		t += DT

## Runs until no nuke is left (or the time limit), then a little longer.
func step_until_nuke_gone(limit: float, after: float, hold_carrier: Dictionary) -> void:
	var t := 0.0
	while t < limit and c.count_kind("nuke") > 0:
		await step(DT, hold_carrier)
		t += DT
	await step(after, hold_carrier)

func launch(count: int) -> Array:
	var ids: Array = []
	for _i in range(count):
		c.gunship_waits.clear()
		ids.append(c._spawn_gunship())
	return ids

func send_home(ids: Array) -> void:
	for id in ids:
		var g: Dictionary = c.find_contact(id)
		if not g.is_empty():
			g.age = c.gunship_sortie_seconds  # end of sortie, so they fly home now

func _run() -> void:
	dir = OS.get_environment("CAP_DIR")
	var scene := OS.get_environment("CAP_SCENE")
	DisplayServer.window_set_size(Vector2i(1600, 900))
	if scene == "about":
		DisplayServer.window_set_size(Vector2i(int(OS.get_environment("CAP_W")), int(OS.get_environment("CAP_H"))))
	await frames(4)
	await fresh()
	if scene == "about":
		console.updater.api_url = "http://127.0.0.1:9/api/latest"  # nothing goes online
		console.open_settings()
		console.settings_panel.show_tab(2)
		console.refresh_about()
		await frames(6)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/about.png" % dir)
		quit()
		return
	var b := carrier(Vector3(0.05, 0.62, 0.0))
	b.hold_at = b.position
	if scene == "nuke":
		c.nuclear_hit_points = 4
		add_nuke(Vector3(-0.05, 0.42, 0.0), b.id)
		var ids := launch(2)
		await step_until_nuke_gone(20.0, 1.5, b)
		send_home(ids)
		await step(6.0, b)
	elif scene == "three":
		c.max_gunships = 3
		c.nuclear_hit_points = 6
		add_nuke(Vector3(0.12, 0.42, 0.0), b.id)
		var ids := launch(3)
		await step_until_nuke_gone(20.0, 1.5, b)
		send_home(ids)
		await step(6.0, b)
	elif scene == "carrier":
		c.carrier_hits_to_destroy = 999
		var ids := launch(2)
		await step(16.0, b)
	print("frames ", frame)
	quit()
