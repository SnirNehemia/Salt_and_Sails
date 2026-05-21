extends Control
# Square map panel on the right side. Slides in when the Cabin is
# occupied, slides out when released. Shows EITHER the hand-painted
# treasure-map fragment OR the full world texture — toggled by the
# cabin player's tack key. Both textures auto-fit into the panel with
# integer pixel zoom so they stay crisp at any resolution.
#
# Layout: a square whose side = `panel_size_fraction * viewport_height`,
# anchored to the right edge with `panel_margin` of inset. Any fragment
# resolution paints fine; for chunky pixels prefer 32–128 px on the
# long side, for finer detail go higher.

# Square side as a fraction of viewport HEIGHT (so the panel never
# overshoots the screen vertically).
@export var panel_size_fraction: float = 0.9

# Inset on the right + top/bottom edges (px).
@export var panel_margin: float = 24.0

# Parchment-y backing.
@export var bg_color: Color = Color(0.15, 0.12, 0.08, 0.9)
@export var border_color: Color = Color(0.85, 0.72, 0.45, 0.9)
@export var border_thickness: float = 3.0

# Padding between the border and the rendered map.
@export var inner_padding: float = 8.0

# Open/close fade.
@export var fade_seconds: float = 0.15

# "NO MAP" placeholder text color (only used when the fragment is missing).
@export var placeholder_color: Color = Color(0.85, 0.72, 0.45, 0.8)

# Small label colors / sizes for the "TREASURE" / "WORLD" header.
@export var header_color: Color = Color(0.85, 0.72, 0.45, 0.95)
@export var header_size: int = 18

var _cabin: Node = null
var _world_map: Node = null
var _alpha: float = 0.0


func _ready() -> void:
	_cabin = get_node_or_null("/root/Main/Ship/Cabin")
	_world_map = get_node_or_null("/root/Main/WorldMap")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _process(delta: float) -> void:
	var target: float = 1.0 if (_cabin != null and _cabin.occupant != null) else 0.0
	var step: float = delta / maxf(fade_seconds, 0.0001)
	_alpha = move_toward(_alpha, target, step)
	queue_redraw()


func _draw() -> void:
	if _alpha <= 0.001:
		return
	var vp: Vector2 = get_viewport_rect().size
	var side: float = clampf(vp.y * panel_size_fraction, 64.0, vp.y - panel_margin * 2.0)
	var panel: Rect2 = Rect2(
		Vector2(vp.x - side - panel_margin, (vp.y - side) * 0.5),
		Vector2(side, side)
	)

	var bg: Color = bg_color
	bg.a *= _alpha
	draw_rect(panel, bg, true)
	var bd: Color = border_color
	bd.a *= _alpha
	draw_rect(panel, bd, false, border_thickness)

	# Resolve which texture to show.
	var showing_world: bool = (_cabin != null and "show_world_map" in _cabin and _cabin.show_world_map)
	var tex: Texture2D = null
	if _world_map != null:
		tex = _world_map.get_world_map_texture() if showing_world else _world_map.get_treasure_map_texture()

	# Inner draw region (inset by border + padding).
	var pad: float = border_thickness + inner_padding
	var inner: Rect2 = Rect2(
		panel.position + Vector2(pad, pad),
		panel.size - Vector2(pad, pad) * 2.0
	)

	# Header label so the player always knows which view is active.
	_draw_header(panel, "WORLD MAP" if showing_world else "TREASURE MAP")

	if tex == null:
		_draw_placeholder(inner, "NO MAP" if not showing_world else "NO WORLD")
		return

	_draw_fit(tex, inner)


func _draw_fit(tex: Texture2D, area: Rect2) -> void:
	# Largest integer zoom that still lets the whole texture fit in `area`.
	# Integer zoom keeps pixel-art crisp; auto-fit means any source size works.
	var tex_size: Vector2 = tex.get_size()
	if tex_size.x <= 0.0 or tex_size.y <= 0.0:
		return
	var zoom_x: float = area.size.x / tex_size.x
	var zoom_y: float = area.size.y / tex_size.y
	var zoom: int = int(floorf(minf(zoom_x, zoom_y)))
	if zoom < 1:
		# Texture is bigger than the panel in at least one axis — fall back
		# to a non-integer scale so we still show the whole thing.
		var dst_size: Vector2 = tex_size * minf(zoom_x, zoom_y)
		var dst_origin: Vector2 = area.position + (area.size - dst_size) * 0.5
		var c: Color = Color(1, 1, 1, _alpha)
		draw_texture_rect_region(tex, Rect2(dst_origin, dst_size), Rect2(Vector2.ZERO, tex_size), c)
		return

	var dst: Vector2 = tex_size * float(zoom)
	var origin: Vector2 = area.position + (area.size - dst) * 0.5
	var tint: Color = Color(1, 1, 1, _alpha)
	draw_texture_rect_region(tex, Rect2(origin, dst), Rect2(Vector2.ZERO, tex_size), tint)


func _draw_header(panel: Rect2, text: String) -> void:
	var font: Font = ThemeDB.fallback_font
	var size: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1.0, header_size)
	var pos: Vector2 = Vector2(
		panel.position.x + (panel.size.x - size.x) * 0.5,
		panel.position.y - 6.0
	)
	var c: Color = header_color
	c.a *= _alpha
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, -1.0, header_size, c)


func _draw_placeholder(area: Rect2, text: String) -> void:
	var font: Font = ThemeDB.fallback_font
	var size: int = 24
	var text_size: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1.0, size)
	var pos: Vector2 = area.position + (area.size - text_size) * 0.5 + Vector2(0, text_size.y * 0.5)
	var c: Color = placeholder_color
	c.a *= _alpha
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, -1.0, size, c)
