extends SceneTree
## 1.2.1 checks: a battle played in Spanish shows no English words outside the kept-English
## list. Every piece of text the game asks to translate while it plays (radar labels, status
## bar, hack alert box, right panel, the box between waves, top counters, buttons) is
## recorded as it is shown, and any word that only exists in the English phrases fails.
## 1.2.0 showed some alerts in English because the code joined or wrapped the English
## before looking up the Spanish. Also checks the phrases fixed in 1.2.1 one by one, the
## shorter radar labels and right panel lines, and that English is unchanged.
const Language = preload("res://scripts/Language.gd")
var console: Node
var c: Control
var checks := 0
var failures := 0
## Shown in English on purpose in Spanish (the game title, AEGIS, EMP, FIREWALL, the
## language names, and BREACHER, which the Spanish phrases keep). NAV and HOLD are two of
## the decorative panel tabs (TRK 02, SYS NOM, NAV, TRACKS 12, FILTER, HOLD), kept in
## English as panel decoration since 1.2.0.
const KEPT_ENGLISH := ["STELLAR", "DEFENSE", "CONSOLE", "AEGIS", "EMP", "FIREWALL", "ENGLISH", "BREACHER", "BREACHERS", "RTB", "NAV", "HOLD"]

## Wraps the game's Spanish and records every text as it comes back for the screen.
class RecordingSpanish extends Translation:
	var inner: Translation
	var seen := {}
	func _get_message(src_message: StringName, context: StringName) -> StringName:
		var out: StringName = inner.get_message(src_message, context)
		seen[String(out) if String(out) != "" else String(src_message)] = true
		return out
	func _get_plural_message(src_message: StringName, src_plural_message: StringName, n: int, context: StringName) -> StringName:
		return _get_message(src_message, context)

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS ", label)
	else:
		failures += 1
		push_error("FAIL " + label)

var word_rx := RegEx.create_from_string("[A-ZÁÉÍÓÚÜÑ]{3,}")

func words(text: String) -> Array:
	var out := []
	for m in word_rx.search_all(text.to_upper()):
		out.append(m.get_string())
	return out

## Words found only in the English phrases (never in any Spanish phrase).
func english_only_words() -> Dictionary:
	var phrases := Language.read_phrases()
	var english := {}
	var spanish := {}
	for key in phrases:
		var k: String = key
		if k.begins_with("@") and k.find(":") > 1:
			k = k.substr(k.find(":") + 1)
		for w in words(k):
			english[w] = true
		for w in words(str(phrases[key])):
			spanish[w] = true
	var out := {}
	for w in english:
		if not spanish.has(w) and not w in KEPT_ENGLISH:
			out[w] = true
	return out

func english_in(texts: Array, only: Dictionary) -> Dictionary:
	var found := {}
	for t in texts:
		for w in words(str(t)):
			if only.has(w):
				found[str(t).replace("\n", " / ")] = true
	return found

func redraw() -> void:
	for n in [c, console.get_node("ConsoleFrame")] + console.find_children("*Status*", "Control", true, false):
		n.queue_redraw()

func _run() -> void:
	for i in range(3):
		await process_frame
	var only := english_only_words()
	check(only.size() > 100 and only.has("HULL") and only.has("CARRIER") and not only.has("AEGIS"), "English-only word list is built from the phrases (%d words)" % only.size())
	var tag := str(OS.get_process_id())
	# The game starts in Spanish, as on a Spanish computer.
	var saved := ConfigFile.new()
	saved.set_value("settings", "language", "es")
	saved.save("user://sb121_%s.cfg" % tag)
	console = load("res://scenes/RadarConsole.tscn").instantiate()
	console.settings_file = "user://sb121_%s.cfg" % tag
	console.high_score_file = "user://sb121_%s.json" % tag
	console.controller_file = "user://sb121_pad_%s.cfg" % tag
	console.quit_dry_run = true
	console.shell_dry_run = true
	console.session_log_enabled = false
	c = console.get_node("CenterContainer/Dome/Contacts")
	c.klaxon_enabled = false
	c.arrival_sound_enabled = false
	c.launch_sound_enabled = false
	root.add_child(console)
	console.updater.api_url = "http://127.0.0.1:9/x"
	await process_frame
	Language.apply("es")
	var real: Translation = Language.spanish_translation()
	var rec := RecordingSpanish.new()
	rec.locale = "es"
	rec.inner = real
	TranslationServer.remove_translation(real)
	TranslationServer.add_translation(rec)
	TranslationServer.set_locale("es")
	check(c.tr("SETTINGS") == "AJUSTES", "The game is in Spanish")

	# ---- A whole battle in Spanish ----
	c.set_process(false)
	c.difficulty = 1
	c.auto_defense_battery = true
	c.auto_firewall = true
	c.auto_launch_interceptors = true
	c.auto_launch_gunships = true
	c.auto_rapid_repair = true
	var all_seen := {}
	var waves := 0
	for seed in [3]:
		c.rng.seed = seed
		c.reset_battle()
		for sec in range(0, int(OS.get_environment("SB_SECS")) if OS.get_environment("SB_SECS") != "" else 720, 2):
			for k in range(20):
				c._process(0.1)
			c.hull = maxf(c.hull, 70.0)
			if c.missile_bonus_offer_open and console.has_method("_drop_bonus_pick"):
				c.missile_bonus_offer_open = false
				console._drop_bonus_pick()
			if c.can_launch_stealth() and sec % 30 == 0:
				c.launch_stealth()
			waves = maxi(waves, c.wave)
			redraw()
			await process_frame
	for t in rec.seen:
		all_seen[t] = true
	print("battle reached wave %d, %d different texts shown" % [waves, all_seen.size()])
	check(waves >= 4, "The Spanish battle reaches wave 4 or later (wave %d)" % waves)
	check(all_seen.size() > 150, "Many different texts were shown (%d)" % all_seen.size())
	var leaks := english_in(all_seen.keys(), only)
	check(leaks.is_empty(), "No English words on screen in the Spanish battle %s" % str(leaks.keys()))

	# ---- The phrases fixed in 1.2.1, one by one ----
	rec.seen.clear()
	var shown := []
	# Hack alert box: wrapped line by line, then drawn.
	var breacher := {"id": "B1", "kind": "breacher", "faction": "hostile", "phase": "hacking", "position": Vector3(0, 0.3, 0.2), "hack_remaining": 5.0, "health": 3, "age": 5.0}
	c.contacts.clear()
	c.contacts.append(breacher)
	c.firewall_active = true
	shown.append(c.hacking_warning())
	breacher.phase = "draining"
	shown.append(c.hacking_warning())
	c.firewall_active = false
	shown.append(c.hacking_warning())
	breacher.phase = "approach"
	shown.append(c.hacking_warning())
	for s in shown.duplicate():
		for line in str(s).split("\n"):
			shown.append(c.tr(line))
	check(c.hacking_warning().contains("BREACHER ACERCÁNDOSE"), "BREACHER APPROACHING line is Spanish")
	c.contacts.clear()
	# Status bar.
	shown.append(c.tr(c.tr("MISSILE HIT") + c.tr(" | HULL %d / %d") % [50, 100]))
	c.missile_bonus_offer_waiting = false
	c.wave_phase = "assault"
	c._offer_missile_bonus("RAPID", false)
	shown.append(c.tr(c.status_message))
	check(c.status_message.begins_with("MISIL DOBLE GANADO"), "Missile earned line is Spanish (%s)" % c.status_message)
	c.missile_bonus_offer_waiting = false
	# Wave announcement with a Siege Ship and a wave trait.
	c.upcoming_trait = "MISSILE BARRAGE"
	var major := -1
	for w in range(1, 30):
		c.wave = w
		if c.is_major_wave():
			major = w
			break
	c._start_wave(major if major > 0 else 5)
	shown.append(c.tr(c.status_message))
	check(c.status_message.contains("ANDANADA DE MISILES") and c.status_message.contains("LOS MISILES SE LANZAN"), "Wave trait and its description are Spanish (%s)" % c.status_message)
	shown.append(c.tr(c.wave_detail_line()))
	# Between waves: right panel NEXT line, the box's NEXT line and SYSTEMS BONUS.
	c.wave_phase = "rest"
	c.wave_next_phase = "assault"
	c.upcoming_trait = "ESCORT"
	c.last_bonus_label = "EXTRA GUNSHIP"
	c.rest_after_protect = false
	c.rest_after_sweep = false
	shown.append(c.tr(c.wave_detail_line()))
	check(c.wave_detail_line().begins_with("SIGUE  "), "Right panel NEXT line is Spanish (%s)" % c.wave_detail_line())
	for line in c.rest_tally_lines():
		shown.append(c.tr(line))
	check(str(c.rest_tally_lines()).contains("BONIFICACIÓN DE SISTEMAS  CAÑONERA EXTRA") and str(c.rest_tally_lines()).contains("ESCOLTA"), "Box between waves is Spanish %s" % str(c.rest_tally_lines()))
	c.rest_after_sweep = true
	for line in c.rest_tally_lines():
		shown.append(c.tr(line))
	c.rest_after_sweep = false
	c.wave_next_phase = "protect"
	shown.append(c.tr(c.wave_detail_line()))
	var fixed_leaks := english_in(shown + rec.seen.keys(), only)
	check(fixed_leaks.is_empty(), "The 1.2.1 alert phrases show no English %s" % str(fixed_leaks.keys()))
	check(c.tr("INTRUSION") + " / " + c.tr("DETECTION") == "INTRUSIÓN / DETECTADA", "INTRUSION DETECTION reads INTRUSIÓN / DETECTADA")

	# ---- Shorter radar labels and right panel lines ----
	var carrier := {"id": "U1", "kind": "carrier", "faction": "hostile", "hits_remaining": 10.0, "max_hits": 10.0}
	var drone := {"id": "D1", "kind": "drone", "faction": "hostile"}
	var drain := {"id": "B2", "kind": "breacher", "faction": "hostile", "phase": "draining"}
	check(c.tr(c.contact_tag(carrier)) == "PORTANAVES 100%", "Spanish carrier radar label is PORTANAVES 100%")
	check(c.contact_font_size("carrier") == 14, "Spanish carrier radar label is size 14")
	check(c.tr(c.contact_tag(drone)) == "DRON", "Spanish drone radar label is DRON")
	check(c.tr(c.contact_tag(drain)) == "DRENAJE", "Spanish Hull Drain radar label is DRENAJE")
	check(c.tr("ENEMY CARRIER") == "PORTANAVES ENEMIGO" and c.tr("HULL DRAIN") == "DRENAJE DEL CASCO" and c.tr("ATTACK DRONE") == "DRON DE ATAQUE", "Full Spanish names are kept outside the radar labels")
	check(c.tr("ENEMY CARRIER %d%%") % 50 == "PORTANAVES ENEMIGO 50%", "ENEMY CARRIER %d%% keeps its full Spanish elsewhere")
	check(c.tr("SET %d  |  ENEMY CARRIERS LEFT %d") % [2, 3] == "SERIE 2  |  PORTANAVES: 3", "Right panel: PORTANAVES: n")
	check(c.tr("ATTACK DRONES LEFT %d  |  INTERCEPTORS %d") % [4, 5] == "DRONES: 4  |  INTERCEPTORES: 5", "Right panel: DRONES: n | INTERCEPTORES: n")

	# ---- English ----
	TranslationServer.set_locale("en")
	check(c.tr(c.contact_tag(carrier)) == "ENEMY CARRIER 100%", "English carrier radar label is unchanged")
	check(c.contact_font_size("carrier") == 13, "English carrier radar label is one size smaller (13)")
	check(c.contact_font_size("siege_ship") == 18 and c.contact_font_size("unknown") == 14, "Siege Ship and IDENTIFYING label sizes are unchanged")
	check(c.tr(c.contact_tag(drone)) == "DRONE", "English drone radar label is DRONE")
	check(c.tr(c.contact_tag(drain)) == "HULL DRAIN", "English Hull Drain radar label is unchanged")
	TranslationServer.remove_translation(rec)
	TranslationServer.add_translation(real)
	print("SB121_RESULT checks=%d failures=%d" % [checks, failures])
	console.free()
	quit(1 if failures > 0 else 0)
