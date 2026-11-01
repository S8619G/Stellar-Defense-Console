extends SceneTree
## 1.1.2 hands-off fatigue checks: Easy and Normal only, a gradual decline from 10 to 15
## hands-off minutes, any press (or Settings change) resets it, mouse movement does not,
## the count pauses in Settings, nothing shows on screen, and the log records it.
var console: Control
var c: Control
var checks := 0
var failures := 0
var events: Array = []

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

func fresh(difficulty: int) -> void:
	c.difficulty = difficulty
	c.auto_spawn = false
	c.reset_battle()
	c.safe_remaining = 0.0

func _run() -> void:
	console = load("res://scenes/RadarConsole.tscn").instantiate()
	console.settings_file = "user://fatigue112_settings.cfg"
	console.high_score_file = "user://fatigue112_scores.json"
	console.quit_dry_run = true
	console.shell_dry_run = true
	c = console.get_node("CenterContainer/Dome/Contacts")
	c.klaxon_enabled = false
	c.arrival_sound_enabled = false
	c.launch_sound_enabled = false
	root.add_child(console)
	await frames(3)
	c.set_process(false)
	c.battle_event.connect(func(text: String) -> void: events.append(text))

	check(c.fatigue_enabled and is_equal_approx(c.fatigue_start_seconds, 600.0) and is_equal_approx(c.fatigue_ramp_seconds, 300.0), "Fatigue starts at 10 hands-off minutes and reaches full strength at 15")

	# Gradual, steady decline on Easy and Normal; none on Hard.
	for difficulty in [0, 1]:
		fresh(difficulty)
		c.hands_off_seconds = 599.0
		var before: float = c.fatigue_level()
		c.hands_off_seconds = 675.0
		var quarter: float = c.fatigue_level()
		c.hands_off_seconds = 750.0
		var half: float = c.fatigue_level()
		c.hands_off_seconds = 900.0
		var full: float = c.fatigue_level()
		c.hands_off_seconds = 3000.0
		var later: float = c.fatigue_level()
		check(before == 0.0 and is_equal_approx(quarter, 0.25) and is_equal_approx(half, 0.5) and full == 1.0 and later == 1.0, "Difficulty %d: steady decline from 10 to 15 minutes (%.2f %.2f %.2f %.2f)" % [difficulty, before, quarter, half, full])
	fresh(2)
	c.hands_off_seconds = 2000.0
	check(c.fatigue_level() == 0.0, "Hard: no fatigue")

	# The count follows battle time and pauses when the battle is not running.
	fresh(0)
	for _i in range(60):
		c._process(0.5)
	check(is_equal_approx(c.hands_off_seconds, 30.0), "Hands-off time follows battle time (%.1f)" % c.hands_off_seconds)
	c.set_process(true)
	console.open_settings()
	await frames(30)
	var during: float = c.hands_off_seconds
	await frames(30)
	check(is_equal_approx(c.hands_off_seconds, during), "Hands-off time pauses while Settings is open")
	console.close_settings()
	await frames(2)
	c.set_process(false)

	# Presses reset it; mouse movement and key echo do not.
	fresh(1)
	c.hands_off_seconds = 700.0
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(40, 10)
	console._input(motion)
	check(is_equal_approx(c.hands_off_seconds, 700.0), "Mouse movement alone does not reset it")
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_X
	stick.axis_value = 0.9
	console._input(stick)
	check(is_equal_approx(c.hands_off_seconds, 700.0), "Controller stick movement alone does not reset it")
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	console._input(release)
	check(is_equal_approx(c.hands_off_seconds, 700.0), "A button release alone does not reset it")
	var kinds := {}
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	kinds["key"] = key
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	kinds["mouse button"] = click
	var tap := InputEventScreenTouch.new()
	tap.pressed = true
	kinds["screen tap"] = tap
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_A
	pad.pressed = true
	kinds["controller button"] = pad
	for name in kinds:
		c.hands_off_seconds = 700.0
		console._input(kinds[name])
		check(c.hands_off_seconds == 0.0 and c.fatigue_level() == 0.0, "A %s press puts the automatic systems back to full strength" % name)
	c.hands_off_seconds = 700.0
	var echo := InputEventKey.new()
	echo.keycode = KEY_SPACE
	echo.pressed = true
	echo.echo = true
	console._input(echo)
	check(is_equal_approx(c.hands_off_seconds, 700.0), "A held key repeating does not count as new presses")
	c.hands_off_seconds = 700.0
	console._on_settings_changed(console.settings.duplicate(true))
	check(c.hands_off_seconds == 0.0, "A Settings change counts as a press")

	# Log only: fatigue start and reset are logged; nothing on screen.
	fresh(1)
	c.auto_defense_battery = true
	events.clear()
	c.hands_off_seconds = 650.0
	var status_before: String = c.status_message
	c._update_automation()
	check(events.size() == 1 and String(events[0]).begins_with("hands-off fatigue starts"), "Session log records when fatigue starts (%s)" % str(events))
	check(c.status_message == status_before and not c.status_message.contains("FATIGUE"), "Nothing about fatigue appears on screen")
	c._update_automation()
	check(events.size() == 1, "Fatigue start is logged once")
	c.note_player_press()
	check(events.size() == 2 and String(events[1]).begins_with("hands-off fatigue reset"), "Session log records the reset")
	c.note_player_press()
	check(events.size() == 2, "Presses without fatigue are not logged")
	var visible_text := _all_visible_text(console)
	check(not visible_text.contains("FATIGUE") and not visible_text.contains("HANDS-OFF"), "No fatigue text anywhere on screen")
	c.auto_defense_battery = false

	# Auto Rapid Repair and Auto JUMP stop during fatigue; they work again after a press.
	fresh(0)
	c.auto_rapid_repair = true
	c.repair_charges = 2
	c.hull = c.max_hull * 0.3
	c.hands_off_seconds = 700.0
	check(not c._update_auto_repair(), "Auto Rapid Repair stops during fatigue")
	c.note_player_press()
	check(c._update_auto_repair(), "Auto Rapid Repair works again after a press")
	c.auto_rapid_repair = false
	fresh(0)
	c.auto_jump = true
	c.score = 100000
	c.hull = c.max_hull * 0.05
	c.jump_recharge_remaining = 0.0
	c.hands_off_seconds = 700.0
	check(not c._update_auto_jump(), "Auto JUMP stops during fatigue")
	c.note_player_press()
	var jumped: bool = c._update_auto_jump()
	check(jumped or not c.can_jump(), "Auto JUMP works again after a press")
	c.auto_jump = false

	# Defense Shield reacts later: with full fatigue it waits the delay before firing.
	fresh(1)
	c.auto_defense_battery = true
	c.hands_off_seconds = 900.0
	var missile_id: String = c._new_id("M")
	c.contacts.append({"id": missile_id, "kind": "missile", "faction": "hostile", "position": c.own_ship_position + Vector3(0, 0.12, 0), "age": 0.0})
	c._update_automation()
	check(not c.prox_active, "Full fatigue: the Defense Shield does not react at once")
	c.battle_time += c.fatigue_shield_delay + 0.1
	c._update_automation()
	check(c.prox_active or not c.can_fire_battery(), "Full fatigue: the Defense Shield reacts after the delay")
	c.set_prox_defense(false)
	fresh(1)
	c.auto_defense_battery = true
	c.contacts.append({"id": c._new_id("M"), "kind": "missile", "faction": "hostile", "position": c.own_ship_position + Vector3(0, 0.12, 0), "age": 0.0})
	c._update_automation()
	check(c.prox_active, "No fatigue: the Defense Shield reacts at once, as in 1.1.1")
	c.set_prox_defense(false)
	c.auto_defense_battery = false

	# Fewer Interceptors per automatic launch decision at full fatigue.
	fresh(1)
	c.auto_launch_interceptors = true
	for _i in range(6):
		c.contacts.append({"id": c._new_id("D"), "kind": "drone", "faction": "hostile", "position": Vector3(0.2, 0.5, 0.0), "age": 0.0, "velocity": Vector3.ZERO, "health": 1})
	c.hands_off_seconds = 900.0
	c._auto_launch_interceptors()
	var first_wave: int = c.interceptors_on_patrol()
	c._auto_launch_interceptors()
	check(c.interceptors_on_patrol() == first_wave, "Full fatigue: the next automatic launch waits")
	fresh(1)
	for _i in range(6):
		c.contacts.append({"id": c._new_id("D"), "kind": "drone", "faction": "hostile", "position": Vector3(0.2, 0.5, 0.0), "age": 0.0, "velocity": Vector3.ZERO, "health": 1})
	for _i in range(12):
		c.interceptor_waits.clear()
		c._auto_launch_interceptors()
	var normal_count: int = c.interceptors_on_patrol()
	fresh(1)
	for _i in range(6):
		c.contacts.append({"id": c._new_id("D"), "kind": "drone", "faction": "hostile", "position": Vector3(0.2, 0.5, 0.0), "age": 0.0, "velocity": Vector3.ZERO, "health": 1})
	c.hands_off_seconds = 900.0
	for _i in range(12):
		c.interceptor_waits.clear()
		c.fatigue_next_launch_time = 0.0
		c._auto_launch_interceptors()
	check(c.interceptors_on_patrol() < normal_count, "Full fatigue: automatic launches send fewer Interceptors (%d vs %d)" % [c.interceptors_on_patrol(), normal_count])
	c.auto_launch_interceptors = false

	# A new battle starts fresh.
	c.hands_off_seconds = 800.0
	c.reset_battle()
	check(c.hands_off_seconds == 0.0 and c.fatigue_level() == 0.0, "A new battle starts with no fatigue")

	print("FATIGUE112_RESULT checks=%d failures=%d" % [checks, failures])
	console.queue_free()
	await frames(3)
	quit(0 if failures == 0 else 1)

func _all_visible_text(node: Node) -> String:
	var text := ""
	if node is Label and node.is_visible_in_tree():
		text += String(node.text).to_upper() + "\n"
	elif node is Button and node.is_visible_in_tree():
		text += String(node.text).to_upper() + "\n"
	for child in node.get_children():
		text += _all_visible_text(child)
	return text
