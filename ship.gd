extends Node2D
# Ship — heading + velocity. Steering comes from the Wheel station, thrust
# scales with sail_level from the Sails station. Both nodes are wired in
# ship.tscn via @export.
# Physics are written in "ship-length" units so the feel stays consistent
# as the ship is resized: `ship_length` is the only pixel-scale knob.
# `mass` divides accelerations (linear and angular) but does not change
# top speeds — heavier ships take longer to wind up.

# --- Ship identity ---

# Bow-to-stern length in pixels. Must match the hull polygon in ship.tscn.
# All linear speeds and accelerations are multiplied by this to convert
# normalized tunables below into pixel units.
@export var ship_length: float = 150.0

# Inertia multiplier. 1.0 = baseline. 2.0 = takes twice as long to reach
# top speed and full turn rate (top speed and max turn rate themselves are
# unchanged). Future: heavier ship hulls / damaged ship = higher mass.
@export var mass: float = 1.0

# --- Linear motion (normalized — independent of ship size) ---

# Top speed in ship-lengths per second.
@export var max_speed: float = 1.4

# Forward thrust in ship-lengths per sec² (before mass divides it).
@export var thrust: float = 0.46

# Drag along the ship's heading (per second). Low = ship glides forward.
@export var forward_drag: float = 0.3

# Drag perpendicular to the ship's heading (per second). High = hull
# "grips" the water sideways, so velocity realigns with heading instead
# of skidding. Low = hovercraft / spaceship feel.
@export var lateral_drag: float = 3.0

# --- Angular motion (in rad/s — independent of ship size) ---

# Max turn rate when wheel is held at full speed.
# Combined with max_speed this sets the minimum turn radius:
#   radius_in_lengths ≈ max_speed / max_turn_rate.
@export var max_turn_rate: float = 1.0

# How fast the wheel reaches max_turn_rate (rad/s², before mass divides it).
@export var turn_accel: float = 1.5

# Decay rate of angular velocity when wheel is released (per second).
@export var angular_drag: float = 3.0

# At standstill, turn rate is multiplied by this. At max_speed, by 1.0.
# A stalled ship barely turns — creates real tension near hazards.
@export var turn_scale_at_zero_speed: float = 0.2

# --- Stations the ship reads from ---

# Wheel station — provides `steering` (-1..+1).
@onready var wheel: Node = $Wheel

# Sails station — provides `sail_level` (0..1).
@onready var sails: Node = $Sails

# Wind node in the world — provides `wind_direction` (Vector2) and
# `wind_strength` (float). Read each frame for the alignment formula.
@onready var _wind: Node = get_node_or_null("/root/Main/Wind")

# --- Runtime state ---

var velocity: Vector2 = Vector2.ZERO
var angular_velocity: float = 0.0


func _physics_process(delta: float) -> void:
	# Resolve normalized tunables into pixel-space physics for this frame.
	var max_speed_px: float = max_speed * ship_length
	var thrust_px: float = thrust * ship_length / mass
	var eff_turn_accel: float = turn_accel / mass

	# Pull steering from the wheel station (0 if nobody at the wheel).
	var steer: float = wheel.steering if wheel != null else 0.0

	# Pull sail level from the sails station (0 if no sails configured).
	var sail_level: float = sails.sail_level if sails != null else 0.0

	# Turn rate scales with current speed so a stalled ship barely turns.
	var speed_ratio: float = clamp(velocity.length() / max_speed_px, 0.0, 1.0)
	var turn_scale: float = lerp(turn_scale_at_zero_speed, 1.0, speed_ratio)

	# Active steering ramps toward target turn rate; releasing decays to 0.
	# Two separate cases avoids drag fighting input.
	if absf(steer) > 0.01:
		var target_turn_rate: float = steer * max_turn_rate * turn_scale
		angular_velocity = move_toward(angular_velocity, target_turn_rate, eff_turn_accel * delta)
	else:
		angular_velocity = move_toward(angular_velocity, 0.0, angular_drag * delta)

	rotation += angular_velocity * delta

	# Forward thrust formula: thrust * sail_level * alignment * wind_strength.
	# In Godot 2D, rotation 0 points right, so forward = (cos, sin) = Vector2.RIGHT rotated.
	var forward: Vector2 = Vector2.RIGHT.rotated(rotation)

	# Alignment factor. Raw value (0..1) is high when sailing with the wind
	# and low when sailing into it. We then lerp from `min_alignment` to 1.0
	# so the curve has a soft floor — even against the wind the ship gets
	# `min_alignment` of its thrust, never fully dead.
	var alignment: float = 1.0
	var wind_str: float = 1.0
	if _wind != null:
		var raw: float = (forward.dot(_wind.wind_direction) + 1.0) * 0.5
		alignment = lerpf(_wind.min_alignment, 1.0, raw)
		wind_str = _wind.wind_strength

	velocity += forward * thrust_px * sail_level * alignment * wind_str * delta

	# Split velocity into forward and lateral components, apply different drags.
	# Lateral drag is high so the hull "grips" the water and velocity realigns
	# with heading instead of skidding sideways.
	var forward_vel: Vector2 = forward * velocity.dot(forward)
	var lateral_vel: Vector2 = velocity - forward_vel
	forward_vel *= 1.0 - clamp(forward_drag * delta, 0.0, 1.0)
	lateral_vel *= 1.0 - clamp(lateral_drag * delta, 0.0, 1.0)
	velocity = forward_vel + lateral_vel

	# Speed cap (in pixel units).
	if velocity.length() > max_speed_px:
		velocity = velocity.normalized() * max_speed_px

	position += velocity * delta
