extends RefCounted
## 1.2.0: game language. English and Spanish (neutral Latin American).
## The Settings choice (SYSTEM tab, LANGUAGE row) is AUTOMATIC, ENGLISH or ESPAÑOL.
## AUTOMATIC follows the computer's language: any Spanish setting (es, es_MX, es_ES,
## es_US and so on) starts in Spanish; anything else starts in English. A choice made
## in Settings is saved and wins over the computer's setting.
##
## The Spanish phrases live in assets/lang/spanish.tsv: one phrase per line, the English
## text, a tab, then the Spanish text. "\n" stands for a line break. A phrase with no
## Spanish falls back to English. A line whose English starts with "@radar:" is a
## phrase used only on the radar labels (1.2.1), so it can be shorter there. English
## text is the key, so saved settings, high scores and controller buttons never store
## translated words.

const CHOICES := ["auto", "en", "es"]
const SPANISH_FILE := "res://assets/lang/spanish.tsv"
## For checks and captures: SDC_LANGUAGE=es (or en) stands in for the computer's setting.
const TEST_ENV := "SDC_LANGUAGE"

static var _spanish: Translation = null

## Settings value cleaned to one of CHOICES (anything else is AUTOMATIC).
static func clean_choice(value) -> String:
	return str(value) if typeof(value) == TYPE_STRING and str(value) in CHOICES else "auto"

## The computer's language, e.g. "es_MX" or "en_US".
static func system_locale() -> String:
	var forced := OS.get_environment(TEST_ENV)
	return forced if forced != "" else OS.get_locale()

static func is_spanish_locale(locale: String) -> bool:
	var lang := locale.strip_edges().to_lower().replace("-", "_")
	return lang == "es" or lang.begins_with("es_")

## "es" or "en" for a Settings choice and a computer language.
static func resolve(choice: String, locale: String = "") -> String:
	var c := clean_choice(choice)
	if c != "auto":
		return c
	return "es" if is_spanish_locale(system_locale() if locale == "" else locale) else "en"

## Reads spanish.tsv. Returns {english: spanish}; lines without Spanish are left out.
static func read_phrases(path: String = SPANISH_FILE) -> Dictionary:
	var out := {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("Spanish phrases not found: %s" % path)
		return out
	while not file.eof_reached():
		var line := file.get_line()
		if line.is_empty() or line.begins_with("#"):
			continue
		var tab := line.find("\t")
		if tab <= 0:
			continue
		var english := line.substr(0, tab).replace("\\n", "\n").replace("\\t", "\t")
		var spanish := line.substr(tab + 1).replace("\\n", "\n").replace("\\t", "\t")
		if spanish.strip_edges() != "":
			out[english] = spanish
	return out

static func spanish_translation() -> Translation:
	if _spanish == null:
		_spanish = Translation.new()
		_spanish.locale = "es"
		var phrases := read_phrases()
		for english in phrases:
			# 1.2.1: "@radar:TEXT" is TEXT used only in one place (the radar labels), so
			# it can have its own, shorter Spanish. Code asks for it with tr(TEXT, "radar").
			var context := ""
			var key: String = english
			if key.begins_with("@") and key.find(":") > 1:
				context = key.substr(1, key.find(":") - 1)
				key = key.substr(key.find(":") + 1)
			_spanish.add_message(key, phrases[english], context)
		TranslationServer.add_translation(_spanish)
	return _spanish

## Switches the whole game to the language for this choice. Returns "es" or "en".
static func apply(choice: String) -> String:
	var lang := resolve(choice)
	spanish_translation()
	TranslationServer.set_locale(lang)
	return lang

static func current() -> String:
	return "es" if TranslationServer.get_locale().begins_with("es") else "en"

## Translate from code that is not a node (static functions, RefCounted scripts).
static func t(text: String) -> String:
	return TranslationServer.translate(text)
