extends Camera2D
# Top-level camera that frames the Ship plus any players who have walked
# ashore. Each frame:
#   - target_position = centroid of (Ship + ashore players).
#   - target_zoom     = smallest zoom that fits all tracked points within
#                       `viewport - 2*padding`, clamped to [min_zoom, max_zoom].
# Position and zoom both lerp toward the target so movement stays smooth.
#
# Ashore detection: players with `is_ashore == true` (set by player.gd).

@export var min_zoom: float = 0.5  # most zoomed out
@export var max_zoom: float = 1.5  # most zoomed in
@export var padding_px: float = 240.0
@export var smooth_rate: float = 5.0

# --- Spider-Man-style swing camera (M5.6.1) ---
# During DEPLOYED_BITTEN with non-trivial tangential speed, the camera:
#  - leads the ship along its velocity vector (look ahead into the arc),
#  - pulls back via extra bbox padding (zoom-out punch).
# Both fade in/out smoothly through the existing centroid + zoom lerp,
# so no separate state machine is needed.
@export var swing_lead_distance: float = 80.0
@export var swing_lead_ref_speed: float = 150.0
@export var swing_zoom_padding: float = 120.0

# Camera shake (M5.6.3). One-shot jolt called from anchor.gd's _do_catch().
# `shake(magnitude)` sets `_shake_offset` to a random unit vector × mag;
# each frame the offset is applied via the built-in `offset` property and
# lerped back to zero at `shake_decay_rate`. Using `offset` (not
# global_position) means the framing lerp doesn't chase the shake.
@export var shake_decay_rate: float = 15.0

var _shake_offset: Vector2 = Vector2.ZERO

var _ship: Node2D = null
var _anchor: Node = null
var _players: Array = []


func shake(magnitude: float) -> void:
	var angle: float = randf() * TAU
	_shake_offset = Vector2(cos(angle), sin(angle)) * magnitude


# Directional camera jolt — same `_shake_offset` state and decay loop as
# shake(), but the offset is set along the supplied direction instead of
# randomly. Used by anchor.gd on release so the jolt reads as "ship flung
# in this direction." Falls back to a random shake if direction is ~zero.
func punch(direction: Vector2, magnitude: float) -> void:
	if direction.length_squared() < 0.0001:
		shake(magnitude)
		return
	_shake_offset = direction.normalized() * magnitude


func _ready() -> void:
	make_current()
	_ship = get_node_or_null("/root/Main/Ship") as Node2D
	_anchor = get_node_or_null("/root/Main/Ship/Anchor")
	# Snap to ship on the first frame to avoid a visual blink from (0,0).
	if _ship != null:
		global_position = _ship.global_position


func _process(delta: float) -> void:
	if _ship == null:
		return
	var pts: PackedVector2Array = PackedVector2Array()
	pts.append(_ship.global_position)
	var ashore_count: int = 0
	for p in get_tree().get_nodes_in_group("players"):
		if p is Node2D and "is_ashore" in p and p.is_ashore:
			pts.append((p as Node2D).global_position)
			ashore_count += 1

	var centroid: Vector2 = Vector2.ZERO
	for pt in pts:
		centroid += pt
	centroid /= float(pts.size())

	# Swing-mode adjustments (M5.6.1): only when the anchor is biting AND
	# we're not splitting framing across ashore players (the lead offset
	# could shove an ashore player off-screen).
	var swing_active: bool = ashore_count == 0 \
		and _anchor != null \
		and "state" in _anchor \
		and _anchor.state == Anchor.State.DEPLOYED_BITTEN
	var extra_pad: float = 0.0
	if swing_active and "velocity" in _ship:
		var v: Vector2 = _ship.velocity
		var v_len: float = v.length()
		if v_len > 1.0:
			var lead_scale: float = clampf(v_len / maxf(swing_lead_ref_speed, 1.0), 0.0, 1.0)
			centroid += (v / v_len) * swing_lead_distance * lead_scale
		extra_pad = swing_zoom_padding

	# Bounding-box span of tracked points.
	var min_p: Vector2 = pts[0]
	var max_p: Vector2 = pts[0]
	for pt in pts:
		min_p = min_p.min(pt)
		max_p = max_p.max(pt)
	var span: Vector2 = max_p - min_p

	# Target zoom: the Camera2D zoom acts as a multiplier where >1 = zoom in,
	# <1 = zoom out. We need the visible area to be >= span + 2*padding on
	# each axis. visible_area = viewport / zoom, so zoom = viewport / visible.
	var vp: Vector2 = get_viewport_rect().size
	var needed_w: float = span.x + (padding_px + extra_pad) * 2.0
	var needed_h: float = span.y + (padding_px + extra_pad) * 2.0
	# zoom_x so vp.x / zoom_x >= needed_w → zoom_x <= vp.x / needed_w.
	var zx: float = vp.x / maxf(needed_w, 1.0)
	var zy: float = vp.y / maxf(needed_h, 1.0)
	var z: float = clampf(minf(zx, zy), min_zoom, max_zoom)

	var step: float = clampf(smooth_rate * delta, 0.0, 1.0)
	global_position = global_position.lerp(centroid, step)
	zoom = zoom.lerp(Vector2(z, z), step)

	# Apply the catch-shake on top of the lerped framing via the built-in
	# `offset` property so the lerp toward centroid doesn't chase it.
	offset = _shake_offset
	_shake_offset = _shake_offset.lerp(Vector2.ZERO, clampf(shake_decay_rate * delta, 0.0, 1.0))
