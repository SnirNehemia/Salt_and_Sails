extends Node2D
# Wind — a world property the ship reads each frame to compute thrust.
# v1: constant direction + strength. Slowly-rotating wind is a M7+ idea.
#
# Convention: `wind_direction` is the direction the wind BLOWS TOWARD.
# So if wind_angle_degrees = 0, the wind is blowing east (right on screen).
# A ship facing east (forward = Vector2.RIGHT) is sailing WITH the wind
# and gets full thrust.

# Angle in degrees the wind blows toward. 0 = east, 90 = south (screen-down),
# 180 = west, 270 = north (screen-up). Exposed as @export_range so you can
# drag the angle in the editor.
@export_range(0.0, 360.0, 1.0) var wind_angle_degrees: float = 0.0

# Global multiplier on the wind-driven thrust formula. 1.0 = baseline.
# Bump higher if the new alignment-scaled thrust feels too sluggish overall.
@export var wind_strength: float = 1.0

# Soft floor on the alignment factor. Even when sailing directly into the
# wind the ship gets this much of its alignment multiplier — so the ship
# never feels completely dead in the water. Also softens the whole curve
# (the alignment range becomes `[min_alignment, 1.0]` instead of `[0, 1]`).
# Set to 0 to restore the original "dead into the wind" behavior.
@export_range(0.0, 1.0, 0.05) var min_alignment: float = 0.25


# Unit-vector pointing in the direction the wind is blowing toward.
# Computed on read so changing wind_angle_degrees in the editor (or later
# at runtime) takes effect immediately without a reset step.
var wind_direction: Vector2:
	get:
		return Vector2.RIGHT.rotated(deg_to_rad(wind_angle_degrees))
