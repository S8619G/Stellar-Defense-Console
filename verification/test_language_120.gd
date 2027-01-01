extends SceneTree
## 1.2.0 checks: Spanish (Latin American). Every phrase has Spanish with the same
## placeholders; AUTOMATIC follows the computer (any Spanish setting starts in Spanish,
## anything else in English); a saved choice wins; switching keeps settings, high scores
## and controller buttons; the LANGUAGE row is on the SYSTEM tab as approved; the font
## has the Spanish letters; Settings text in Spanish fits its boxes.
const Language = preload("res://scripts/Language.gd")
const GameSettings = preload("res://scripts/GameSettings.gd")
var console: Node
var checks := 0
var failures := 0
## Shown in English on purpose (2026-12-31: the game title and names that do
## not translate well or would not fit).
const KEPT_ENGLISH := ["STELLAR DEFENSE CONSOLE", "AEGIS", "EMP", "FIREWALL", "ENGLISH", "ESPAÑOL"]

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS ", label)
	else:
		failures += 1
		push_error("FAIL " + label)

func placeholders(text: String) -> Array:
	var rx := RegEx.create_from_string("%[-0-9.]*[sdf%]")
	var out := []
	for m in rx.search_all(text):
		out.append(m.get_string())
	out.sort()
	return out

## True when the text is one of the phrases with its blanks filled in.
func matches_template(text: String, phrases: Dictionary) -> bool:
	for english in phrases:
		if not english.contains("%"):
			continue
		var pattern := "^" + RegEx.create_from_string("([\\\\^$.|?*+()\\[\\]{}])").sub(english, "\\\\$1", true) + "$"
		pattern = RegEx.create_from_string("%[-0-9.]*[sdf]").sub(pattern, ".*", true).replace("%%", "%")
		if RegEx.create_from_string(pattern).search(text) != null:
			return true
	return false

func _run() -> void:
	# ---- The phrase list ----
	var phrases := Language.read_phrases()
	check(phrases.size() >= 550, "Spanish phrase list is loaded (%d phrases)" % phrases.size())
	var bad := []
	for english in phrases:
		if placeholders(english) != placeholders(phrases[english]):
			bad.append(english)
	check(bad.is_empty(), "Every Spanish phrase keeps the same numbers and names to fill in %s" % str(bad))
	var empty := 0
	for english in phrases:
		if str(phrases[english]).strip_edges() == "":
			empty += 1
	check(empty == 0, "No phrase has empty Spanish")
	check(FileAccess.file_exists(Language.SPANISH_FILE), "spanish.tsv is in the project")
	var presets := ConfigFile.new()
	presets.load("res://export_presets.cfg")
	var all_pack := true
	for i in range(4):
		all_pack = all_pack and str(presets.get_value("preset.%d" % i, "include_filter", "")).contains("*.tsv")
	check(all_pack, "All four builds pack spanish.tsv")

	# ---- Choosing the language ----
	for loc in ["es", "es_MX", "es_ES", "es_US", "es_419", "es-AR", "ES_mx"]:
		check(Language.resolve("auto", loc) == "es", "AUTOMATIC on a %s computer is Spanish" % loc)
	for loc in ["en_US", "fr_FR", "pt_BR", "de", "it_IT", "", "est"]:
		check(Language.resolve("auto", loc if loc != "" else "xx") == "en", "AUTOMATIC on a '%s' computer is English" % loc)
	check(Language.resolve("en", "es_MX") == "en", "A saved ENGLISH choice wins over a Spanish computer")
	check(Language.resolve("es", "fr_FR") == "es", "A saved ESPAÑOL choice wins over a French computer")
	check(Language.clean_choice("klingon") == "auto" and Language.clean_choice(3) == "auto", "An unknown saved value is AUTOMATIC")
	check(GameSettings.DEFAULTS.get("language", "") == "auto", "New players start on AUTOMATIC")
	check(GameSettings.clean({"language": "es"}).language == "es" and GameSettings.clean({"language": "zz"}).language == "auto", "Saved language is checked when loaded")
	var reset := GameSettings.reset_all(GameSettings.clean({"language": "es", "difficulty": 2}))
	check(reset.language == "es" and reset.difficulty == 1, "DEFAULTS keeps the language, resets the rest")
	var no_remember := GameSettings.startup(GameSettings.clean({"language": "es", "remember_settings": false, "difficulty": 2}))
	check(no_remember.language == "es", "REMEMBER SETTINGS OFF still keeps the language")

	# ---- The letters ----
	var font := ThemeDB.fallback_font
	var missing := ""
	for ch in "ÁÉÍÓÚÜÑáéíóúüñ¿¡":
		if not font.has_char(ch.unicode_at(0)):
			missing += ch
	check(missing == "", "The game font has every Spanish letter (missing: '%s')" % missing)

	# ---- Kept English ----
	Language.apply("es")
	for word in KEPT_ENGLISH:
		check(TranslationServer.translate(word) == word, "%s stays in English" % word)
	check(TranslationServer.translate("SETTINGS") == "AJUSTES" and TranslationServer.translate("LAUNCH INTERCEPTORS") != "LAUNCH INTERCEPTORS", "Spanish words are used")
	Language.apply("en")
	check(TranslationServer.translate("SETTINGS") == "SETTINGS", "English stays English")

	# ---- In the game ----
	var tag := str(OS.get_process_id())
	var settings_path := "user://lang120_settings_%s.cfg" % tag
	var scores_path := "user://lang120_scores_%s.json" % tag
	var pad_path := "user://lang120_pad_%s.cfg" % tag
	var saved := ConfigFile.new()
	saved.set_value("settings", "difficulty", 2)
	saved.set_value("settings", "effects_volume", 35)
	saved.set_value("settings", "auto_firewall", true)
	saved.save(settings_path)
	var scores_text := "{\"scores\":[{\"initials\":\"ABC\",\"score\":1234,\"wave\":3,\"difficulty\":\"H\"}],\"last_initials\":\"ABC\"}"
	var f := FileAccess.open(scores_path, FileAccess.WRITE)
	f.store_string(scores_text)
	f.close()
	console = load("res://scenes/RadarConsole.tscn").instantiate()
	console.settings_file = settings_path
	console.high_score_file = scores_path
	console.controller_file = pad_path
	console.session_log_enabled = false
	root.add_child(console)
	console.set_process(false)
	await process_frame
	var forced := OS.get_environment(Language.TEST_ENV)
	var expect := "es" if Language.is_spanish_locale(forced if forced != "" else OS.get_locale()) else "en"
	check(Language.current() == expect, "The game starts in the computer's language (%s)" % expect)
	var before: Dictionary = console.settings.duplicate()
	var pad_before := FileAccess.get_file_as_string(pad_path)
	var panel: Control = console.settings_panel
	console.toggle_settings()
	await process_frame
	check(panel.visible, "Settings opens")
	var auto_b: Button = panel.find_child("LanguageAutoButton", true, false)
	var en_b: Button = panel.find_child("LanguageEnglishButton", true, false)
	var es_b: Button = panel.find_child("LanguageSpanishButton", true, false)
	check(auto_b != null and en_b != null and es_b != null, "LANGUAGE row has AUTOMATIC, ENGLISH and ESPAÑOL")
	if auto_b and en_b and es_b:
		check(auto_b.get_parent() == panel.pages[1] and es_b.get_parent() == panel.pages[1], "LANGUAGE row is on the SYSTEM tab")
		check(auto_b.position == Vector2(320, 612) and en_b.position == Vector2(488, 612) and es_b.position == Vector2(656, 612)
			and es_b.size == Vector2(160, 56), "LANGUAGE buttons sit under REMEMBER SETTINGS as approved")
		check(auto_b.button_pressed and not es_b.button_pressed, "AUTOMATIC is chosen at first")
		check(en_b.text == "ENGLISH" and es_b.text == "ESPAÑOL" and en_b.auto_translate_mode == Node.AUTO_TRANSLATE_MODE_DISABLED
			and es_b.auto_translate_mode == Node.AUTO_TRANSLATE_MODE_DISABLED, "ENGLISH and ESPAÑOL are always shown in their own language")
		var note: Label = panel.find_child("LanguageNote", true, false)
		check(note != null and note.position.y > 612 and note.position.y + 24 <= 690, "LANGUAGE note sits above the bottom line")
		# Every Settings word has Spanish (or is kept in English on purpose).
		var untranslated := []
		for page in panel.pages:
			for node in page.find_children("*", "", true, false):
				var t := ""
				if node is Button or node is Label:
					t = node.text
				if t == "" or t in KEPT_ENGLISH or t.is_valid_float() or t.begins_with("VERSION ") or not t.to_upper() == t and t.length() < 3:
					continue
				if node.auto_translate_mode == Node.AUTO_TRANSLATE_MODE_DISABLED:
					continue
				if RegEx.create_from_string("[A-Za-z]").search(t) == null:
					continue
				if t.begins_with("-  "):
					t = t.substr(3)
				if not phrases.has(t) and RegEx.create_from_string("[0-9]").search(t) == null and not matches_template(t, phrases):
					untranslated.append(t)
		check(untranslated.is_empty(), "Every Settings word has Spanish %s" % str(untranslated))
		es_b.emit_signal("pressed")
		es_b.button_pressed = true
		await process_frame
		check(Language.current() == "es" and console.settings.language == "es", "Pressing ESPAÑOL switches the game to Spanish")
		var file := ConfigFile.new()
		file.load(settings_path)
		check(str(file.get_value("settings", "language", "")) == "es", "The choice is saved")
		var same := true
		for key in before:
			if key != "language" and console.settings.get(key) != before[key]:
				same = false
		check(same and console.settings.difficulty == 2 and console.settings.effects_volume == 35 and console.settings.auto_firewall, "Switching keeps every other setting")
		check(FileAccess.get_file_as_string(scores_path) == scores_text, "Switching leaves the high scores alone")
		check(FileAccess.get_file_as_string(pad_path) == pad_before, "Switching leaves the controller buttons alone")
		check(str(file.get_value("settings", "difficulty", -1)) == "2", "Saved settings still use English names and numbers")
		check(console.tr("SETTINGS") == "AJUSTES" and auto_b.text == "AUTOMATIC", "Buttons keep English inside and show Spanish")
		# Spanish Settings text fits its boxes.
		var too_long := []
		for page in panel.pages:
			for node in page.find_children("*", "", true, false):
				if node is Button:
					var b := node as Button
					var fs := b.get_theme_font_size("font_size")
					for line in console.tr(b.text).split("\n"):
						if b.get_theme_font("font").get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > b.size.x - 8.0:
							too_long.append("%s (%d > %d)" % [line, b.get_theme_font("font").get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x, b.size.x - 8.0])
				elif node is Label:
					var l := node as Label
					if l.autowrap_mode != TextServer.AUTOWRAP_OFF or l.size.x <= 0.0 or l.text == "":
						continue
					var lfs := l.get_theme_font_size("font_size")
					for line in console.tr(l.text).split("\n"):
						if l.get_theme_font("font").get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, lfs).x > l.size.x + 2.0:
							too_long.append("%s (%d > %d at x %d)" % [line, l.get_theme_font("font").get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, lfs).x, l.size.x, l.position.x])
		check(too_long.is_empty(), "Spanish Settings text fits its buttons and labels %s" % str(too_long))
		# Navigation box: every star, body and note stays inside it.
		var frame: Control = console.get_node("ConsoleFrame")
		var nav_font := ThemeDB.fallback_font
		var nav_k: float = frame._frame_scale()
		var nav_poly: PackedVector2Array = frame.nav_box_poly()
		var nav_room: float = nav_poly[0].x - nav_poly[2].x - 13.0 * nav_k
		var nav_fs := maxi(8, int(round(10.5 * nav_k)))
		var nav_texts := [console.tr("NAV DATA  |  JUMP %d") % 99]
		for n in frame.NAV_STARS:
			nav_texts.append(console.tr("STAR  %s  %.1f LY") % [console.tr(n), 9.9])
		for n in frame.NAV_BODIES:
			nav_texts.append(console.tr("NEAREST  %s  %.1f AU") % [console.tr(n), 5.9])
		for n in frame.NAV_NOTES:
			nav_texts.append(console.tr(n))
		var nav_long := []
		for n in nav_texts:
			var nfs: int = frame.fit_font_size(n, nav_fs, nav_room)
			if nav_font.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x > nav_room:
				nav_long.append(n)
		check(nav_long.is_empty(), "Spanish navigation lines stay inside their box %s" % str(nav_long))
		# Controller help lines end above the divider (y 770).
		var pad_panel = console.controller_panel
		pad_panel.refresh()
		await process_frame
		var hint: Label = pad_panel.hint_label
		var hint_fs := hint.get_theme_font_size("font_size")
		var hint_h: float = pad_panel.hint_height(hint.get_theme_font("font"), hint_fs, float(hint.get_theme_constant("line_spacing")))
		check(hint.position.y + hint_h <= 768.0 and hint_fs >= 13, "Spanish controller help stays above the divider (size %d, height %.0f)" % [hint_fs, hint_h])
		en_b.emit_signal("pressed")
		await process_frame
		check(Language.current() == "en" and console.settings.language == "en", "Pressing ENGLISH switches back")
		auto_b.emit_signal("pressed")
		await process_frame
		check(console.settings.language == "auto" and Language.current() == expect, "AUTOMATIC follows the computer again")
	console.free()
	console = null
	for p in [settings_path, scores_path, pad_path]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	Language.apply("auto")
	print("LANG120_RESULT checks=%d failures=%d" % [checks, failures])
	await create_timer(0.2).timeout
	call_deferred("quit", 0 if failures == 0 else 1)
