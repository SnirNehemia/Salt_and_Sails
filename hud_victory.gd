extends Control
# Victory overlay for multi-treasure runs (M7.0).
#
# Each treasure_collected signal from either player increments the count.
# Non-final collections show a brief toast banner ("Treasure 1 / 3") with
# no pause. The final collection triggers the full victory overlay + pause.
#
# Slotted into the existing HUD CanvasLayer.

# --- Victory overlay tunables ---
@export var bg_color: Color = Color(0, 0, 0, 0.75)
@export var title_color: Color = Color(1, 0.95, 0.7, 1)
@export var subtitle_color: Color = Color(0.85, 0.85, 0.85, 1)
@export var title_size: int = 72
@export var body_size: int = 32
@export var subtitle_size: int = 24
@export var fade_seconds: float = 0.4

# Short input lockout so the dig key-press that triggered the final
# frame doesn't immediately restart the scene.
@export var input_lockout_seconds: float = 0.5

# --- Toast tunables ---
@export var toast_duration_s: float = 1.5
@export var toast_size: int = 40
@export var toast_color: Color = Color(1.0, 0.92, 0.5, 1.0)

# --- State ---

var _shown: bool = false
var _alpha: float = 0.0
var _lockout: float = 0.0
var _run_time: float = 0.0

var _total: int = 0
var _collected_count: int = 0

var _toast_timer: float = 0.0
var _toast_text: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = true  # always visible so toast can draw before victory

	var world_map: Node = get_node_or_null("/root/Main/WorldMap")
	if world_map != null and world_map.has_method("get_treasures_total"):
		_total = world_map.get_treasures_total()
	if _total < 1:
		_total = 1  # safe fallback for maps with no markers

	for player_name in ["P1", "P2"]:
		var p: Node = get_node_or_null("/root/Main/Ship/" + player_name)
		if p != null and p.has_signal("treasure_collected"):
			p.treasure_collected.connect(_on_treasure_collected)


func _on_treasure_collected(_player: Node = null) -> void:
	_collected_count += 1
	if _collected_count >= _total:
		# Final treasure — full victory overlay.
		if _shown:
			return
		_shown = true
		_lockout = input_lockout_seconds
		get_tree().paused = true
	else:
		# Non-final — toast only, no pause.
		_toast_text = "Treasure  %d / %d" % [_collected_count, _total]
		_toast_timer = toast_duration_s
	queue_redraw()


func _process(delta: float) -> void:
	if not _shown:
		_run_time += delta

	if _toast_timer > 0.0:
		_toast_timer -= delta
		queue_redraw()

	if not _shown:
		return
	if _lockout > 0.0:
		_lockout -= delta
	_alpha = move_toward(_alpha, 1.0, delta / maxf(fade_seconds, 0.0001))
	queue_redraw()


func _draw() -> void:
	# Toast banner (non-final digs, game still running).
	if _toast_timer > 0.0 and not _shown:
		_draw_toast()

	if not _shown:
		return

	var vp: Vector2 = size

	# Dark background.
	var bg: Color = bg_color
	bg.a *= _alpha
	draw_rect(Rect2(Vector2.ZERO, vp), bg, true)

	var font: Font = ThemeDB.fallback_font

	# Title.
	var title: String = "ALL TREASURE FOUND" if _total > 1 else "TREASURE FOUND"
	var t_size: Vector2 = font.get_string_size(title, HORIZONTAL_ALIGNMENT_CENTER, -1.0, title_size)
	var t_pos: Vector2 = Vector2((vp.x - t_size.x) * 0.5, vp.y * 0.5 - 60.0)
	var tc: Color = title_color
	tc.a *= _alpha
	draw_string(font, t_pos, title, HORIZONTAL_ALIGNMENT_CENTER, -1.0, title_size, tc)

	# Count + time body line.
	var body: String = "%d / %d found  ·  %s" % [_collected_count, _total, _format_time(_run_time)]
	var b_size: Vector2 = font.get_string_size(body, HORIZONTAL_ALIGNMENT_CENTER, -1.0, body_size)
	var b_pos: Vector2 = Vector2((vp.x - b_size.x) * 0.5, vp.y * 0.5 + 10.0)
	var bc: Color = subtitle_color
	bc.a *= _alpha
	draw_string(font, b_pos, body, HORIZONTAL_ALIGNMENT_CENTER, -1.0, body_size, bc)

	# Subtitle.
	var sub: String = "Press any key to sail again"
	var s_size: Vector2 = font.get_string_size(sub, HORIZONTAL_ALIGNMENT_CENTER, -1.0, subtitle_size)
	var s_pos: Vector2 = Vector2((vp.x - s_size.x) * 0.5, vp.y * 0.5 + 60.0)
	var sc: Color = subtitle_color
	sc.a *= _alpha * 0.8
	draw_string(font, s_pos, sub, HORIZONTAL_ALIGNMENT_CENTER, -1.0, subtitle_size, sc)


func _draw_toast() -> void:
	var vp: Vector2 = size
	var font: Font = ThemeDB.fallback_font
	# Fade in fast, fade out over the last 30% of the duration.
	var fade_frac: float = clampf(_toast_timer / (toast_duration_s * 0.3), 0.0, 1.0)
	var a: float = fade_frac
	var text: String = _toast_text
	var t_size: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1.0, toast_size)
	var t_pos: Vector2 = Vector2((vp.x - t_size.x) * 0.5, 60.0)
	var c: Color = toast_color
	c.a = a
	draw_string(font, t_pos, text, HORIZONTAL_ALIGNMENT_CENTER, -1.0, toast_size, c)


func _format_time(seconds: float) -> String:
	var m: int = int(seconds / 60.0)
	var s: int = int(seconds) % 60
	return "%d:%02d" % [m, s]


func _unhandled_input(event: InputEvent) -> void:
	if not _shown or _lockout > 0.0:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		get_tree().paused = false
		get_tree().reload_current_scene()
