extends Control
# Title screen + main menu (M7.3).
#
# Screens: MAIN (4-item menu), CONTROLS (static key layout), MAP_SELECT.
#
# Navigation:
#   MAIN / CONTROLS — Up/Down (either player) move selection; Interact confirms.
#   MAP_SELECT      — Left/Right browse maps; Interact launches; Up/Down go back.

enum Screen { MAIN, CONTROLS, MAP_SELECT }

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

# Map select thumbnail dimensions.
@export var thumb_w: float = 220.0
@export var thumb_h: float = 165.0
@export var thumb_gap: float = 48.0

# --- State ---

const _ITEMS: Array[String] = ["Start", "Map Select", "Controls", "Quit"]
const _DISABLED: Array[bool] = [false, false, false, false]

var _screen: int = Screen.MAIN
var _selected: int = 0

var _confirm_flash: float = 0.0

# Map select state.
var _maps: Array = []   # [{path, name, texture}]
var _map_cursor: int = 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_scan_maps()


func _process(delta: float) -> void:
	if _confirm_flash > 0.0:
		_confirm_flash -= delta
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	match _screen:
		Screen.CONTROLS:
			_handle_controls_input(event)
		Screen.MAP_SELECT:
			_handle_map_select_input(event)
		_:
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


func _handle_map_select_input(event: InputEvent) -> void:
	var left: bool  = event.is_action_pressed("p1_left")  or event.is_action_pressed("p2_left")
	var right: bool = event.is_action_pressed("p1_right") or event.is_action_pressed("p2_right")
	var ok: bool    = event.is_action_pressed("p1_interact") or event.is_action_pressed("p2_interact") \
				   or event.is_action_pressed("p1_tack")     or event.is_action_pressed("p2_tack")
	var back: bool  = event.is_action_pressed("p1_up")   or event.is_action_pressed("p2_up") \
				   or event.is_action_pressed("p1_down") or event.is_action_pressed("p2_down")

	if left and _maps.size() > 1:
		get_viewport().set_input_as_handled()
		_map_cursor = (_map_cursor - 1 + _maps.size()) % _maps.size()
	elif right and _maps.size() > 1:
		get_viewport().set_input_as_handled()
		_map_cursor = (_map_cursor + 1) % _maps.size()
	elif ok and _maps.size() > 0:
		get_viewport().set_input_as_handled()
		_confirm_flash = 0.15
		var gs: Node = get_node_or_null("/root/GameState")
		if gs != null:
			gs.selected_map_path = _maps[_map_cursor].path
		get_tree().change_scene_to_file("res://main.tscn")
	elif back:
		get_viewport().set_input_as_handled()
		_screen = Screen.MAIN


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
		0, 1:  # Start or Map Select — both enter the map gallery
			_screen = Screen.MAP_SELECT
		2:  # Controls
			_screen = Screen.CONTROLS
		3:  # Quit
			get_tree().quit()


# ---------------------------------------------------------------------------
# Map scanning

func _scan_maps() -> void:
	_maps.clear()
	var dir: DirAccess = DirAccess.open("res://assets/maps")
	if dir == null:
		return
	for fname in dir.get_files():
		if not fname.ends_with(".png"):
			continue
		var map_path: String = "res://assets/maps/" + fname
		var stem: String = fname.get_basename()
		var display_name: String = _read_sidecar_name(stem)
		var img: Image = Image.load_from_file(map_path)
		var tex: ImageTexture = null
		if img != null:
			tex = ImageTexture.create_from_image(img)
		_maps.append({"path": map_path, "name": display_name, "texture": tex})
	_maps.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.path < b.path)


func _read_sidecar_name(stem: String) -> String:
	var txt_path: String = "res://assets/maps/" + stem + ".txt"
	if not FileAccess.file_exists(txt_path):
		return stem.replace("_", " ").capitalize()
	var f: FileAccess = FileAccess.open(txt_path, FileAccess.READ)
	if f == null:
		return stem.replace("_", " ").capitalize()
	return f.get_line().strip_edges()


# ---------------------------------------------------------------------------
# Drawing

func _draw() -> void:
	var vp: Vector2 = get_viewport_rect().size

	draw_rect(Rect2(Vector2.ZERO, vp), bg_color, true)
	draw_rect(Rect2(0, vp.y * 0.52, vp.x, vp.y * 0.48), ocean_color, true)
	draw_line(Vector2(0, vp.y * 0.52), Vector2(vp.x, vp.y * 0.52), border_color, 2.0)

	match _screen:
		Screen.MAIN:
			_draw_main_menu(vp)
		Screen.CONTROLS:
			_draw_controls(vp)
		Screen.MAP_SELECT:
			_draw_map_select(vp)


func _draw_main_menu(vp: Vector2) -> void:
	var font: Font = ThemeDB.fallback_font

	var title: String = "SALT & SAIL"
	var ts: Vector2 = font.get_string_size(title, HORIZONTAL_ALIGNMENT_CENTER, -1.0, title_size)
	var tx: float = (vp.x - ts.x) * 0.5
	var ty: float = vp.y * 0.18
	draw_string(font, Vector2(tx, ty), title, HORIZONTAL_ALIGNMENT_CENTER, -1.0, title_size, title_color)

	var sub: String = "A co-op pirate adventure"
	var ss: Vector2 = font.get_string_size(sub, HORIZONTAL_ALIGNMENT_CENTER, -1.0, subtitle_size)
	draw_string(font, Vector2((vp.x - ss.x) * 0.5, ty + ts.y + 8.0), sub,
		HORIZONTAL_ALIGNMENT_CENTER, -1.0, subtitle_size, subtitle_color)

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
			var flash_t: float = _confirm_flash / 0.15
			c = selected_color.lerp(Color(1, 1, 1, 1), flash_t)
		else:
			c = item_color

		var sz: Vector2 = font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1.0, item_size)
		var ix: float = (vp.x - sz.x) * 0.5
		var iy: float = start_y + i * item_spacing
		draw_string(font, Vector2(ix, iy), label, HORIZONTAL_ALIGNMENT_CENTER, -1.0, item_size, c)

		if is_sel and not _DISABLED[i]:
			var arrow_x: float = ix - 26.0
			var arrow_cy: float = iy - sz.y * 0.5
			var pts: PackedVector2Array = PackedVector2Array([
				Vector2(arrow_x, arrow_cy - 8),
				Vector2(arrow_x + 14, arrow_cy),
				Vector2(arrow_x, arrow_cy + 8),
			])
			draw_colored_polygon(pts, selected_color)

	var hint: String = "↑↓ to navigate  ·  E / Enter to confirm  ·  any player"
	var hs: Vector2 = font.get_string_size(hint, HORIZONTAL_ALIGNMENT_CENTER, -1.0, 18)
	draw_string(font, Vector2((vp.x - hs.x) * 0.5, vp.y - 28.0), hint,
		HORIZONTAL_ALIGNMENT_CENTER, -1.0, 18, disabled_color)


func _draw_controls(vp: Vector2) -> void:
	var font: Font = ThemeDB.fallback_font

	var header: String = "CONTROLS"
	var hs: Vector2 = font.get_string_size(header, HORIZONTAL_ALIGNMENT_CENTER, -1.0, 52)
	draw_string(font, Vector2((vp.x - hs.x) * 0.5, vp.y * 0.12),
		header, HORIZONTAL_ALIGNMENT_CENTER, -1.0, 52, title_color)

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

	var shared_y: float = start_y + rows_p1.size() * row_h + 12.0
	draw_string(font, Vector2(col1_x, shared_y), "Shared",
		HORIZONTAL_ALIGNMENT_LEFT, -1.0, 24, title_color)
	draw_string(font, Vector2(col1_x, shared_y + row_h), "Cabin (map)   walk to the cabin",
		HORIZONTAL_ALIGNMENT_LEFT, -1.0, 22, item_color)

	var back: String = "Press any action key to go back"
	var bs: Vector2 = font.get_string_size(back, HORIZONTAL_ALIGNMENT_CENTER, -1.0, 18)
	draw_string(font, Vector2((vp.x - bs.x) * 0.5, vp.y - 28.0),
		back, HORIZONTAL_ALIGNMENT_CENTER, -1.0, 18, disabled_color)


func _draw_map_select(vp: Vector2) -> void:
	var font: Font = ThemeDB.fallback_font

	# Header.
	var header: String = "SELECT A MAP"
	var hs: Vector2 = font.get_string_size(header, HORIZONTAL_ALIGNMENT_CENTER, -1.0, 52)
	draw_string(font, Vector2((vp.x - hs.x) * 0.5, vp.y * 0.12),
		header, HORIZONTAL_ALIGNMENT_CENTER, -1.0, 52, title_color)

	if _maps.is_empty():
		var msg: String = "No maps found in assets/maps/"
		var ms: Vector2 = font.get_string_size(msg, HORIZONTAL_ALIGNMENT_CENTER, -1.0, 28)
		draw_string(font, Vector2((vp.x - ms.x) * 0.5, vp.y * 0.45),
			msg, HORIZONTAL_ALIGNMENT_CENTER, -1.0, 28, disabled_color)
		var back_hint: String = "↑ / ↓ to go back"
		var bhs: Vector2 = font.get_string_size(back_hint, HORIZONTAL_ALIGNMENT_CENTER, -1.0, 18)
		draw_string(font, Vector2((vp.x - bhs.x) * 0.5, vp.y - 28.0),
			back_hint, HORIZONTAL_ALIGNMENT_CENTER, -1.0, 18, disabled_color)
		return

	# Thumbnail row — horizontally centered.
	var n: int = _maps.size()
	var total_w: float = n * thumb_w + (n - 1) * thumb_gap
	var start_x: float = (vp.x - total_w) * 0.5
	var thumb_y: float = vp.y * 0.38 - thumb_h * 0.5

	for i in range(n):
		var x: float = start_x + i * (thumb_w + thumb_gap)
		var is_sel: bool = (i == _map_cursor)

		# Border — gold + flash when selected, dim otherwise.
		if is_sel:
			var flash_t: float = _confirm_flash / 0.15
			var bc: Color = selected_color.lerp(Color(1, 1, 1, 1), flash_t)
			draw_rect(Rect2(x - 4, thumb_y - 4, thumb_w + 8, thumb_h + 8), bc, false, 3.0)
		else:
			draw_rect(Rect2(x - 2, thumb_y - 2, thumb_w + 4, thumb_h + 4), border_color, false, 1.5)

		# Thumbnail image or placeholder.
		if _maps[i].texture != null:
			draw_texture_rect(_maps[i].texture as Texture2D,
				Rect2(x, thumb_y, thumb_w, thumb_h), false)
		else:
			draw_rect(Rect2(x, thumb_y, thumb_w, thumb_h), Color(0.10, 0.16, 0.26, 1.0), true)
			var no_prev: String = "no preview"
			var ns: Vector2 = font.get_string_size(no_prev, HORIZONTAL_ALIGNMENT_CENTER, -1.0, 18)
			draw_string(font, Vector2(x + (thumb_w - ns.x) * 0.5, thumb_y + thumb_h * 0.5 + 9),
				no_prev, HORIZONTAL_ALIGNMENT_CENTER, -1.0, 18, disabled_color)

		# Map name below.
		var nm: String = _maps[i].name
		var nms: Vector2 = font.get_string_size(nm, HORIZONTAL_ALIGNMENT_CENTER, -1.0, 24)
		var nc: Color = selected_color if is_sel else item_color
		draw_string(font, Vector2(x + (thumb_w - nms.x) * 0.5, thumb_y + thumb_h + 30),
			nm, HORIZONTAL_ALIGNMENT_CENTER, -1.0, 24, nc)

	# Side-navigation arrows (only when there's more than one map).
	if n > 1:
		var arrow_cy: float = thumb_y + thumb_h * 0.5
		if _map_cursor > 0:
			var ax: float = start_x - 30.0
			draw_colored_polygon(PackedVector2Array([
				Vector2(ax + 14, arrow_cy - 10),
				Vector2(ax, arrow_cy),
				Vector2(ax + 14, arrow_cy + 10),
			]), item_color)
		if _map_cursor < n - 1:
			var ax: float = start_x + total_w + 16.0
			draw_colored_polygon(PackedVector2Array([
				Vector2(ax, arrow_cy - 10),
				Vector2(ax + 14, arrow_cy),
				Vector2(ax, arrow_cy + 10),
			]), item_color)

	# Bottom hint.
	var hint: String = "← → to browse  ·  E / Enter to sail  ·  ↑ / ↓ to go back"
	var hint_s: Vector2 = font.get_string_size(hint, HORIZONTAL_ALIGNMENT_CENTER, -1.0, 18)
	draw_string(font, Vector2((vp.x - hint_s.x) * 0.5, vp.y - 28.0),
		hint, HORIZONTAL_ALIGNMENT_CENTER, -1.0, 18, disabled_color)
