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

# Soft floor on the alignment factor — applied OUTSIDE the irons cone.
# Sets the alignment range to [min_alignment, 1.0] for all headings outside
# the cone. Inside the cone, `irons_alignment` takes over instead.
@export_range(0.0, 1.0, 0.05) var min_alignment: float = 0.25

# --- M7.1: irons cone + rhythm tack ---

# Total angular width of the no-go zone directly upwind, in degrees.
# (Half on each side of dead-upwind.) Default 60° = 30° each side.
# Inside this cone, the ship is in irons unless a tack is in grace.
@export_range(0.0, 180.0, 5.0) var irons_cone_degrees: float = 60.0

# Alignment factor while in the irons cone (COUNTDOWN, RHYTHM, FAILED).
# This is the "stalled" thrust floor. Lower = more punishing irons.
@export_range(0.0, 1.0, 0.01) var irons_alignment: float = 0.05

# Lead-in countdown before beats start (seconds). Gives the sail handler
# time to move to the station before the rhythm begins.
@export var countdown_duration_s: float = 1.5

# After a successful EXITING tack, alignment inside the cone is treated as
# this value for grace_duration_s — ship coasts through the no-go zone.
@export_range(0.0, 1.0, 0.01) var grace_alignment: float = 0.8

# Duration of the grace period after a successful EXITING tack.
@export var grace_duration_s: float = 1.5


# Unit-vector pointing in the direction the wind is blowing toward.
# Computed on read so changing wind_angle_degrees in the editor (or later
# at runtime) takes effect immediately without a reset step.
var wind_direction: Vector2:
	get:
		return Vector2.RIGHT.rotated(deg_to_rad(wind_angle_degrees))
