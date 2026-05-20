extends Node2D
# Visual sail indicator (M4.5 polish per §4b addendum).
#
# Replaces the old "Sails: X%" text. Communicates BOTH continuous tack
# state AND discrete tack verdicts via two visual channels:
#
#   Continuous (every frame):
#     - Yard (brown beam) + sail (white, gray fold stripes) unfurling
#       downward as sail_level rises.
#     - Sail color tint matches tack phase:
#         NORMAL        → neutral white
#         TACK_WARNING  → fades white → pastel YELLOW over the countdown
#         TACK_WINDOW   → pastel ORANGE, sail pulses (small scale wobble)
#         IRONS_STALLED → pastel RED
#         TACK_GRACE    → pastel GREEN
#     - Countdown RING drawn around the sail. Fills clockwise during the
#       yellow countdown; full ring during the orange window.
#     - Sail-icon TILT: small ambient rotation proportional to wind
#       direction relative to ship heading (windward hint).
#
#   One-shot verdict burst (~0.4 s on state transition):
#     - Success (TACK_GRACE entry): expanding GREEN ring + sail-icon SWING.
#     - Failure (IRONS_STALLED entry): RED ring pulse + sail-icon SHUDDER.
#
# Drawing pivot is the top-center of the yard so the sail "hangs" — any
# rotation/scale makes it swing like a pendulum.
#
# Temporary placeholder. M7's polish pass will replace this with real art.

# --- Tunables ---

# Yard.
@export var yard_width: float = 130.0
@export var yard_height: float = 12.0
@export var yard_color: Color = Color(0.42, 0.27, 0.15, 1.0)

# Sail body.
@export var sail_max_height: float = 95.0
@export var sail_inset: float = 6.0
@export var sail_color: Color = Color(0.96, 0.95, 0.92, 1.0)
@export var sail_shadow_color: Color = Color(0.72, 0.71, 0.68, 1.0)
@export var fold_count: int = 3
@export var fold_width: float = 4.0

# Pastel tints applied to the sail per state.
@export var pastel_yellow: Color = Color(1.0, 0.96, 0.55, 1.0)
@export var pastel_orange: Color = Color(1.0, 0.78, 0.5, 1.0)
@export var pastel_red: Color = Color(1.0, 0.6, 0.6, 1.0)
@export var pastel_green: Color = Color(0.65, 0.95, 0.7, 1.0)

# Countdown ring.
@export var ring_radius: float = 78.0
@export var ring_thickness: float = 5.0
@export var ring_yellow: Color = Color(1.0, 0.96, 0.55, 1.0)
@export var ring_orange: Color = Color(1.0, 0.72, 0.4, 1.0)

# Pulse during the orange window.
@export var pulse_amplitude: float = 0.10  # ±10% scale
@export var pulse_frequency: float = 4.0   # Hz

# Verdict burst (one-shot, on state transition into GRACE or STALLED).
@export var burst_duration: float = 0.4
@export var burst_radius_start: float = 78.0
@export var burst_radius_end: float = 130.0
@export var burst_thickness: float = 6.0
@export var burst_green: Color = Color(0.55, 1.0, 0.65, 1.0)
@export var burst_red: Color = Color(1.0, 0.55, 0.55, 1.0)

# Sail-icon motion cues paired with the verdict.
@export var swing_amplitude_degrees: float = 22.0
@export var shudder_amplitude_degrees: float = 5.0
@export var shudder_frequency: float = 18.0  # Hz

# Ambient wind-direction tilt (subtle, always on while wind exists).
@export var wind_tilt_max_degrees: float = 12.0

# --- State (runtime, read from other scripts) ---

var _sails: Node = null
var _ship: Ship = null
var _wind: Node = null

# Tack-transition tracking, to trigger one-shot bursts.
var _prev_tack_state: int = -1
var _burst_time: float = -1.0  # < 0 means inactive
var _burst_is_success: bool = false


func _ready() -> void:
	_sails = get_node_or_null("/root/Main/Ship/Sails")
	_ship = get_node_or_null("/root/Main/Ship") as Ship
	_wind = get_node_or_null("/root/Main/Wind")


func _process(delta: float) -> void:
	# Detect transitions into the two terminal states to fire the bursts.
	if _ship != null and _ship.tack_state != _prev_tack_state:
		if _ship.tack_state == Ship.TackState.TACK_GRACE:
			_burst_time = 0.0
			_burst_is_success = true
		elif _ship.tack_state == Ship.TackState.IRONS_STALLED:
			_burst_time = 0.0
			_burst_is_success = false
		_prev_tack_state = _ship.tack_state

	if _burst_time >= 0.0:
		_burst_time += delta
		if _burst_time >= burst_duration:
			_burst_time = -1.0  # End burst

	queue_redraw()


func _draw() -> void:
	# Icon center used for ring + burst (in node-local coords; pivot is at
	# (0, 0), the top-center of the yard, so the icon extends from
	# x in [-yard_width/2, yard_width/2] and y in [0, yard_height + sail_max_height]).
	var icon_center: Vector2 = Vector2(0, yard_height + sail_max_height * 0.5)

	# --- Layer 1: transformed icon (yard + sail with rotation/scale) ---
	var icon_rotation: float = _compute_icon_rotation()
	var icon_scale: float = _compute_icon_scale()
	# Pivot at (0, 0): top-center of the yard.
	draw_set_transform(Vector2.ZERO, icon_rotation, Vector2(icon_scale, icon_scale))

	# Yard.
	draw_rect(Rect2(-yard_width * 0.5, 0, yard_width, yard_height), yard_color, true)

	# Sail.
	if _sails != null:
		var sail_level: float = _sails.sail_level
		var render_height: float = sail_level * sail_max_height
		if render_height > 0.5:
			var tint: Color = _resolve_sail_tint()
			var sail_x: float = -yard_width * 0.5 + sail_inset
			var sail_w: float = yard_width - 2.0 * sail_inset
			var sail_y: float = yard_height
			draw_rect(Rect2(sail_x, sail_y, sail_w, render_height), sail_color * tint, true)
			for i in range(fold_count):
				var t_fold: float = float(i + 1) / float(fold_count + 1)
				var fx: float = sail_x + (sail_w - fold_width) * t_fold
				draw_rect(Rect2(fx, sail_y, fold_width, render_height), sail_shadow_color * tint, true)

	# Reset transform for the un-transformed overlay drawings below.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# --- Layer 2: countdown ring ---
	if _ship != null:
		var ring_color: Color
		var ring_fill: float = 0.0
		match _ship.tack_state:
			Ship.TackState.TACK_WARNING:
				# Warning: ring fills clockwise from empty to full.
				ring_color = ring_yellow
				ring_fill = _ship.get_tack_progress()
			Ship.TackState.TACK_WINDOW:
				# Window: ring drains from full back to empty — when it
				# hits zero, the tack fails.
				ring_color = ring_orange
				ring_fill = 1.0 - _ship.get_tack_progress()
			_:
				ring_fill = 0.0
		if ring_fill > 0.0:
			var start_a: float = -PI * 0.5  # Top of the circle.
			var end_a: float = start_a + ring_fill * TAU
			draw_arc(icon_center, ring_radius, start_a, end_a, 48, ring_color, ring_thickness, true)

	# --- Layer 3: verdict burst (above everything) ---
	if _burst_time >= 0.0:
		var t: float = _burst_time / burst_duration
		var r: float = lerpf(burst_radius_start, burst_radius_end, t)
		var burst_color: Color = burst_green if _burst_is_success else burst_red
		burst_color.a = 1.0 - t
		draw_arc(icon_center, r, 0.0, TAU, 64, burst_color, burst_thickness, true)


func _resolve_sail_tint() -> Color:
	if _ship == null:
		return Color(1, 1, 1, 1)
	match _ship.tack_state:
		Ship.TackState.TACK_WARNING:
			return Color(1, 1, 1, 1).lerp(pastel_yellow, _ship.get_tack_progress())
		Ship.TackState.TACK_WINDOW:
			return pastel_orange
		Ship.TackState.IRONS_STALLED:
			return pastel_red
		Ship.TackState.TACK_GRACE:
			return pastel_green
	return Color(1, 1, 1, 1)


func _compute_icon_rotation() -> float:
	var rot: float = 0.0

	# Ambient wind tilt: rotate the icon toward "where the wind blows on me".
	# Sign convention: wind blowing toward ship's port (left) tilts the icon
	# clockwise (visually rightward), like a sail bulging downwind.
	if _wind != null and _ship != null:
		var ship_fwd: Vector2 = Vector2.RIGHT.rotated(_ship.rotation)
		var ship_port: Vector2 = ship_fwd.rotated(-PI * 0.5)
		var wind_to_port: float = _wind.wind_direction.dot(ship_port)
		rot += deg_to_rad(wind_tilt_max_degrees * wind_to_port)

	# Verdict motion: swing (success) or shudder (failure). Half-sine swing
	# for success peaks at t=0.5. Shudder is high-freq decaying jitter.
	if _burst_time >= 0.0:
		var t: float = _burst_time / burst_duration
		if _burst_is_success:
			rot += deg_to_rad(swing_amplitude_degrees * sin(t * PI))
		else:
			rot += deg_to_rad(shudder_amplitude_degrees * sin(t * shudder_frequency * TAU) * (1.0 - t))

	return rot


func _compute_icon_scale() -> float:
	if _ship != null and _ship.tack_state == Ship.TackState.TACK_WINDOW:
		var phase: float = Time.get_ticks_msec() * 0.001 * pulse_frequency * TAU
		return 1.0 + pulse_amplitude * sin(phase)
	return 1.0
