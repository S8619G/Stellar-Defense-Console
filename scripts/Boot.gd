extends Control
## 1.1.2 (Stephen 2026-10-27, held from 1.1.1): the first scene. It grows the window to its playing size
## straight away and shows the splash there while the console loads in the background, so
## the splash appears at full size from the start instead of jumping from the starting
## window to the large one. The console then continues the same splash (and the quiet
## update check) without a visible change.

const CONSOLE_SCENE := "res://scenes/RadarConsole.tscn"
## Same share of the screen as RadarConsole.window_screen_fraction (checked by test_sdc_111).
const WINDOW_SCREEN_FRACTION := 0.85
## Frames the boot splash stays over the console, until the console's own splash is up.
const HANDOVER_FRAMES := 3

var splash_layer: CanvasLayer
var console: Node
var _threaded := false
var _handover_left := -1

## The window size for a usable screen area: the same rule as RadarConsole.window_size_for.
static func window_size_for(usable: Vector2i, fraction: float) -> Vector2i:
	var room := Vector2(usable) * clampf(fraction, 0.5, 1.0)
	var width := minf(room.x, room.y * 16.0 / 9.0)
	return Vector2i(maxi(640, roundi(width)), maxi(360, roundi(width * 9.0 / 16.0)))

func _ready() -> void:
	fit_window()
	_build_splash()
	_threaded = ResourceLoader.load_threaded_request(CONSOLE_SCENE) == OK

## Grows the window to its playing size, centred, as early as the game can.
func fit_window() -> Vector2i:
	if DisplayServer.get_name() == "headless":
		return Vector2i.ZERO
	if Engine.has_method("is_embedded_in_editor") and Engine.call("is_embedded_in_editor"):
		return Vector2i.ZERO
	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		return Vector2i.ZERO
	var usable := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	if usable.size.x <= 0 or usable.size.y <= 0:
		return Vector2i.ZERO
	var target := window_size_for(usable.size, WINDOW_SCREEN_FRACTION)
	DisplayServer.window_set_size(target)
	DisplayServer.window_set_position(usable.position + (usable.size - target) / 2)
	return target

## The same picture, placement and black background as the console's startup splash.
func _build_splash() -> void:
	splash_layer = CanvasLayer.new()
	splash_layer.name = "BootSplashLayer"
	splash_layer.layer = 100
	var black := ColorRect.new()
	black.color = Color(0, 0, 0, 1)
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	splash_layer.add_child(black)
	var picture := TextureRect.new()
	picture.name = "BootSplashPicture"
	picture.texture = load(str(ProjectSettings.get_setting("application/boot_splash/image", "")))
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	splash_layer.add_child(picture)
	add_child(splash_layer)

func _process(_delta: float) -> void:
	if _handover_left >= 0:
		_handover_left -= 1
		if _handover_left < 0:
			queue_free()
		return
	var packed: PackedScene = null
	if _threaded:
		var status := ResourceLoader.load_threaded_get_status(CONSOLE_SCENE)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			packed = ResourceLoader.load_threaded_get(CONSOLE_SCENE) as PackedScene
	if packed == null:
		packed = load(CONSOLE_SCENE) as PackedScene  # fallback: load it here
	_start_console(packed)

## Adds the console as the running game; the boot splash stays on top for a few frames.
func _start_console(packed: PackedScene) -> void:
	console = packed.instantiate()
	get_tree().root.add_child(console)
	get_tree().current_scene = console
	_handover_left = HANDOVER_FRAMES
