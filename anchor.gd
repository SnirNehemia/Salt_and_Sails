extends Node2D
class_name Anchor
# Tethered anchor — drops behind the ship via the Wheel station's S/W keys.
# Once "bitten," the rope acts as a one-sided damped spring (M5.6.2): the
# ship can move freely INSIDE a circle of radius `rope_length` around the
# anchor; when it tries to leave, a spring + damper pulls it back. The
# ship can briefly stretch the rope past `rope_length` — that small
# "give" is what sells the rope as physical instead of as a wall.
# This produces:
#   - Brake (degenerate case): drop with near-zero speed → ship coasts
#     into the rope, stretches it slightly, springs back, settles.
#   - Slingshot: drop with speed and a perpendicular aim → ship arcs around
#     the anchor while preserving tangential velocity.
#
# Sails-add-thrust during bite: the constraint absorbs the radial part of any
# thrust applied by the existing ship physics; the tangential part is
# preserved. So raising sails mid-swing speeds up the orbit.
#
# Natural rotation: while the rope is taut and no manual steering input is
# given, the ship's hull lerps toward facing its velocity direction (so the
# bow tracks the swing arc). Manual A/D at the wheel overrides this.
#
# Sail gate: the AIM gesture only starts if sails are below
# `bite_sail_threshold`. No "drag" state — anchor either bites on drop or
# you couldn't aim in the first place.

enum State { STOWED, AIMING, DEPLOYED_BITTEN, RAISING }

# --- Tunables ---

# Taut-rope radius. Halved from M5.6 v1 for tighter slingshots.
@export var rope_length: float = 150.0

# How far behind the ship the anchor is positioned during AIMING / drop.
# Set to 80% of rope_length (120 vs 150) so the rope is slack at drop:
# the ship drifts ~30 px before the rope catches. This "run-up" prevents
# the jerk of an immediately-taut brake; for slingshots it reads as the
# rope briefly "flying out" before the arc begins.
@export var drop_distance: float = 120.0

# Max ± aim offset from "directly behind" the ship, in degrees.
@export var aim_arc_degrees: float = 90.0

# How fast A/D sweeps the aim angle while AIMING.
@export var aim_turn_rate: float = 90.0

# Sail level below which the anchor can be aimed/dropped. Above this, the
# anchor gesture is silently unavailable (S does nothing at the wheel).
@export var bite_sail_threshold: float = 0.76

# Seconds for the W-press raise animation to retract the anchor to the ship.
@export var raise_duration: float = 0.4

# How fast the ship's heading lerps toward its velocity direction during a
# taut swing (with no manual steering input). Lower = heavier, more ship-like.
@export var swing_align_rate: float = 4.0

# Minimum ship speed (px/sec) below which auto-alignment is suppressed.
@export var swing_align_min_speed: float = 5.0

# --- Spider-Man-style swing feel (M5.6.1) ---
# Tangential whip: fakes the gravity-driven pendulum acceleration. While
# the rope is taut, push the ship along its current tangential velocity
# direction. Speed-scaled so slow swings get a gentle nudge and fast
# swings whip hard — closer to real pendulum behavior than a flat boost.
@export var whip_accel: float = 35.0
@export var whip_ref_speed: float = 100.0
@export var whip_max_scale: float = 1.5
@export var whip_min_speed: float = 10.0

# Rope-bite impulse: a brief tangential kick the instant the rope catches.
# Sells the "yoink" moment — energy transfer from the ship's momentum into
# the rope-and-arc system. Suppressed at standstill so parking doesn't get
# a free boost.
@export var bite_impulse_speed: float = 30.0
@export var bite_impulse_min_speed: float = 20.0

# --- Soft-rope spring (M5.6.2) ---
# The rope is a one-sided damped spring rather than a hard distance pin.
# When the ship stretches past `rope_length`, the spring pulls inward
# (decel = stretch * rope_stiffness) and the damper bleeds outward radial
# velocity. The damper is PROGRESSIVE: it scales from `rope_damping` at
# zero stretch up to `rope_hard_damp` at `rope_max_stretch`. At high
# stretch the hard damper aggressively absorbs outward radial velocity
# before it can build, eliminating the discrete "bump" that occurred when
# the old failsafe position-snap fired. No position teleportation — only
# velocity modification — so land-collision in ship.gd stays authoritative.
@export var rope_stiffness: float = 100.0
@export var rope_damping: float = 8.0        # damping at zero stretch (gentle bounce feel)
@export var rope_hard_damp: float = 300.0    # damping at full stretch (absorbs bump impulses)
@export var rope_max_stretch: float = 50.0   # stretch at which damping reaches rope_hard_damp

# Visuals.
@export var anchor_color: Color = Color(0.15, 0.15, 0.18, 1.0)
@export var ghost_color: Color = Color(0.15, 0.15, 0.18, 0.4)
@export var rope_color: Color = Color(0.35, 0.22, 0.12, 0.9)
@export var rope_thickness: float = 2.0
@export var anchor_size: float = 12.0

# --- State ---

var state: int = State.STOWED

# Aim angle in degrees relative to "directly behind" (ship-local -X axis).
var aim_angle_degrees: float = 0.0

# World-space position of the deployed anchor. Read by _draw and the rope
# constraint. Frozen at BITTEN; lerps toward ship.position during RAISING.
var _anchor_world_pos: Vector2 = Vector2.ZERO

# Raise-animation bookkeeping.
var _raise_start_pos: Vector2 = Vector2.ZERO
var _raise_elapsed: float = 0.0

@onready var _ship: Ship = get_parent() as Ship
@onready var _sails: Node = get_node_or_null("/root/Main/Ship/Sails")


func _process(_delta: float) -> void:
	queue_redraw()


func _physics_process(delta: float) -> void:
	if state == State.RAISING:
		_raise_elapsed += delta
		var t: float = clampf(_raise_elapsed / maxf(raise_duration, 0.0001), 0.0, 1.0)
		_anchor_world_pos = _raise_start_pos.lerp(_ship.position, t)
		if t >= 1.0:
			state = State.STOWED


# --- Public API called by wheel.gd ---

func start_aiming() -> void:
	if state != State.STOWED:
		return
	# Sail gate: anchor is only available when sails are folded enough.
	if _current_sail_level() >= bite_sail_threshold:
		return
	state = State.AIMING
	aim_angle_degrees = 0.0


func update_aim(input_axis: float, delta: float) -> void:
	if state != State.AIMING:
		return
	aim_angle_degrees = clampf(
		aim_angle_degrees + input_axis * aim_turn_rate * delta,
		-aim_arc_degrees,
		aim_arc_degrees
	)


func cancel() -> void:
	if state != State.AIMING:
		return
	state = State.STOWED
	aim_angle_degrees = 0.0


func drop() -> void:
	if state != State.AIMING:
		return
	_anchor_world_pos = _aim_world_point(aim_angle_degrees)
	state = State.DEPLOYED_BITTEN
	# Bite impulse (M5.6.1): kick the ship along the tangent of the rope
	# the instant it bites. Sells the moment of energy transfer. No kick
	# at standstill (parking shouldn't get free speed).
	if _ship != null:
		var rope_vec: Vector2 = _ship.position - _anchor_world_pos
		var d: float = rope_vec.length()
		if d > 0.001:
			var rope_out: Vector2 = rope_vec / d
			var v: Vector2 = _ship.velocity
			var v_t: Vector2 = v - rope_out * v.dot(rope_out)
			if v_t.length() > bite_impulse_min_speed:
				_ship.velocity += v_t.normalized() * bite_impulse_speed


func raise_anchor() -> void:
	if state != State.DEPLOYED_BITTEN:
		return
	state = State.RAISING
	_raise_start_pos = _anchor_world_pos
	_raise_elapsed = 0.0


# Called by ship.gd at the END of its _physics_process, after the per-axis
# position update. M5.6.2: replaced the M5.6 hard-snap distance constraint
# with a damped spring — when the ship stretches past rope_length, a
# spring decel + damping pulls it back over a few frames instead of
# teleporting. This is what gives the rope its "give" on brakes AND
# fixes the M5.6.1 land-drag bug (the hard snap could teleport the ship
# onto land that the per-axis check in ship.gd would have blocked; the
# spring only modifies velocity, which IS subject to the per-axis check
# next frame).
func apply_rope_constraint(ship: Ship, delta: float) -> void:
	if state != State.DEPLOYED_BITTEN:
		return
	var rope_vec: Vector2 = ship.position - _anchor_world_pos
	var d: float = rope_vec.length()
	if d <= rope_length:
		return  # slack — ship is inside the circle
	var dir: Vector2 = rope_vec / d
	var stretch: float = d - rope_length
	var v_radial: float = ship.velocity.dot(dir)

	# Progressive damper: scale from rope_damping (at zero stretch) up to
	# rope_hard_damp (at rope_max_stretch). At high stretch the large damping
	# coefficient absorbs outward radial velocity within a single frame,
	# preventing the discrete "bump" that a position snap would cause.
	# Asymmetric (max with 0) so the rope only resists motion AWAY from anchor.
	var stretch_ratio: float = clampf(stretch / maxf(rope_max_stretch, 0.001), 0.0, 1.0)
	var effective_damp: float = lerpf(rope_damping, rope_hard_damp, stretch_ratio)
	var spring_decel: float = stretch * rope_stiffness
	var damp_decel: float = maxf(v_radial, 0.0) * effective_damp
	ship.velocity -= dir * (spring_decel + damp_decel) * delta

	# Tangential whip (M5.6.1): fake the pendulum's gravity acceleration.
	# Extract the tangential component explicitly — the spring may leave a
	# small inward radial component in ship.velocity which we don't want
	# the whip to push along.
	var v_t_vec: Vector2 = ship.velocity - dir * ship.velocity.dot(dir)
	var v_t: float = v_t_vec.length()
	if v_t > whip_min_speed:
		var scale: float = clampf(v_t / whip_ref_speed, 0.0, whip_max_scale)
		ship.velocity += (v_t_vec / v_t) * whip_accel * scale * delta

	# Natural rotation: align hull with the TANGENTIAL velocity direction.
	# Using total velocity.angle() was wrong — during a brake the spring
	# bounces the ship radially (back toward the anchor), which made the
	# hull spin 180° to face the reverse direction. Gating on v_t and
	# rotating toward v_t_vec.angle() means the hull only tracks the
	# swinging arc direction; pure radial bounces don't rotate it.
	var steer: float = 0.0
	if ship.wheel != null and "steering" in ship.wheel:
		steer = ship.wheel.steering
	if absf(steer) > 0.01:
		return
	if v_t < swing_align_min_speed:
		return
	var desired: float = v_t_vec.angle()
	var diff: float = wrapf(desired - ship.rotation, -PI, PI)
	ship.rotation += diff * clampf(swing_align_rate * delta, 0.0, 1.0)


# --- Helpers ---

func _current_sail_level() -> float:
	if _sails != null and "sail_level" in _sails:
		return _sails.sail_level
	return 0.0


# Stern in ship-local space is -X. Rotate by aim_angle to get the aim direction.
# Returns the world-space drop point.
func _aim_world_point(angle_deg: float) -> Vector2:
	if _ship == null:
		return global_position
	var local_dir: Vector2 = Vector2.LEFT.rotated(deg_to_rad(angle_deg))
	var world_dir: Vector2 = local_dir.rotated(_ship.rotation)
	return _ship.position + world_dir * drop_distance


# --- Drawing ---
# We're a child of Ship (which rotates). Convert all world positions to
# anchor-local via to_local so the visuals sit correctly regardless of
# parent rotation.

func _draw() -> void:
	if _ship == null:
		return
	match state:
		State.STOWED:
			pass
		State.AIMING:
			var ghost_world: Vector2 = _aim_world_point(aim_angle_degrees)
			_draw_square(to_local(ghost_world), anchor_size, ghost_color)
		State.DEPLOYED_BITTEN, State.RAISING:
			var anchor_local: Vector2 = to_local(_anchor_world_pos)
			var ship_local: Vector2 = to_local(_ship.position)
			draw_line(ship_local, anchor_local, rope_color, rope_thickness)
			_draw_square(anchor_local, anchor_size, anchor_color)


func _draw_square(center: Vector2, side: float, c: Color) -> void:
	var half: float = side * 0.5
	var rect: PackedVector2Array = PackedVector2Array([
		center + Vector2(-half, -half),
		center + Vector2(half, -half),
		center + Vector2(half, half),
		center + Vector2(-half, half),
	])
	draw_colored_polygon(rect, c)
