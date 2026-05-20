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

# --- M4.5: irons cone + called tack ---

# Total angular width of the no-go zone directly upwind, in degrees.
# (Half on each side of dead-upwind.) Default 60° = 30° each side.
# Inside this cone, the ship is in irons unless a tack is in grace.
@export_range(0.0, 180.0, 5.0) var irons_cone_degrees: float = 60.0

# Alignment factor while in the irons cone (no successful tack active).
# This is the "stalled" thrust. Lower = more punishing irons.
@export_range(0.0, 1.0, 0.01) var irons_alignment: float = 0.05

# Warning lead-in (seconds): a countdown shown after the ship enters the
# irons cone, before the throw window opens. Gives the sail handler time
# to anticipate the press.
@export var tack_warning_seconds: float = 1.5

# Reaction window (seconds): how long the sail handler has to hit the
# tack key, AFTER the warning expires. Short = tight timing challenge.
@export var tack_window_seconds: float = 0.5

# After a successful tack throw, alignment inside the cone is treated as
# this value for `tack_grace_seconds` — high enough that the ship coasts
# through the no-go zone instead of stalling.
@export_range(0.0, 1.0, 0.01) var tack_alignment: float = 0.8

# Duration of the grace period after a successful tack. If the ship is
# still in the cone when this expires, irons kicks back in.
@export var tack_grace_seconds: float = 1.5

# Forward velocity impulse applied on a successful tack throw, in
# ship-lengths per second. Scaled by sail level via the formula:
#   impulse = tack_impulse * lerp(min_factor, 1.0, 1 - sail_level)
# So at sails fully folded (0%) the impulse is the full `tack_impulse`,
# and at sails fully raised (100%) it's `tack_impulse * min_factor`.
# Default 0.7 ≈ 50% of max_speed when fully folded.
@export var tack_impulse: float = 1.12

# Minimum impulse factor at fully-raised sails. The impulse never drops
# below this fraction of `tack_impulse`, so even a "lazy" tack with full
# sails up gets some boost. Set to 0 to restore "no boost at full sails".
@export_range(0.0, 1.0, 0.05) var tack_impulse_min_factor: float = 0.05


# Unit-vector pointing in the direction the wind is blowing toward.
# Computed on read so changing wind_angle_degrees in the editor (or later
# at runtime) takes effect immediately without a reset step.
var wind_direction: Vector2:
	get:
		return Vector2.RIGHT.rotated(deg_to_rad(wind_angle_degrees))
