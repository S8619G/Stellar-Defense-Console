extends SceneTree
## 1.2.1 captures (run with SDC_LANGUAGE=es or en), driven by the real game code.
## CAP_DIR = output folder, CAP_W x CAP_H = window size. Nothing goes online.
## Saves: carriers.png (four Enemy Carriers with Attack Drones), gunships_1..3.png (two
## Gunships passing), then from a real battle that plays itself: hack_alert.png,
## hull_drain.png, wave_start.png, between_waves.png, convoy.png, set_panel.png, and
## about.png (ABOUT tab). shots.json lists where the Gunships and carriers are drawn.
var console: Control
var c: Control
var dir := ""
var notes := {}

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

func screen_point(p: Vector3) -> Vector2:
	var img_size := Vector2(root.get_texture().get_image().get_size())
	var sc := img_size / root.get_visible_rect().size
	return (c.get_global_transform_with_canvas() * c.projection(p).point) * sc

func _run() -> void:
	dir = OS.get_environment("CAP_DIR")
	await frames(4)
	var tag := str(OS.get_process_id())
	console = load("res://scenes/RadarConsole.tscn").instantiate()
	console.settings_file = "user://cap121_%s.cfg" % tag
	console.high_score_file = "user://cap121_%s.json" % tag
	console.controller_file = "user://cap121_pad_%s.cfg" % tag
	console.quit_dry_run = true
	console.shell_dry_run = true
	c = console.get_node("CenterContainer/Dome/Contacts")
	c.klaxon_enabled = false
	c.arrival_sound_enabled = false
	c.launch_sound_enabled = false
	root.add_child(console)
	console.updater.api_url = "http://127.0.0.1:9/api/latest"
	await frames(10)
	var want := Vector2i(int(OS.get_environment("CAP_W")), int(OS.get_environment("CAP_H")))
	root.mode = Window.MODE_WINDOWED
	root.borderless = true
	root.min_size = Vector2i.ZERO
	root.size = want
	await frames(10)
	c.set_process(false)
	c.difficulty = 1
	c.rng.seed = 121
	c.reset_battle()
	c.auto_spawn = false
	c.safe_remaining = 0.0
	c.carrier_weapons_enabled = false

	# ---- Four Enemy Carriers close together, with Attack Drones ----
	c.contacts.clear()
	c.pending.clear()
	c.rng.seed = 7
	var carriers := []
	for i in range(4):
		var p: Vector3 = c._place_capital()
		var k := {"id": "U%d" % (i + 1), "kind": "carrier", "faction": "hostile", "position": p, "start": p, "finish": p, "age": 9.0, "hits_remaining": 10 - 2 * i, "max_hits": 10, "progress": 1.0, "fire_timer": 99.0}
		c.contacts.append(k)
		carriers.append(screen_point(p))
	for i in range(2):
		var d := {"id": "D%d" % (i + 1), "kind": "drone", "faction": "hostile", "position": c.contacts[i].position + Vector3(0.18 - 0.36 * i, -0.2, 0.05), "age": 9.0, "velocity": Vector3.ZERO, "health": 1, "max_health": 1}
		c.contacts.append(d)
	notes["carriers"] = carriers
	await shot("carriers")

	# ---- Two Gunships passing: one going out, one returning ----
	c.contacts.clear()
	c.pending.clear()
	c.battle_time = 0.0
	c.rng.seed = 5
	var t := {"id": "U1", "kind": "carrier", "faction": "hostile", "position": Vector3(0, .715, .55), "start": Vector3(0, .715, .55), "finish": Vector3(0, .715, .55), "age": 9.0, "hits_remaining": 99.0, "max_hits": 99.0, "progress": 1.0, "fire_timer": 99.0}
	c.contacts.append(t)
	c._spawn_gunship()
	var a: Dictionary = c.contacts.back()
	c._spawn_gunship()
	var b: Dictionary = c.contacts.back()
	b.position = Vector3(b.lane / 320.0, 0.25, 0.1)
	b.phase = "return"
	b.age = 200.0
	var n := 0
	var near := -1
	var shots := 0
	var gun := []
	while shots < 3 and n < 1500:
		c.battle_time += 1.0 / 60.0
		a.age += 1.0 / 60.0
		b.age += 1.0 / 60.0
		c._update_gunships(1.0 / 60.0)
		n += 1
		if near < 0 and a.position.distance_to(b.position) < 0.36:
			near = n
		if near > 0 and (n - near) in [0, 50, 110]:
			shots += 1
			gun.append([screen_point(a.position), screen_point(b.position), c.gunship_display_group(a).size()])
			await shot("gunships_%d" % shots)
	notes["gunships"] = gun
	if OS.get_environment("CAP_GUNSHIPS_ONLY") == "1":
		var g := FileAccess.open("%s/shots.json" % dir, FileAccess.WRITE)
		g.store_string(JSON.stringify(notes, "  "))
		g.close()
		quit()
		return

	# ---- A real battle that plays itself ----
	c.contacts.clear()
	c.pending.clear()
	c.auto_spawn = true
	c.carrier_weapons_enabled = true
	c.auto_defense_battery = true
	c.auto_firewall = true
	c.auto_launch_interceptors = true
	c.auto_launch_gunships = true
	c.auto_rapid_repair = true
	c.rng.seed = 3
	c.reset_battle()
	var want_shots := ["hack_alert", "hull_drain", "wave_start", "between_waves", "convoy", "set_panel"]
	var done := {}
	var last_wave_line := ""
	for step in range(20 * 60 * 20):
		c._process(0.05)
		c.hull = maxf(c.hull, 0.6 * c.max_hull)
		if c.missile_bonus_offer_open and console.has_method("_drop_bonus_pick"):
			c.missile_bonus_offer_open = false
			console._drop_bonus_pick()
		if step % 3 != 0:
			continue
		await process_frame
		var want_now := ""
		var ship := console.find_child("ShipStatus", true, false)
		var flash_on := ship == null or int(c.battle_time * float(ship.intrusion_flash_hz) * 2.0) % 2 == 0
		var drain := false
		for k in c.contacts:
			if k.kind == "breacher" and k.get("phase", "") == "draining":
				drain = true
		if not done.has("hack_alert") and c.hacking_count() > 0 and c.active_hackers() == 0 and flash_on:
			want_now = "hack_alert"
		elif not done.has("hull_drain") and drain and flash_on:
			want_now = "hull_drain"
		elif not done.has("wave_start") and c.wave_phase == "assault" and not c.wave_trait.is_empty() and c.status_remaining > 3.5:
			want_now = "wave_start"
		elif not done.has("between_waves") and c.wave_phase == "rest" and not c.upcoming_trait.is_empty() and c.wave_rest_remaining < c.rest_seconds() - 3.0:
			want_now = "between_waves"
		elif not done.has("convoy") and c.wave_phase == "protect" and c.count_kind("drone") >= 3:
			want_now = "convoy"
		elif not done.has("set_panel") and c.wave_phase == "assault" and c.count_kind("carrier") >= 2 and c.wave >= 2:
			want_now = "set_panel"
		if want_now != "":
			done[want_now] = c.battle_time
			await shot(want_now)
		if done.size() == want_shots.size():
			break
	notes["battle"] = done
	print("battle shots ", done)

	# ---- ABOUT tab ----
	c.auto_spawn = false
	console.open_settings()
	console.settings_panel.show_tab(2)
	console.refresh_about()
	await frames(10)
	await shot("about")
	var f := FileAccess.open("%s/shots.json" % dir, FileAccess.WRITE)
	f.store_string(JSON.stringify(notes, "  "))
	f.close()
	for p in ["user://cap121_%s.cfg" % tag, "user://cap121_%s.json" % tag, "user://cap121_pad_%s.cfg" % tag]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	quit()
