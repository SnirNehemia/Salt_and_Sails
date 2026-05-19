extends Node2D
# Ship — heading + velocity with constant forward thrust.
# M1: one player steers with p1_left / p1_right. No sails, no wind yet.
# Tunables below are the knobs for boat *feel* — tweak freely.

# --- Tunables (boat feel lives here) ---

# Constant forward acceleration along the ship's heading (pixels/sec^2).
@export var thrust: float = 60.0

# Hard cap on linear speed (pixels/sec).
@export var max_speed: float = 180.0

# Drag along the ship's heading (per second). Low = ship glides forward.
@export var forward_drag: float = 0.4

# Drag perpendicular to the ship's heading (per second). HIGH = the hull
# "grips" the water sideways, so velocity realigns with heading instead of
# skidding. Low values feel like a hovercraft / spaceship.
@export var lateral_drag: float = 3.0

# How hard the wheel pushes angular velocity when held (radians/sec^2).
@export var turn_accel: float = 1.5

# Cap on how fast the ship can rotate (radians/sec).
# Combined with max_speed this sets the minimum turn radius:
#   radius ≈ max_speed / max_turn_rate  → 180 / 1.0 = ~180 px (~360 px circle).
@export var max_turn_rate: float = 1.0

# Angular drag (per second). Higher = wheel re-centers faster when released.
@export var angular_drag: float = 3.0

# Turn-rate-scales-with-speed: at 0 speed, turning is multiplied by this.
# At max_speed, it's multiplied by 1.0. A stalled ship barely turns.
# (This is the §4 tension knob — preview of M4 feel; safe to leave for now.)
@export var turn_scale_at_zero_speed: float = 0.2

# --- Runtime state ---

var velocity: Vector2 = Vector2.ZERO
var angular_velocity: float = 0.0


func _physics_process(delta: float) -> void:
	# Read steering input (-1 left, +1 right, 0 none).
	var steer: float = Input.get_axis("p1_left", "p1_right")

	# Turn rate scales with current speed so a stalled ship barely turns.
	var speed_ratio: float = clamp(velocity.length() / max_speed, 0.0, 1.0)
	var turn_scale: float = lerp(turn_scale_at_zero_speed, 1.0, speed_ratio)

	# Active steering ramps toward target turn rate; releasing decays to 0.
	# Keeping these two cases separate avoids drag fighting input.
	if absf(steer) > 0.01:
		var target_turn_rate: float = steer * max_turn_rate * turn_scale
		angular_velocity = move_toward(angular_velocity, target_turn_rate, turn_accel * delta)
	else:
		angular_velocity = move_toward(angular_velocity, 0.0, angular_drag * delta)

	rotation += angular_velocity * delta

	# Constant forward thrust along current heading.
	# In Godot 2D, rotation 0 points right, so forward = (cos, sin) = Vector2.RIGHT rotated.
	var forward: Vector2 = Vector2.RIGHT.rotated(rotation)
	velocity += forward * thrust * delta

	# Split velocity into forward and lateral components, apply different drags.
	# Lateral drag is high so the hull "grips" the water and velocity realigns
	# with heading instead of skidding sideways.
	var forward_vel: Vector2 = forward * velocity.dot(forward)
	var lateral_vel: Vector2 = velocity - forward_vel
	forward_vel *= 1.0 - clamp(forward_drag * delta, 0.0, 1.0)
	lateral_vel *= 1.0 - clamp(lateral_drag * delta, 0.0, 1.0)
	velocity = forward_vel + lateral_vel

	# Speed cap.
	if velocity.length() > max_speed:
		velocity = velocity.normalized() * max_speed

	position += velocity * delta
