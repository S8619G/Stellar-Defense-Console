extends SceneTree
## 1.1.2 checks: Gunships out together fly side by side (two as a pair, three in a row),
## launch from opposite sides, attack an Enemy Carrier or Siege Ship from separate spots,
## still hit nukes and Breachers, and are drawn as one combined icon when close together.
var console: Node
var c: Control
var checks := 0
var failures := 0
const DT := 1.0 / 60.0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS ", label)
	else:
		failures += 1
		push_error("FAIL " + label)

func clean() -> void:
	c.breachers_enabled = false
	c.auto_spawn = false
	c.carrier_weapons_enabled = false
	c.own_weapons_enabled = false
	c.nuclear_weapons_enabled = true
	c.klaxon_enabled = false
	c.arrival_sound_enabled = false
	c.launch_sound_enabled = false
	c.fighter_losses_enabled = false
	c.reset_battle()

func launch(count: int) -> Array:
	var ships: Array = []
	for _i in range(count):
		c.gunship_waits.clear()
		var id: String = c._spawn_gunship()
		ships.append(c.find_contact(id))
	return ships

func to_patrol(ships: Array) -> void:
	for ship in ships:
		ship.phase = "patrol"
		ship.position = Vector3(float(ship.lane) / 320.0, -0.66, -0.15)

func add_nuke(at: Vector3, bonus: float = 0.0) -> Dictionary:
	var id: String = c._new_id("N")
	c.contacts.append({"id": id, "kind": "nuke", "faction": "hostile", "position": at, "age": 0.0,
		"target_position": c.own_ship_position, "launch_distance": at.distance_to(c.own_ship_position),
		"speed_bonus": bonus})
	return c.find_contact(id)

func min_gap(ships: Array) -> float:
	var best := INF
	for i in range(ships.size()):
		for j in range(i + 1, ships.size()):
			best = minf(best, ships[i].position.distance_to(ships[j].position))
	return best

func _run() -> void:
	console = load("res://scenes/RadarConsole.tscn").instantiate()
	c = console.get_node("CenterContainer/Dome/Contacts")
	c.auto_spawn = false
	c.random_seed = 1120
	root.add_child(console)
	c.set_process(false)
	console.set_process(false)
	console.get_node("SweepLoop").stop()

	check(is_equal_approx(c.gunship_pair_gap, 0.07) and c.gunship_pair_gap < 0.08, "Pair gap is 0.07 to each side, inside the 0.08 hit range")
	check(is_equal_approx(c.gunship_group_join_distance, 0.3), "Gunships within 0.3 are drawn as one combined icon")
	check(c.Icons.ICONS.has("gunship_group") and c.Icons.ICONS.gunship_group != c.Icons.ICONS.gunship, "Combined Gunship icon exists and differs from the single Gunship")

	# Launch sides: back-to-back launches use opposite sides, whatever the id counter says.
	for offset in range(4):
		clean()
		for _k in range(offset):
			c._new_id("X")
		var pair := launch(2)
		check(pair.size() == 2 and float(pair[0].lane) * float(pair[1].lane) < 0.0, "Two Gunships launched back to back use opposite sides (id counter offset %d)" % offset)
	# A solo Gunship still picks its side from the id counter, as in 1.1.1.
	clean()
	var solo_lane := -35.0 if (c.next_id + 1) % 2 == 0 else 35.0  # the id is taken first
	var solo := launch(1)
	check(is_equal_approx(float(solo[0].lane), solo_lane), "A single Gunship picks its side as in 1.1.1")
	# Third Gunship: lanes balance as 2 and 1.
	clean()
	c.max_gunships = 3
	var three := launch(3)
	var lefts := 0
	for ship in three:
		if float(ship.lane) < 0.0:
			lefts += 1
	check(three.size() == 3 and (lefts == 1 or lefts == 2), "Three Gunships split their launch sides two and one")
	c.max_gunships = 2

	# Patrol: a pair shares one patrol point and flies side by side.
	clean()
	var pair := launch(2)
	to_patrol(pair)
	for _f in range(900):
		c._update_gunships(DT)
		c.battle_time += DT
	var patrol_gap: float = pair[0].position.distance_to(pair[1].position)
	check(patrol_gap > 0.11 and patrol_gap < 0.17, "Patrolling pair flies side by side about 0.14 apart (%.3f)" % patrol_gap)
	var group: Array = c.gunship_display_group(pair[0])
	check(group.size() == 2, "Patrolling pair is drawn as one combined icon")
	pair[1].position = pair[0].position + Vector3(0.5, 0.0, 0.0)
	check(c.gunship_display_group(pair[0]).size() == 1, "Gunships far apart are drawn on their own")

	# Nuke: both chase it side by side, never closer than the gap, and both land hits.
	# Trial 3 is a fast nuke (Hard speed with a large speed bonus).
	for trial in range(4):
		clean()
		c.nuclear_hit_points = 6
		pair = launch(2)
		to_patrol(pair)
		if trial == 3:
			c.nuclear_speed = 0.075
		var nuke := add_nuke(Vector3(-0.3 + 0.3 * mini(trial, 2), 0.55, 0.0), 0.5 if trial == 3 else 0.0)
		var hits_by := {}
		var closest := INF
		var last_hit := {pair[0].id: 0.0, pair[1].id: 0.0}
		var destroyed := false
		for _f in range(60 * 40):
			var before: Dictionary = {}
			for ship in pair:
				before[ship.id] = float(ship.get("nuke_fire_remaining", 0.0))
			c._update_gunships(DT)
			c._update_special_projectiles(DT)
			c.battle_time += DT
			for ship in pair:
				if float(ship.get("nuke_fire_remaining", 0.0)) > before[ship.id] + 0.01:
					hits_by[ship.id] = int(hits_by.get(ship.id, 0)) + 1
			if c.find_contact(nuke.id).is_empty():
				destroyed = true
				break
			if pair[0].phase == "intercept" and pair[1].phase == "intercept" and pair[0].position.distance_to(nuke.position) < 0.12 and pair[1].position.distance_to(nuke.position) < 0.12:
				closest = minf(closest, pair[0].position.distance_to(pair[1].position))
		check(destroyed, "Pair destroys a nuclear missile (trial %d)" % trial)
		check(hits_by.size() == 2, "Both Gunships land hits on the nuke (trial %d: %s)" % [trial, str(hits_by.values())])
		check(closest >= 0.1, "Pair on a nuke never sits closer than the gap (trial %d: %.3f)" % [trial, closest])

	# Breacher: both reach it and both hit it.
	clean()
	c.breachers_enabled = true
	c.breacher_hit_points = 8
	var carrier_id: String = c.spawn_contact("unknown", "unknown")
	var carrier: Dictionary = c.find_contact(carrier_id)
	c._identify_carrier(carrier)
	carrier.position = Vector3(0.0, 0.9, 0.0)
	var breacher: Dictionary = c.find_contact(c.spawn_from_carrier("breacher", carrier.id))
	check(not breacher.is_empty(), "Test Breacher spawned")
	breacher.position = Vector3(0.25, 0.1, 0.0)
	breacher.velocity = Vector3.ZERO
	breacher.frozen = 999.0  # holds it in place for the measurement
	pair = launch(2)
	to_patrol(pair)
	var breacher_hits := {}
	var breacher_closest := INF
	for _f in range(60 * 30):
		var before_h: Dictionary = {}
		for ship in pair:
			before_h[ship.id] = float(ship.get("heavy_fire_remaining", 0.0))
		c._update_gunships(DT)
		c.battle_time += DT
		for ship in pair:
			if float(ship.get("heavy_fire_remaining", 0.0)) > before_h[ship.id] + 0.01:
				breacher_hits[ship.id] = int(breacher_hits.get(ship.id, 0)) + 1
		if c.find_contact(breacher.id).is_empty():
			break
		if pair[0].position.distance_to(breacher.position) < 0.1 and pair[1].position.distance_to(breacher.position) < 0.1:
			breacher_closest = minf(breacher_closest, pair[0].position.distance_to(pair[1].position))
	check(breacher_hits.size() == 2, "Both Gunships land hits on a Breacher (%s)" % str(breacher_hits.values()))
	check(breacher_closest >= 0.1 and breacher_closest < INF, "Pair on a Breacher never sits closer than the gap (%.3f)" % breacher_closest)

	# Enemy Carrier: two attack spots, about 0.14 apart, both firing.
	clean()
	carrier_id = c.spawn_contact("unknown", "unknown")
	carrier = c.find_contact(carrier_id)
	c._identify_carrier(carrier)
	carrier.position = Vector3(0.1, 0.6, 0.0)
	carrier.velocity = Vector3.ZERO
	pair = launch(2)
	to_patrol(pair)
	var fired := {}
	for _f in range(60 * 30):
		var before_m: int = c.count_kind("gunship_missile")
		c._update_gunships(DT)
		c.battle_time += DT
		for index in range(c.contacts.size()):
			if c.contacts[index].kind == "gunship_missile":
				c.contacts[index].age = 99.0
		if c.count_kind("gunship_missile") > before_m:
			for ship in pair:
				if is_equal_approx(float(ship.fire_timer), maxf(1.0, c.gunship_fire_interval) * c.fire_interval_factor()):
					fired[ship.id] = true
		for index in range(c.contacts.size() - 1, -1, -1):
			if c.contacts[index].kind == "gunship_missile":
				c.contacts.remove_at(index)
	var spot: Vector3 = carrier.position + carrier.position.direction_to(c.own_ship_position) * 0.38
	var carrier_gap: float = pair[0].position.distance_to(pair[1].position)
	check(pair[0].phase == "attack" and pair[1].phase == "attack", "Both Gunships attack the Enemy Carrier")
	check(carrier_gap > 0.11 and carrier_gap < 0.17, "Pair at an Enemy Carrier uses two spots about 0.14 apart (%.3f)" % carrier_gap)
	check(pair[0].position.distance_to(spot) < 0.1 and pair[1].position.distance_to(spot) < 0.1, "Both attack spots are beside the usual attack point")
	check(fired.size() == 2, "Both Gunships fire at the Enemy Carrier")
	check(c.gunship_display_group(pair[0]).size() == 2, "Pair at an Enemy Carrier is drawn as one combined icon")

	# Three Gunships fly in a row at -gap, 0 and +gap, all inside the hit range.
	clean()
	c.max_gunships = 3
	three = launch(3)
	to_patrol(three)
	for _f in range(900):
		c._update_gunships(DT)
		c.battle_time += DT
	var formation: Array = c.gunship_formation(three[0])
	check(formation.size() == 3, "Three patrolling Gunships fly as one group")
	var centre: Vector3 = (formation[0].position + formation[1].position + formation[2].position) / 3.0
	var span: float = formation[0].position.distance_to(formation[2].position)
	check(span > 0.11 and span < 0.17 and formation[1].position.distance_to(centre) < 0.03, "Three fly in a row with one in the middle (span %.3f)" % span)
	check(min_gap(three) > 0.05, "Three in a row keep apart (%.3f)" % min_gap(three))
	check(c.gunship_display_group(three[1]).size() == 3, "Three close together are drawn as one combined icon")
	c.max_gunships = 2

	# Solo Gunship: no offset, same route as before.
	clean()
	solo = launch(1)
	to_patrol(solo)
	c._update_gunships(DT)
	check(c.gunship_formation(solo[0]).size() == 1 and c.gunship_formation_offset(solo[0], Vector3.ZERO, [solo[0]]) == Vector3.ZERO, "A single Gunship flies with no offset")
	check(c.gunship_display_group(solo[0]).size() == 1, "A single Gunship is drawn on its own")

	# Repair Tender is never part of a group.
	clean()
	pair = launch(2)
	to_patrol(pair)
	pair[1].phase = "protect_repair"
	check(c.is_tender(pair[1]), "Test Repair Tender set")
	check(c.gunship_formation(pair[0]).size() == 1 and c.gunship_display_group(pair[0]).size() == 1, "The Repair Tender is not part of a Gunship group")
	pair[1].phase = "patrol"
	c.max_gunships = 3
	c.gunship_waits.clear()
	pair[1].phase = "protect_repair"
	var third: Dictionary = c.find_contact(c._spawn_gunship())
	check(float(third.lane) * float(pair[0].lane) < 0.0, "A Repair Tender does not count when choosing a launch side")
	c.max_gunships = 2

	print("SDC112_RESULT checks=%d failures=%d" % [checks, failures])
	console.free()
	console = null
	c = null
	await create_timer(0.2).timeout
	call_deferred("quit", 0 if failures == 0 else 1)
