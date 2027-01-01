extends SceneTree
## 1.2.1 checks: two Gunships passing each other (one returning, one going out) are
## drawn as two separate icons and neither seems to pause. Gunships going the same way
## close together still share one "GUNSHIPS x2" icon (1.1.2). Ships that were apart
## stay separate icons for one more second, so the icon does not flicker. Drawing only:
## the real flight paths and arrival time are the same as in 1.2.0.
var c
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

## Where the Gunship is drawn: the middle of its combined icon, or itself.
func drawn(g: Dictionary) -> Vector3:
	var grp: Array = c.gunship_display_group(g)
	var p := Vector3.ZERO
	for m in grp:
		p += m.position
	return p / grp.size()

## One Gunship flies out to a carrier; optionally a second one is returning past it.
func scene(join: float, other: bool) -> Dictionary:
	c.gunship_group_join_distance = join
	if "gunships_apart_until" in c:
		c.gunships_apart_until = {}
	c.rng.seed = 5
	c.contacts.clear()
	c.pending.clear()
	c.battle_time = 0.0
	c.carrier_weapons_enabled = false
	var t := {"id": "U1", "kind": "carrier", "faction": "hostile", "position": Vector3(0, .715, .55), "start": Vector3(0, .715, .55), "finish": Vector3(0, .715, .55), "age": 9.0, "hits_remaining": 99.0, "max_hits": 99.0, "progress": 1.0, "fire_timer": 99.0}
	c.contacts.append(t)
	c._spawn_gunship()
	var a: Dictionary = c.contacts.back()
	var b = null
	if other:
		c._spawn_gunship()
		b = c.contacts.back()
		b.position = Vector3(b.lane / 320.0, 0.25, 0.1)
		b.phase = "return"
		b.age = 200.0
	var out := {"joined": 0.0, "stall": 0.0, "arrive": -1.0, "path": []}
	var last := drawn(a)
	var lastreal: Vector3 = a.position
	for i in range(1200):
		var dt := 1.0 / 60.0
		c.battle_time += dt
		a.age += dt
		if other:
			b.age += dt
		c._update_gunships(dt)
		var d := drawn(a)
		var v := d.distance_to(last) / dt
		var rv: float = a.position.distance_to(lastreal) / dt
		if c.gunship_display_group(a).size() > 1:
			out.joined += dt
		if i > 120 and a.position.distance_to(t.position) > 0.6 and v < rv * 0.5:
			out.stall += dt
		if out.arrive < 0 and a.position.distance_to(t.position) < 0.45:
			out.arrive = i * dt
		if i % 60 == 0:
			out.path.append(a.position)
		last = d
		lastreal = a.position
	return out

func gunship(id: String, pos: Vector3, vel: Vector3, phase: String) -> Dictionary:
	return {"id": id, "kind": "gunship", "faction": "friendly", "position": pos, "velocity": vel, "phase": phase, "lane": 1.0, "health": 3, "max_health": 3, "age": 5.0}

func _run() -> void:
	for i in range(3):
		await process_frame
	var tag := str(OS.get_process_id())
	var console = load("res://scenes/RadarConsole.tscn").instantiate()
	console.settings_file = "user://gp121_%s.cfg" % tag
	console.high_score_file = "user://gp121_%s.json" % tag
	console.controller_file = "user://gp121_pad_%s.cfg" % tag
	console.quit_dry_run = true
	c = console.get_node("CenterContainer/Dome/Contacts")
	c.klaxon_enabled = false
	root.add_child(console)
	await process_frame
	c.set_process(false)
	c.safe_remaining = 0.0
	c.auto_spawn = false
	var join: float = c.gunship_group_join_distance
	var passing := scene(join, true)
	var never := scene(0.0, true)
	var alone := scene(join, false)
	print("passing: drawn together %.2fs, drawn stalled %.2fs, arrives %.2fs" % [passing.joined, passing.stall, passing.arrive])
	check(passing.stall <= 0.1, "A Gunship passing a returning one does not seem to pause (%.2f s; 1.2.0 drew 2.5 s)" % passing.stall)
	check(passing.joined <= 0.05, "A returning Gunship and one going out are never one icon (%.2f s)" % passing.joined)
	check(passing.path == never.path and passing.path == alone.path, "Real flight path is unchanged by the icon and by the other ship")
	check(passing.arrive > 0.0 and is_equal_approx(passing.arrive, alone.arrive), "Arrival time is unchanged (%.2f s)" % passing.arrive)

	# Same way, close together: still one combined icon (1.1.2).
	if not c.has_method("_mark_gunships_apart"):
		check(false, "The 1.2.1 Gunship icon rule is in the game")
		print("GP121_RESULT checks=%d failures=%d" % [checks, failures])
		console.free()
		quit(1)
		return
	c.gunship_group_join_distance = join
	c.gunships_apart_until = {}
	c.contacts.clear()
	c.battle_time = 100.0
	var a := gunship("G1", Vector3(0.0, 0.4, 0.2), Vector3(0.1, 0.0, 0.1), "attack")
	var b := gunship("G2", Vector3(0.1, 0.4, 0.2), Vector3(0.1, 0.0, 0.12), "attack")
	c.contacts.append(a)
	c.contacts.append(b)
	c._mark_gunships_apart()
	c.battle_time += 1.5
	c._mark_gunships_apart()
	check(c.gunship_display_group(a).size() == 2, "Two Gunships going the same way close together share one icon")
	# Opposite ways, same spot: two icons.
	b.velocity = Vector3(-0.1, 0.0, -0.1)
	c._mark_gunships_apart()
	check(c.gunship_display_group(a).size() == 1, "Two Gunships going opposite ways are two icons")
	# Both returning, same way: one icon.
	a.phase = "return"
	b.phase = "return"
	b.velocity = a.velocity
	c.gunships_apart_until = {}
	c._mark_gunships_apart()
	check(c.gunship_display_group(a).size() == 2, "Two returning Gunships side by side share one icon")
	b.phase = "attack"
	c.gunships_apart_until = {}
	check(c.gunship_display_group(a).size() == 1, "A returning Gunship and one going out are two icons")
	# No flicker: ships that were apart stay separate for one more second.
	b.phase = "return"
	b.position = Vector3(0.9, 0.4, 0.2)
	c._mark_gunships_apart()
	b.position = Vector3(0.1, 0.4, 0.2)
	c.battle_time += 0.5
	c._mark_gunships_apart()
	check(c.gunship_display_group(a).size() == 1, "Ships that just came together stay two icons for one second")
	c.battle_time += 0.6
	c._mark_gunships_apart()
	check(c.gunship_display_group(a).size() == 2, "After that second they share one icon")
	print("GP121_RESULT checks=%d failures=%d" % [checks, failures])
	console.free()
	quit(1 if failures > 0 else 0)
