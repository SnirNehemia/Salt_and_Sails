extends Control
# Square map panel in the bottom-left corner. Slides in when the Cabin
# is occupied, slides out when released. Shows EITHER the hand-painted
# treasure-map fragment OR the full world texture — toggled by the
# cabin player's tack key. The texture is fit so its LARGEST dimension
# exactly matches the inner-area side (no buffer along the dominant
# axis, aspect ratio preserved → no stretch).
#
# Layout: a square whose side = `panel_size_fraction * viewport_height`,
# anchored to the bottom-left corner with `panel_margin` of inset.
# Sized to 0.45 (≈ 4× the prior area at 0.225). The bottom-left corner
# stays in the same place; the panel grows upward and rightward.

# Square side as a fraction of viewport HEIGHT.
@export var panel_size_fraction: float = 0.45

# Inset from the bottom-left corner (px).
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
		Vector2(panel_margin, vp.y - side - panel_margin),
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

	var greyscale: bool
	if showing_world:
		greyscale = (_cabin != null and "is_world_greyscale" in _cabin and _cabin.is_world_greyscale)
	else:
		greyscale = (_cabin != null and "is_treasure_greyscale" in _cabin and _cabin.is_treasure_greyscale)

	# Header label so the player always knows which view is active.
	# "(GREY)" suffix reminds the player they've toggled the grey state.
	var header: String = "WORLD MAP" if showing_world else "TREASURE MAP"
	if greyscale:
		header += " (GREY)"
	_draw_header(panel, header)

	if tex == null:
		_draw_placeholder(inner, "NO MAP" if not showing_world else "NO WORLD")
		return

	var dst_rect: Rect2 = _draw_fit(tex, inner, greyscale)

	# On the world map view, overlay found-mark circles at their world coords.
	if showing_world:
		_draw_found_marks(dst_rect, tex.get_size())


func _draw_fit(tex: Texture2D, area: Rect2, greyscale: bool) -> Rect2:
	# Fit the texture so its LARGEST dimension exactly matches the area's
	# (square) side. Aspect ratio preserved → no stretch. The shorter
	# dimension is letterboxed (centered). Non-integer scale; texture_
	# filter is NEAREST so pixel art still reads crisp.
	var tex_size: Vector2 = tex.get_size()
	if tex_size.x <= 0.0 or tex_size.y <= 0.0:
		return Rect2()
	var max_tex_dim: float = maxf(tex_size.x, tex_size.y)
	var area_min: float = minf(area.size.x, area.size.y)
	var fit_scale: float = area_min / maxf(max_tex_dim, 0.0001)
	var dst_size: Vector2 = tex_size * fit_scale
	var dst_origin: Vector2 = area.position + (area.size - dst_size) * 0.5
	var dst_rect: Rect2 = Rect2(dst_origin, dst_size)

	draw_texture_rect_region(tex, dst_rect, Rect2(Vector2.ZERO, tex_size), Color(1, 1, 1, _alpha))

	# Greyscale overlay: a semi-transparent grey rect washes out the map
	# colours, giving a clear "done / collected" visual without shaders.
	# (Not photographic greyscale — that requires a shader pass. For
	# placeholder purposes this is sufficient and obvious.)
	if greyscale:
		draw_rect(dst_rect, Color(0.55, 0.52, 0.48, 0.72 * _alpha), true)

	return dst_rect


func _draw_header(panel: Rect2, text: String) -> void:
	var font: Font = ThemeDB.fallback_font
	var text_sz: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1.0, header_size)
	var pos: Vector2 = Vector2(
		panel.position.x + (panel.size.x - text_sz.x) * 0.5,
		panel.position.y - 6.0
	)
	var c: Color = header_color
	c.a *= _alpha
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, -1.0, header_size, c)


func _draw_found_marks(dst_rect: Rect2, tex_size: Vector2) -> void:
	# Project world-space found-mark positions onto the rendered texture rect
	# and draw bold gold circles. Only called on the world-map view.
	if _world_map == null or tex_size.x <= 0.0 or tex_size.y <= 0.0:
		return
	var tile_sz: float = _world_map.tile_size
	if tile_sz <= 0.0:
		return
	# fit_scale is the uniform px→screen scalar used by _draw_fit.
	var fit_scale: float = dst_rect.size.x / tex_size.x
	for mark_world_pos in _world_map.found_mark_positions:
		var px: Vector2 = mark_world_pos / tile_sz
		var sp: Vector2 = dst_rect.position + px * fit_scale
		if dst_rect.has_point(sp):
			# Outer glow ring.
			draw_arc(sp, 6.0, 0.0, TAU, 20, Color(0.0, 0.0, 0.0, 0.5 * _alpha), 2.0)
			# Solid gold fill circle.
			draw_circle(sp, 4.5, Color(1.0, 0.88, 0.2, _alpha))


func _draw_placeholder(area: Rect2, text: String) -> void:
	var font: Font = ThemeDB.fallback_font
	var font_sz: int = 24
	var text_size: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1.0, font_sz)
	var pos: Vector2 = area.position + (area.size - text_size) * 0.5 + Vector2(0, text_size.y * 0.5)
	var c: Color = placeholder_color
	c.a *= _alpha
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, -1.0, font_sz, c)
