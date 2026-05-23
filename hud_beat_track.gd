extends Control
# Beat track HUD for M7.1 tack rhythm.
#
# Horizontal bar at the top-center of the screen. Always visible (dim when
# no tack is active). Markers start approaching as soon as the bow enters
# the irons cone (COUNTDOWN), giving the sail handler time to ready up.
#
# Marker design: each beat is a RECTANGLE spanning the full ±window around
# the beat center. The rectangle slides right→left at constant speed. The
# hit zone is a fixed vertical line. The timing window is "open" when the
# hit-zone line falls anywhere inside the marker rect.
#
# Visual states:
#   READY          → dim grey track, no markers.
#   COUNTDOWN      → track brightens; markers approach from the right.
#   RHYTHM         → markers at full speed; window rect highlights when at
#                    the hit zone.
#   EXITING/FAILED → brief burst, track fades to idle.

# --- Tunables ---

@export var track_width: float = 480.0
@export var track_height: float = 28.0
@export var track_y_offset: float = 8.0

# Hit zone x position inside the track (local coords, from left edge).
@export var hit_zone_x: float = 72.0

# Number of beat periods visible ahead of the hit zone.
@export var lookahead_beats: int = 3

# Colors.
@export var bg_idle_color: Color       = Color(0.08, 0.08, 0.12, 0.55)
@export var bg_active_color: Color     = Color(0.12, 0.12, 0.20, 0.85)
@export var border_color: Color        = Color(0.55, 0.52, 0.48, 0.60)
@export var hit_zone_color: Color      = Color(0.90, 0.88, 0.70, 0.80)
@export var marker_idle_color: Color   = Color(0.72, 0.70, 0.62, 0.80)
@export var marker_window_color: Color = Color(1.00, 0.92, 0.30, 1.00)
@export var hit_color: Color           = Color(0.40, 1.00, 0.55, 1.00)
@export var miss_color: Color          = Color(1.00, 0.35, 0.35, 1.00)
@export var impulse_bar_color: Color   = Color(0.95, 0.80, 0.30, 0.90)
@export var impulse_bg_color: Color    = Color(0.12, 0.12, 0.12, 0.70)

# Vertical margin inside track_height for the marker rect.
@export var marker_margin: float = 4.0

# Impulse bar to the right of the track.
@export var impulse_bar_gap: float    = 14.0
@export var impulse_bar_width: float  = 16.0

# Burst animation duration.
@export var burst_duration: float = 0.35

# Fade rate when transitioning alpha (alpha units per second).
@export var fade_rate: float = 6.0

# --- Runtime ---

var _ship: Ship = null
var _alpha: float = 0.0
var _bursts: Array = []   # each: { "phase": 0..1, "hit": bool }

var _prev_beat_count: int = 0
var _prev_tack_state: int = -1


func _ready() -> void:
	_ship = get_node_or_null("/root/Main/Ship") as Ship
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if _ship == null:
		return

	var state: int = _ship.tack_state

	# Alpha target: fully visible during active tack states, dim when idle.
	var target_alpha: float = 0.25
	match state:
		Ship.TackState.COUNTDOWN, Ship.TackState.RHYTHM:
			target_alpha = 1.0
		Ship.TackState.EXITING, Ship.TackState.FAILED:
			target_alpha = 0.6  # brief hold while bursts play out
	_alpha = move_toward(_alpha, target_alpha, fade_rate * delta)

	# Spawn hit burst when beat_count increments.
	if _ship.beat_count > _prev_beat_count and state == Ship.TackState.RHYTHM:
		_bursts.append({ "phase": 0.0, "hit": true })
	_prev_beat_count = _ship.beat_count

	# Spawn miss burst on FAILED entry.
	if state == Ship.TackState.FAILED and _prev_tack_state == Ship.TackState.RHYTHM:
		_bursts.append({ "phase": 0.0, "hit": false })
	_prev_tack_state = state

	for b in _bursts:
		b["phase"] += delta / burst_duration
	_bursts = _bursts.filter(func(b): return b["phase"] < 1.0)

	queue_redraw()


func _draw() -> void:
	if _alpha < 0.01 or _ship == null:
		return

	var vp: Vector2 = get_viewport_rect().size
	var tx: float = (vp.x - track_width) * 0.5
	var ty: float = track_y_offset

	var state: int = _ship.tack_state
	var active: bool = (state == Ship.TackState.COUNTDOWN or state == Ship.TackState.RHYTHM)

	# Background.
	var bg: Color = bg_active_color if active else bg_idle_color
	bg.a *= _alpha
	draw_rect(Rect2(tx, ty, track_width, track_height), bg, true)
	var bd: Color = border_color
	bd.a *= _alpha
	draw_rect(Rect2(tx, ty, track_width, track_height), bd, false, 1.0)

	# Hit-zone vertical line.
	var hz_x: float = tx + hit_zone_x
	var hz: Color = hit_zone_color
	hz.a *= _alpha
	draw_line(Vector2(hz_x, ty), Vector2(hz_x, ty + track_height), hz, 2.0)

	# Beat markers (visible from COUNTDOWN onward until tack ends).
	var show_markers: bool = _ship.beats_to_next_beat < float(lookahead_beats) + 2.0
	if active or show_markers:
		_draw_markers(tx, ty)

	# Impulse bar.
	var bar_h: float = track_height
	var bx: float = tx + track_width + impulse_bar_gap
	_draw_impulse_bar(bx, ty, bar_h)

	# Burst animations at the hit zone.
	for b in _bursts:
		var t: float = b["phase"]
		var r: float = lerpf(track_height * 0.4, track_height * 1.4, t)
		var bst_c: Color = hit_color if b["hit"] else miss_color
		bst_c.a = (1.0 - t) * _alpha
		draw_arc(Vector2(hz_x, ty + track_height * 0.5), r, 0.0, TAU, 24, bst_c, 2.5)

	# Beat counter above the impulse bar.
	if _ship.beat_count > 0:
		_draw_beat_counter(bx, ty, bar_h)


func _draw_markers(tx: float, ty: float) -> void:
	var beat_spacing: float = (track_width - hit_zone_x) / float(lookahead_beats)
	# Half-width of each marker rect in pixels (= window expressed in screen space).
	var window_px: float = (_ship.beat_window_s / _ship.beat_tempo_s) * beat_spacing

	var my: float = ty + marker_margin
	var mh: float = track_height - marker_margin * 2.0
	var cy: float = ty + track_height * 0.5

	# Loop one extra beat beyond the visible area so the next marker is always
	# pre-loading off-screen right and slides in smoothly rather than popping.
	for i in range(lookahead_beats + 1):
		# Center of this beat in beats from hit zone.
		var beats_away: float = _ship.beats_to_next_beat + float(i)
		var center_x: float = hit_zone_x + beats_away * beat_spacing

		var left_x: float  = center_x - window_px
		var right_x: float = center_x + window_px

		# Skip if entirely off-screen.
		if right_x < 0.0 or left_x > track_width:
			continue

		# Is the hit zone currently inside this marker's window?
		var in_window: bool = (i == 0) and left_x <= hit_zone_x and hit_zone_x <= right_x

		var mc: Color = marker_window_color if in_window else marker_idle_color
		mc.a *= _alpha

		# Clip to track bounds.
		var draw_left: float  = maxf(left_x, 0.0)
		var draw_right: float = minf(right_x, track_width)
		var rect_w: float = draw_right - draw_left
		if rect_w <= 0.0:
			continue

		draw_rect(Rect2(tx + draw_left, my, rect_w, mh), mc, true)
		# Thin dark outline so it reads on any background.
		draw_rect(Rect2(tx + draw_left, my, rect_w, mh), Color(0, 0, 0, 0.35 * _alpha), false, 1.0)


func _draw_impulse_bar(bx: float, ty: float, bar_h: float) -> void:
	var ibg: Color = impulse_bg_color
	ibg.a *= _alpha
	draw_rect(Rect2(bx, ty, impulse_bar_width, bar_h), ibg, true)

	var reference_max: float = _ship.beat_impulse_base * _ship.ship_length * 4.0
	if reference_max > 0.0:
		var fill: float = clampf(_ship.accumulated_impulse / reference_max, 0.0, 1.0)
		if fill > 0.0:
			var fill_h: float = bar_h * fill
			var ic: Color = impulse_bar_color
			ic.a *= _alpha
			draw_rect(Rect2(bx, ty + bar_h - fill_h, impulse_bar_width, fill_h), ic, true)

	var bc: Color = border_color
	bc.a *= _alpha * 0.7
	draw_rect(Rect2(bx, ty, impulse_bar_width, bar_h), bc, false, 1.0)


func _draw_beat_counter(bx: float, ty: float, _bar_h: float) -> void:
	var font: Font = ThemeDB.fallback_font
	var size: int = 16
	var text: String = "×%d" % _ship.beat_count
	var t_size: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1.0, size)
	var pos: Vector2 = Vector2(bx + impulse_bar_width * 0.5 - t_size.x * 0.5, ty - 4.0)
	var c: Color = impulse_bar_color
	c.a = _alpha * 0.9
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, -1.0, size, c)
