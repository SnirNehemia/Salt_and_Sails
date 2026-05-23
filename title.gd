extends Control
# Title screen + main menu (M7.2).
#
# Navigation:
#   Up / Down (either player) — move selection, skips disabled items.
#   Interact (E / Enter, either player) — confirm selection.
#
# Screens: MAIN (4-item menu) and CONTROLS (static key layout).

enum Screen { MAIN, CONTROLS }

# --- Tunables ---

@export var bg_color: Color         = Color(0.06, 0.10, 0.18, 1.0)
@export var ocean_color: Color      = Color(0.10, 0.43, 0.66, 1.0)
@export var title_color: Color      = Color(1.00, 0.92, 0.55, 1.0)
@export var subtitle_color: Color   = Color(0.80, 0.78, 0.70, 1.0)
@export var item_color: Color       = Color(0.85, 0.82, 0.75, 1.0)
@export var selected_color: Color   = Color(1.00, 0.92, 0.30, 1.0)
@export var disabled_color: Color   = Color(0.40, 0.40, 0.38, 1.0)
@export var border_color: Color     = Color(0.85, 0.72, 0.45, 0.70)

@export var title_size: int   = 88
@export var subtitle_size: int = 26
@export var item_size: int    = 44
@export var item_spacing: float = 62.0

# --- State ---

const _ITEMS: Array[String] = ["Start", "Map Select", "Controls", "Quit"]
const _DISABLED: Array[bool] = [false, true, false, false]

var _screen: int = Screen.MAIN
var _selected: int = 0

# Brief flash when the player confirms a selection.
var _confirm_flash: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if _confirm_flash > 0.0:
		_confirm_flash -= delta
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if _screen == Screen.CONTROLS:
		_handle_controls_input(event)
	else:
		_handle_menu_input(event)


func _handle_menu_input(event: InputEvent) -> void:
	var up: bool   = event.is_action_pressed("p1_up")   or event.is_action_pressed("p2_up")
	var down: bool = event.is_action_pressed("p1_down")  or event.is_action_pressed("p2_down")
	var ok: bool   = event.is_action_pressed("p1_interact") or event.is_action_pressed("p2_interact") \
				  or event.is_action_pressed("p1_tack")     or event.is_action_pressed("p2_tack")

	if up:
		get_viewport().set_input_as_handled()
		_move_selection(-1)
	elif down:
		get_viewport().set_input_as_handled()
		_move_selection(1)
	elif ok:
		get_viewport().set_input_as_handled()
		_confirm_selection()


func _handle_controls_input(event: InputEvent) -> void:
	var back: bool = event.is_action_pressed("p1_interact") or event.is_action_pressed("p2_interact") \
				  or event.is_action_pressed("p1_tack")     or event.is_action_pressed("p2_tack") \
				  or event.is_action_pressed("p1_up")       or event.is_action_pressed("p2_up")
	if back:
		_screen = Screen.MAIN
		get_viewport().set_input_as_handled()


func _move_selection(dir: int) -> void:
	var n: int = _ITEMS.size()
	var next: int = _selected
	for _i in range(n):
		next = (next + dir + n) % n
		if not _DISABLED[next]:
			break
	_selected = next


func _confirm_selection() -> void:
	if _DISABLED[_selected]:
		return
	_confirm_flash = 0.15
	match _selected:
		0:  # Start
			get_tree().change_scene_to_file("res://main.tscn")
		2:  # Controls
			_screen = Screen.CONTROLS
		3:  # Quit
			get_tree().quit()


# ---------------------------------------------------------------------------

func _draw() -> void:
	var vp: Vector2 = get_viewport_rect().size

	# Ocean background.
	draw_rect(Rect2(Vector2.ZERO, vp), bg_color, true)
	# Horizon strip — a simple ocean band in the lower half.
	draw_rect(Rect2(0, vp.y * 0.52, vp.x, vp.y * 0.48), ocean_color, true)

	# Decorative border lines.
	draw_line(Vector2(0, vp.y * 0.52), Vector2(vp.x, vp.y * 0.52), border_color, 2.0)

	if _screen == Screen.MAIN:
		_draw_main_menu(vp)
	else:
		_draw_controls(vp)


func _draw_main_menu(vp: Vector2) -> void:
	var font: Font = ThemeDB.fallback_font

	# Title.
	var title: String = "SALT & SAIL"
	var ts: Vector2 = font.get_string_size(title, HORIZONTAL_ALIGNMENT_CENTER, -1.0, title_size)
	var tx: float = (vp.x - ts.x) * 0.5
	var ty: float = vp.y * 0.18
	draw_string(font, Vector2(tx, ty), title, HORIZONTAL_ALIGNMENT_CENTER, -1.0, title_size, title_color)

	# Subtitle.
	var sub: String = "A co-op pirate adventure"
	var ss: Vector2 = font.get_string_size(sub, HORIZONTAL_ALIGNMENT_CENTER, -1.0, subtitle_size)
	draw_string(font, Vector2((vp.x - ss.x) * 0.5, ty + ts.y + 8.0), sub,
		HORIZONTAL_ALIGNMENT_CENTER, -1.0, subtitle_size, subtitle_color)

	# Menu items — centered, below the title band.
	var total_h: float = (_ITEMS.size() - 1) * item_spacing
	var start_y: float = vp.y * 0.48 - total_h * 0.5

	for i in range(_ITEMS.size()):
		var label: String = _ITEMS[i]
		if _DISABLED[i]:
			label += "  (coming soon)"
		var is_sel: bool = (i == _selected) and _screen == Screen.MAIN

		var c: Color
		if _DISABLED[i]:
			c = disabled_color
		elif is_sel:
			# Flash the selected item briefly on confirm.
			var flash_t: float = _confirm_flash / 0.15
			c = selected_color.lerp(Color(1, 1, 1, 1), flash_t)
		else:
			c = item_color

		var sz: Vector2 = font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1.0, item_size)
		var ix: float = (vp.x - sz.x) * 0.5
		var iy: float = start_y + i * item_spacing
		draw_string(font, Vector2(ix, iy), label, HORIZONTAL_ALIGNMENT_CENTER, -1.0, item_size, c)

		# Selection cursor: a small gold triangle to the left.
		if is_sel and not _DISABLED[i]:
			var arrow_x: float = ix - 26.0
			var arrow_cy: float = iy - sz.y * 0.5
			var pts: PackedVector2Array = PackedVector2Array([
				Vector2(arrow_x, arrow_cy - 8),
				Vector2(arrow_x + 14, arrow_cy),
				Vector2(arrow_x, arrow_cy + 8),
			])
			draw_colored_polygon(pts, selected_color)

	# Navigation hint at the bottom.
	var hint: String = "↑↓ to navigate  ·  E / Enter to confirm  ·  any player"
	var hs: Vector2 = font.get_string_size(hint, HORIZONTAL_ALIGNMENT_CENTER, -1.0, 18)
	draw_string(font, Vector2((vp.x - hs.x) * 0.5, vp.y - 28.0), hint,
		HORIZONTAL_ALIGNMENT_CENTER, -1.0, 18, disabled_color)


func _draw_controls(vp: Vector2) -> void:
	var font: Font = ThemeDB.fallback_font

	# Header.
	var header: String = "CONTROLS"
	var hs: Vector2 = font.get_string_size(header, HORIZONTAL_ALIGNMENT_CENTER, -1.0, 52)
	draw_string(font, Vector2((vp.x - hs.x) * 0.5, vp.y * 0.12),
		header, HORIZONTAL_ALIGNMENT_CENTER, -1.0, 52, title_color)

	# Two-column layout: P1 left, P2 right.
	var col1_x: float = vp.x * 0.12
	var col2_x: float = vp.x * 0.55
	var row_h: float = 36.0
	var start_y: float = vp.y * 0.22

	var rows_p1: Array[String] = [
		"P1  (WASD cluster)",
		"Steer         A / D",
		"Sails         W / S",
		"Beat tap      Q",
		"Board/leave   E",
		"Anchor        R",
	]
	var rows_p2: Array[String] = [
		"P2  (Arrow cluster)",
		"Steer         ← / →",
		"Sails         ↑ / ↓",
		"Beat tap      /",
		"Board/leave   Enter",
		"Anchor        Numpad 0",
	]

	for i in range(rows_p1.size()):
		var c1: Color = title_color if i == 0 else item_color
		var c2: Color = title_color if i == 0 else item_color
		var sz1: int  = 24 if i == 0 else 22
		var sz2: int  = 24 if i == 0 else 22
		var y: float = start_y + i * row_h
		draw_string(font, Vector2(col1_x, y), rows_p1[i],
			HORIZONTAL_ALIGNMENT_LEFT, -1.0, sz1, c1)
		draw_string(font, Vector2(col2_x, y), rows_p2[i],
			HORIZONTAL_ALIGNMENT_LEFT, -1.0, sz2, c2)

	# Shared row.
	var shared_y: float = start_y + rows_p1.size() * row_h + 12.0
	draw_string(font, Vector2(col1_x, shared_y), "Shared",
		HORIZONTAL_ALIGNMENT_LEFT, -1.0, 24, title_color)
	draw_string(font, Vector2(col1_x, shared_y + row_h), "Cabin (map)   walk to the cabin",
		HORIZONTAL_ALIGNMENT_LEFT, -1.0, 22, item_color)

	# Back hint.
	var back: String = "Press any action key to go back"
	var bs: Vector2 = font.get_string_size(back, HORIZONTAL_ALIGNMENT_CENTER, -1.0, 18)
	draw_string(font, Vector2((vp.x - bs.x) * 0.5, vp.y - 28.0),
		back, HORIZONTAL_ALIGNMENT_CENTER, -1.0, 18, disabled_color)
