extends SceneTree
## 1.2.1 checks: Enemy Carrier radar labels do not overlap each other in either language,
## for 2 to 6 carriers in 500 seeded placements each (option B: Spanish PORTANAVES %d%%
## at size 14, English ENEMY CARRIER %d%% at size 13). Carrier positions are unchanged:
## _capital_boxes() still spaces them with the older, shorter name.
const Language = preload("res://scripts/Language.gd")
var c
var checks := 0
var failures := 0
const SEEDS := 500

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS ", label)
	else:
		failures += 1
		push_error("FAIL " + label)

## The label's box as drawn by _draw_contact (capital letters: cap height).
func label_rect(k: Dictionary) -> Rect2:
	var font := ThemeDB.fallback_font
	var pr: Dictionary = c.projection(k.position)
	var ms: float = pr.scale * c.size_for_kind("carrier")
	var fs: int = c.contact_font_size("carrier")
	var w: float = font.get_string_size(c.tr(c.contact_tag(k)), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	return Rect2(pr.point + Vector2(-w * 0.5, 29.0 * ms - fs * 0.74), Vector2(w, fs * 0.76))

func place(n: int, seed: int) -> Array:
	c.rng.seed = seed
	c.contacts.clear()
	var spots := []
	for i in range(n):
		var p: Vector3 = c._place_capital()
		if p == Vector3.INF:
			break
		spots.append(p)
		c.contacts.append({"id": "U%d" % i, "kind": "carrier", "faction": "hostile", "position": p, "start": p, "finish": p, "age": 9.0, "hits_remaining": 10, "max_hits": 10, "progress": 1.0})
	return spots

func _run() -> void:
	for i in range(4):
		await process_frame
	var tag := str(OS.get_process_id())
	var console = load("res://scenes/RadarConsole.tscn").instantiate()
	console.settings_file = "user://cl121_%s.cfg" % tag
	console.high_score_file = "user://cl121_%s.json" % tag
	console.controller_file = "user://cl121_pad_%s.cfg" % tag
	console.quit_dry_run = true
	c = console.get_node("CenterContainer/Dome/Contacts")
	c.klaxon_enabled = false
	root.add_child(console)
	console.updater.api_url = "http://127.0.0.1:9/x"
	for i in range(10):
		await process_frame
	c.set_process(false)
	var positions := {}
	for lang in ["es", "en"]:
		Language.apply(lang)
		for size in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
			root.mode = Window.MODE_WINDOWED
			root.borderless = true
			root.min_size = Vector2i.ZERO
			root.size = size
			for i in range(8):
				await process_frame
			for n in [2, 3, 4, 5, 6]:
				var bad := 0
				var worst := 0.0
				var spots_all := []
				for seed in range(SEEDS):
					spots_all.append(place(n, seed))
					var rects := []
					for k in c.contacts:
						rects.append(label_rect(k))
					var hit := false
					for a in range(rects.size()):
						for b in range(a + 1, rects.size()):
							if rects[a].intersects(rects[b]):
								hit = true
								worst = maxf(worst, rects[a].intersection(rects[b]).size.x)
					bad += int(hit)
				var key := "%d" % n
				if positions.has(key):
					check(positions[key] == spots_all, "%s: carrier positions are the same in both languages (%d carriers)" % [lang, n])
				positions[key] = spots_all
				check(bad == 0, "%s %dx%d: no carrier labels overlap with %d carriers (%d of %d placements, worst %.1f px)" % [lang, size.x, size.y, n, bad, SEEDS, worst])
	c.contacts.clear()
	Language.apply("en")
	print("CL121_RESULT checks=%d failures=%d" % [checks, failures])
	console.free()
	quit(1 if failures > 0 else 0)
