extends Node2D
class_name Anchor
# Tethered anchor — drops behind the ship via the Wheel station's S/W keys.
#
# §13 Phase 1 rewrite (M5.6.3): "The Catch"
# The bite is now a TIMED beat instead of an instant snap.
#   drop() places the anchor and enters DEPLOYED_FLYING. The ship coasts
#   on its current velocity for `catch_delay_s` seconds while the chain
#   visibly sags. At expiry, `_do_catch()` engages a rigid distance pin
#   and applies a RADIAL-only velocity loss (tangential survives so the
#   slingshot still works on the post-catch swing).
# The rope is a hard, land-aware distance pin — no spring, no progressive
# damper, no tangential whip, no bite impulse, no hull banking. Those
# M5.6.1/M5.6.2 affordances were Spider-Man PS4 character-action grafts;
# the §13 design wants a heavy ship that commits to a maneuver.
# Hull auto-rotation toward tangential velocity is kept, but at a HEAVY
# continuous lerp rate — the bow slowly heaves to face the swing arc, it
# does NOT snap. Manual A/D at the wheel overrides instantly.
#
# Phase 2 (committed swing tuning: drag during swing, wheel-input muting,
# wind interaction) and Phase 3 (release timing bonus + recovery ramp)
# are deferred until Phase 1 has been played and tuned.

enum State { STOWED, AIMING, DEPLOYED_FLYING, DEPLOYED_BITTEN, RAISING }

# --- Tunables ---

# Taut-rope radius.
@export var rope_length: float = 150.0

# How far behind the ship the anchor is positioned at drop time. With the
# pure-time catch, this is mostly a visual placement choice — the chain
# pays out from this point as the ship drifts.
@export var drop_distance: float = 120.0

# Max ± aim offset from "directly behind" the ship, in degrees. 90° = full
# perpendicular deployment to either side.
@export var aim_arc_degrees: float = 90.0

# How fast A/D sweeps the aim angle while AIMING.
@export var aim_turn_rate: float = 90.0

# Sail level below which the anchor can be aimed. Above this, S does nothing.
@export var bite_sail_threshold: float = 0.76

# Seconds for the W-press raise animation to retract the anchor.
@export var raise_duration: float = 0.4

# --- The Catch (Phase 1) ---

# Anticipation window between drop() and constraint engagement. §13 default
# 0.6; tuning range 0.4–0.8. Below 0.4 reads as "still instant"; above 0.8
# reads as "broken / unresponsive".
@export var catch_delay_s: float = 0.6

# Fraction of the ship's RADIAL velocity component killed at catch.
# Tangential survives → slingshot still works on the post-catch swing.
@export var catch_velocity_loss_pct: float = 0.30

# Camera shudder magnitude (px) on the catch moment. Applied as a random
# offset that decays toward zero in framing_camera.gd.
@export var catch_camera_shake: float = 6.0

# How long the rope flashes brighter/thicker at the catch moment.
@export var tension_flash_duration: float = 0.12

# Duration of the bow-toward-velocity rotation lerp at release (M5.6.7).
# Bow exponentially chases the LIVE velocity direction each frame; this
# value sets how long the chase window lasts. Default 0.6s — longer than
# `raise_duration` (0.4s) by design: the bow keeps following live
# velocity for ~0.2s after the anchor has stowed, smoothing the exit.
@export var release_snap_duration: float = 0.6

# Per-second exponential rate at which the bow chases live velocity
# during the release window. ~5.0 closes 95% of any angle gap in 0.6s.
# Higher = bow chases velocity faster (less arc visible). Lower = bow
# lags more (more visible arc as velocity drifts during recovery).
@export var release_track_rate: float = 5.0

# Max perpendicular chain-sag offset during DEPLOYED_FLYING. Scales by
# slack ratio (less sag as the rope nears full extension).
@export var sag_amplitude: float = 24.0

# --- Hull auto-rotation during taut swing ---
# Continuous heavy lerp toward an OUTWARD-LEANED target (M5.6.6) so the
# auto-rotation doesn't quite hit true tangent. Player must counter-rotate
# with the muted wheel to bring the bow to perpendicular-to-rope and unlock
# max tangential thrust (+ the sweet-spot release bonus).
# Lower = heavier. Raised from 1.0 → 2.0 in M5.6.6 to make the bow track
# the leaned target fast enough for the player to react against.
@export var swing_align_rate: float = 2.0

# Below this tangential speed, auto-rotation is suppressed (so a parked
# ship doesn't slowly spin).
@export var swing_align_min_speed: float = 5.0

# Outward lean (degrees) of the auto-rotation target, biased radially away
# from the anchor. Default 12° — the bow auto-targets a heading 12° off the
# true tangent; player corrects against it with the wheel to align with
# true tangent and earn the sweet-spot. Set to 0 to restore pure-tangent
# auto-rotation (no required correction).
@export var swing_align_lean_degrees: float = 0.0

# M5.6.7: During BITTEN, the wheel's role shifts entirely to rope-frame
# lean control. A/D add `steer * player_lean_authority_degrees` to the
# auto-rotation target's outward bias. Negative steer (A) reduces lean
# toward inward; positive steer (D) increases lean (more outward).
# Auto-rotation tracks the shifted target at full rate — the player isn't
# fighting the rotation; they're moving the destination it points at.
# Set to 0 to disable wheel-driven lean shifts during BITTEN.
@export var player_lean_authority_degrees: float = 20.0

# --- Phase 2: The Swing (committed motion) ---

# Overrides ship.gd's forward_drag and lateral_drag while DEPLOYED_BITTEN.
# §13 spec: "default small enough that swing decays over ~6+ seconds." At
# 0.4/sec the velocity is ~5% of peak after 6s — visible "decays in 6s"
# feel. Lower for a longer glide (0.15 = ~38% remaining at 6s, more sustain).
@export var swing_drag: float = 0.2

# Multiplier applied to BOTH max_turn_rate and turn_accel while BITTEN.
# 0.5 = wheel produces half its normal torque (both weaker cap AND slower
# ramp), conveying "committed to the arc." 0.0 = fully committed (no
# steering at all). 1.0 = no muting. §13 spec is 0.25; we run 0.5.
@export var swing_wheel_responsiveness: float = 0.7

# --- Phase 3: The Release + Recovery ---

# Time over which the swing-muted wheel-responsiveness AND swing_drag lerp
# back to their normal counterparts after release (W-press during BITTEN).
# §13 default 1.5s. Lower for snappier exit; raise for a more leisurely
# follow-through.
@export var recovery_duration_s: float = 1.5

# Sweet-spot release bonus (M5.6.9 discrete tiers): two concentric
# alignment windows, each granting a flat forward-velocity bonus.
#   |bow→tangent angle| <= sweet_spot_perfect_window_degrees → PERFECT
#     tier: apply sweet_spot_perfect_bonus_pct (default +40%).
#   <= sweet_spot_window_degrees (outer band) → ALIGNED tier:
#     apply sweet_spot_bonus_pct (default +25%).
#   Otherwise: no bonus.
# Discrete tiers make the boost clearly readable AND clearly worth
# pursuing — the rope's color reflects the current tier so the player
# can see at a glance whether they're in the bigger prize zone.
@export var sweet_spot_perfect_window_degrees: float = 4.0
@export var sweet_spot_window_degrees: float = 8.0
@export var sweet_spot_perfect_bonus_pct: float = 0.80
@export var sweet_spot_bonus_pct: float = 0.4

# Rope colors for the discrete tier visualization (M5.6.9):
# - Outside both windows: `rope_color` (brown).
# - Aligned tier (between perfect and outer window): `sweet_spot_aligned_color` (amber).
# - Perfect tier (inside perfect window): `sweet_spot_color` (bright gold).
@export var sweet_spot_aligned_color: Color = Color(0.85, 0.65, 0.35, 1.0)
@export var sweet_spot_color: Color = Color(1.0, 0.9, 0.5, 1.0)

# Directional camera offset on release, aligned with exit-velocity. Reuses
# framing_camera.shake_decay_rate to fade out. Slightly stronger than
# catch_camera_shake (6.0) to mark the "prize" moment.
@export var release_camera_punch: float = 8.0

# Water-spray stub on release: short lines fanning forward from the bow,
# fading out over spray_duration. Placeholder visual per CLAUDE.md.
@export var spray_duration: float = 0.3
@export var spray_color: Color = Color(0.7, 0.85, 0.95, 0.8)

# --- Visuals ---

@export var anchor_color: Color = Color(0.15, 0.15, 0.18, 1.0)
@export var ghost_color: Color = Color(0.15, 0.15, 0.18, 0.4)
@export var rope_color: Color = Color(0.35, 0.22, 0.12, 0.9)
@export var rope_thickness: float = 2.0
@export var anchor_size: float = 12.0

# --- State ---

var state: int = State.STOWED

# Aim angle in degrees relative to "directly behind" (ship-local -X axis).
var aim_angle_degrees: float = 0.0

# World-space position of the deployed anchor.
var _anchor_world_pos: Vector2 = Vector2.ZERO

# DEPLOYED_FLYING timer.
var _flying_elapsed: float = 0.0

# Effective rope length set at catch time. Equals max(ship_distance_at_catch,
# rope_length) so the rope catches the ship wherever it drifted to during
# catch_delay — never yanks it backward onto a shorter circle. The
# `rope_length` export becomes a MINIMUM (braking case stays at the full
# rope_length circle); high-speed slingshots get whatever radius they
# earned. apply_rope_constraint reads this; rope_length is the export.
var _effective_rope_length: float = 0.0

# Tension flash timer (starts at 0 on catch; ticks up in DEPLOYED_BITTEN).
# Initialized to a large value so the flash doesn't fire on first frame.
var _tension_flash_elapsed: float = 1e9

# Phase 3 timers (initialized expired so the effects don't fire on
# scene-load or before the first release).
var _recovery_elapsed: float = 1e9
var _spray_elapsed: float = 1e9

# Release-rotation chase timer (M5.6.7). On W-press, reset to 0; each
# frame while < release_snap_duration, ship.rotation exponentially chases
# the LIVE ship.velocity.angle() — natural arc as velocity drifts during
# recovery. Initialized expired so no chase runs before the first release.
var _release_rot_elapsed: float = 1e9

# Raise-animation bookkeeping.
var _raise_start_pos: Vector2 = Vector2.ZERO
var _raise_elapsed: float = 0.0

@onready var _ship: Ship = get_parent() as Ship
@onready var _sails: Node = get_node_or_null("/root/Main/Ship/Sails")


func _process(_delta: float) -> void:
	queue_redraw()


func _physics_process(delta: float) -> void:
	match state:
		State.DEPLOYED_FLYING:
			_flying_elapsed += delta
			if _flying_elapsed >= catch_delay_s:
				_do_catch()
		State.DEPLOYED_BITTEN:
			_tension_flash_elapsed += delta
		State.RAISING:
			_raise_elapsed += delta
			var t: float = clampf(_raise_elapsed / maxf(raise_duration, 0.0001), 0.0, 1.0)
			_anchor_world_pos = _raise_start_pos.lerp(_ship.position, t)
			if t >= 1.0:
				state = State.STOWED
	# Phase 3 timers advance regardless of state — they're reset on release
	# (in raise_anchor()) and decay forward independently.
	if _recovery_elapsed < recovery_duration_s:
		_recovery_elapsed += delta
	if _spray_elapsed < spray_duration:
		_spray_elapsed += delta
	# Release-rotation live chase (M5.6.7): each frame, the bow lerps
	# toward the CURRENT velocity direction at `release_track_rate` per
	# second. As velocity drifts during recovery, the bow follows —
	# natural arc rather than a frozen-target snap. Skipped if velocity
	# is too small (parked brake case). After release_snap_duration
	# expires, the chase stops and normal wheel control resumes.
	if _release_rot_elapsed < release_snap_duration and _ship != null:
		_release_rot_elapsed += delta
		var v_len_now: float = _ship.velocity.length()
		if v_len_now > 1.0:
			var live_target: float = _ship.velocity.angle()
			var diff: float = wrapf(live_target - _ship.rotation, -PI, PI)
			_ship.rotation += diff * clampf(release_track_rate * delta, 0.0, 1.0)


# --- Public API called by wheel.gd ---

func start_aiming() -> void:
	if state != State.STOWED:
		return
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
	state = State.DEPLOYED_FLYING
	_flying_elapsed = 0.0
	# No bite-impulse kick in §13 — the catch is a deceleration moment,
	# not an acceleration. See _do_catch().


func raise_anchor() -> void:
	# W during DEPLOYED_FLYING aborts the catch — the chain never engaged,
	# so the anchor just stows immediately (no animation needed).
	if state == State.DEPLOYED_FLYING:
		state = State.STOWED
		_flying_elapsed = 0.0
		return
	if state != State.DEPLOYED_BITTEN:
		return
	# Phase 3 — The Release. Conservation of tangential velocity is automatic
	# (strict tangent during BITTEN ensures ship.velocity is purely tangential
	# at this moment; we just stop applying the constraint).
	_apply_release_effects()
	state = State.RAISING
	_raise_start_pos = _anchor_world_pos
	_raise_elapsed = 0.0


# Sweet-spot bonus + heavy-release bow snap + camera punch + spray +
# recovery ramp start. Called from raise_anchor() at BITTEN → RAISING.
func _apply_release_effects() -> void:
	if _ship == null:
		return
	var v: Vector2 = _ship.velocity
	var v_len: float = v.length()

	# Sweet-spot bonus (M5.6.9 discrete tiers): perfect alignment gets the
	# bigger prize; merely-aligned gets a smaller one; outside gets nothing.
	# Tier is computed via get_sweet_spot_tier() (also drives rope color
	# in _draw_taut_rope so the player sees their current tier live).
	# CHECK BEFORE the heavy-release snap below — once the snap runs the
	# bow == velocity and any check would always fire perfect.
	if v_len > 1.0:
		var tier: int = get_sweet_spot_tier()
		var bonus: float = 0.0
		match tier:
			1: bonus = sweet_spot_bonus_pct
			2: bonus = sweet_spot_perfect_bonus_pct
		if bonus > 0.0:
			var v_dir: Vector2 = v / v_len
			_ship.velocity += v_dir * v_len * bonus
			v_len = _ship.velocity.length()

	# Heavy-release rotation (M5.6.7): bow exponentially chases the LIVE
	# velocity direction each frame for `release_snap_duration` after
	# this point. As velocity drifts during recovery, the bow follows —
	# natural arc rather than a frozen-target settle. Skipped at near-
	# zero speed (parked brake case — velocity.angle() would be noisy).
	if v_len > 1.0:
		_release_rot_elapsed = 0.0

	# Directional camera punch — aligned with exit velocity so the jolt
	# reads as "ship was flung that way." Falls back to omnidirectional
	# shake if velocity is too small to give a meaningful direction.
	var cam: Camera2D = get_viewport().get_camera_2d() if get_viewport() != null else null
	if cam != null:
		if v_len > 1.0 and cam.has_method("punch"):
			cam.punch(_ship.velocity / v_len, release_camera_punch)
		elif cam.has_method("shake"):
			cam.shake(release_camera_punch)

	# Reset Phase 3 timers — kicks off recovery ramp and spray render.
	_recovery_elapsed = 0.0
	_spray_elapsed = 0.0


# Returns 1.0 = fully in the swing (BITTEN), 0.0 = fully recovered.
# Lerps from 1.0 → 0.0 over recovery_duration_s after release. ship.gd
# uses this to interpolate wheel-muting and swing_drag back to normal.
func get_swing_factor() -> float:
	if state == State.DEPLOYED_BITTEN:
		return 1.0
	if _recovery_elapsed >= recovery_duration_s:
		return 0.0
	return 1.0 - clampf(_recovery_elapsed / maxf(recovery_duration_s, 0.0001), 0.0, 1.0)


# Returns the current sweet-spot tier (M5.6.9 discrete):
#   2 = PERFECT (bow within ±sweet_spot_perfect_window_degrees of tangent).
#   1 = ALIGNED (within outer ±sweet_spot_window_degrees but not perfect).
#   0 = OUTSIDE (no bonus available; rope renders normal brown).
# Drives both the discrete rope color in _draw_taut_rope() and the
# release-bonus calculation in _apply_release_effects().
func get_sweet_spot_tier() -> int:
	if state != State.DEPLOYED_BITTEN or _ship == null:
		return 0
	var v_len: float = _ship.velocity.length()
	if v_len < swing_align_min_speed:
		return 0
	var bow_dir: Vector2 = Vector2.RIGHT.rotated(_ship.rotation)
	var v_dir: Vector2 = _ship.velocity / v_len
	var d: float = bow_dir.dot(v_dir)
	if d >= cos(deg_to_rad(sweet_spot_perfect_window_degrees)):
		return 2
	if d >= cos(deg_to_rad(sweet_spot_window_degrees)):
		return 1
	return 0


# --- The Catch ---
# Runs at the end of the catch_delay_s anticipation window. Engages the
# rigid constraint by transitioning to DEPLOYED_BITTEN, kills a fraction
# of the ship's RADIAL velocity (rope physics: ropes only pull along
# their own length), starts the tension-flash visual, and shudders the
# camera. Tangential velocity is preserved so the slingshot still works.
func _do_catch() -> void:
	state = State.DEPLOYED_BITTEN
	_tension_flash_elapsed = 0.0
	if _ship == null:
		_effective_rope_length = rope_length
		return
	var rope_vec: Vector2 = _ship.position - _anchor_world_pos
	var d: float = rope_vec.length()
	# Adaptive rope length: catch the ship wherever it actually is at catch
	# time. No snap-back at high speed (ship already past `rope_length`),
	# and no slack zone at brake — the rope pins immediately at the parked
	# radius, so pressing A doesn't produce a discrete snap as the ship
	# drifts outward past the floor. `rope_length` becomes a tunable design
	# hint for slingshot sizing; the actual taut radius is whatever
	# distance the ship reached at catch. 20px is a safety floor against
	# numerical edge cases (ship essentially on top of the anchor).
	_effective_rope_length = maxf(d, 20.0)
	if d > 0.001:
		var dir: Vector2 = rope_vec / d
		var v_r: float = _ship.velocity.dot(dir)
		_ship.velocity -= dir * v_r * catch_velocity_loss_pct
	var cam: Camera2D = get_viewport().get_camera_2d() if get_viewport() != null else null
	if cam != null and cam.has_method("shake"):
		cam.shake(catch_camera_shake)


# --- Rope constraint ---
# Called by ship.gd at the END of _physics_process. Rigid, land-aware
# distance pin with STRICT TANGENT projection (Phase 2): when the ship is
# outside the rope circle, snap it to the circle (refusing to land it on
# more land samples than it was already on) and kill ALL radial velocity
# (both outward AND inward). The ship is committed to the circle. Then
# a heavy continuous lerp pulls the hull around to face its tangential
# velocity direction — layered ADDITIVELY with the muted manual steering
# applied by ship.gd's wheel block.
func apply_rope_constraint(ship: Ship, delta: float) -> void:
	if state != State.DEPLOYED_BITTEN:
		return
	var rope_vec: Vector2 = ship.position - _anchor_world_pos
	var d: float = rope_vec.length()
	if d <= _effective_rope_length:
		return  # slack: ship is inside the circle — no constraint, free motion.
	var dir: Vector2 = rope_vec / d

	# Land-aware position pin. Reuses ship._count_hull_samples_on_land from
	# the M5.6.2 spring failsafe (which we deleted). Snap only if the
	# clamp position isn't on more land samples than the ship's current
	# position; otherwise just kill radial velocity so the rope catches
	# but doesn't drag the ship onto rocks.
	var clamp_pos: Vector2 = _anchor_world_pos + dir * _effective_rope_length
	var current_land: int = ship._count_hull_samples_on_land(ship.position, ship.rotation)
	var clamp_land: int = ship._count_hull_samples_on_land(clamp_pos, ship.rotation)
	if clamp_land <= current_land:
		ship.position = clamp_pos

	# Strict tangent (Phase 2): kill ALL radial velocity, not just outward.
	# Once on the circle, ship stays on the circle — committed to the arc.
	var v_radial: float = ship.velocity.dot(dir)
	ship.velocity -= v_radial * dir

	# Hull auto-rotation toward a LEANED target (M5.6.7).
	# Target lean (degrees, relative to true tangent, positive = outward):
	#   total_lean = swing_align_lean_degrees + steer * player_lean_authority_degrees
	# The wheel directly shifts the target inward/outward in rope-frame.
	# Negative steer (A) reduces lean → bow toward inward; positive steer
	# (D) increases lean → bow more outward. Auto-rotation tracks the
	# shifted target at full `swing_align_rate` — no yield needed; the
	# player isn't fighting the rotation, they're moving its destination.
	# ship.gd suppresses the world-frame wheel→angular_velocity update
	# during BITTEN so the two systems don't double-count.
	var v_t: float = ship.velocity.length()
	if v_t < swing_align_min_speed:
		return
	var steer: float = 0.0
	if ship.wheel != null and "steering" in ship.wheel:
		steer = ship.wheel.steering
	var vel_dir: Vector2 = ship.velocity / v_t
	# M5.6.8 swing-direction mapping: A and D must mean the same thing
	# in physical space regardless of which way the ship is orbiting.
	# `vel × outward`:
	#   > 0 (CCW orbit on screen) → A=inward,  D=outward (steer passes through).
	#   < 0 (CW  orbit on screen) → A=outward, D=inward  (steer inverted).
	# Equivalent to scaling steer by sign(cross) so the lean offset
	# always lands on the player's intended axis side.
	var swing_sign: float = signf(ship.velocity.cross(dir))
	var total_lean_degrees: float = swing_align_lean_degrees + steer * swing_sign * player_lean_authority_degrees
	var lean_factor: float = tan(deg_to_rad(total_lean_degrees))
	var target_dir: Vector2 = (vel_dir + dir * lean_factor).normalized()
	var desired: float = target_dir.angle()
	var diff: float = wrapf(desired - ship.rotation, -PI, PI)
	ship.rotation += diff * clampf(swing_align_rate * delta, 0.0, 1.0)


# --- Helpers ---

func _current_sail_level() -> float:
	if _sails != null and "sail_level" in _sails:
		return _sails.sail_level
	return 0.0


# Stern in ship-local space is -X. Rotate by aim_angle to get the aim direction.
func _aim_world_point(angle_deg: float) -> Vector2:
	if _ship == null:
		return global_position
	var local_dir: Vector2 = Vector2.LEFT.rotated(deg_to_rad(angle_deg))
	var world_dir: Vector2 = local_dir.rotated(_ship.rotation)
	return _ship.position + world_dir * drop_distance


# --- Drawing ---
# Child of Ship (rotates with it). Convert world positions to local via
# to_local so visuals sit correctly regardless of parent rotation.

func _draw() -> void:
	if _ship == null:
		return
	match state:
		State.STOWED:
			pass
		State.AIMING:
			var ghost_world: Vector2 = _aim_world_point(aim_angle_degrees)
			_draw_square(to_local(ghost_world), anchor_size, ghost_color)
		State.DEPLOYED_FLYING:
			_draw_flying_chain()
			_draw_square(to_local(_anchor_world_pos), anchor_size, anchor_color)
		State.DEPLOYED_BITTEN, State.RAISING:
			_draw_taut_rope()
			_draw_square(to_local(_anchor_world_pos), anchor_size, anchor_color)
	# Spray stub on release — state-independent (fires through RAISING and
	# into STOWED until spray_duration expires).
	if _spray_elapsed < spray_duration:
		_draw_release_spray()


# Six short lines fanning forward from the bow, alpha fades 1.0 → 0.0 over
# spray_duration. Random per-frame angles within ±30° of bow — the flicker
# reads as moving water. Placeholder per CLAUDE.md.
func _draw_release_spray() -> void:
	var t: float = clampf(_spray_elapsed / maxf(spray_duration, 0.0001), 0.0, 1.0)
	var fade: float = 1.0 - t
	var bow_world: Vector2 = _ship.position + Vector2.RIGHT.rotated(_ship.rotation) * 60.0
	var bow_local: Vector2 = to_local(bow_world)
	var bow_dir_world: Vector2 = Vector2.RIGHT.rotated(_ship.rotation)
	var c: Color = spray_color
	c.a *= fade
	for i in range(6):
		var ang_offset: float = (randf() - 0.5) * deg_to_rad(60.0)
		var dir: Vector2 = bow_dir_world.rotated(ang_offset)
		var length: float = randf_range(8.0, 20.0) * (0.5 + 0.5 * fade)
		var end_world: Vector2 = bow_world + dir * length
		draw_line(bow_local, to_local(end_world), c, 1.5)


# Chain sag during DEPLOYED_FLYING. Three-segment polyline through a
# midpoint offset perpendicular to the ship→anchor line. Sag depth
# scales linearly with slack ratio = (rope_length - distance) / rope_length.
# Slack rope → deep sag; rope near full extension → straight line.
# Top-down view: "sag" reads as chain swimming through water, not literal
# gravity. Cheap (no Bezier).
func _draw_flying_chain() -> void:
	var ship_local: Vector2 = to_local(_ship.position)
	var anchor_local: Vector2 = to_local(_anchor_world_pos)
	var seg: Vector2 = anchor_local - ship_local
	var seg_len: float = seg.length()
	if seg_len < 0.001:
		return
	var slack_ratio: float = clampf((rope_length - seg_len) / maxf(rope_length, 0.001), 0.0, 1.0)
	var perp: Vector2 = Vector2(-seg.y, seg.x) / seg_len  # unit perpendicular
	var mid: Vector2 = (ship_local + anchor_local) * 0.5 + perp * sag_amplitude * slack_ratio
	var pts: PackedVector2Array = PackedVector2Array([ship_local, mid, anchor_local])
	draw_polyline(pts, rope_color, rope_thickness)


# Straight rope for DEPLOYED_BITTEN / RAISING. If within `tension_flash_
# duration` of the catch moment, overlay a thicker, white-tinted line
# that fades out — the "rope catches" punch. M5.6.6: during BITTEN, the
# rope color blends toward `sweet_spot_color` and thickens slightly when
# the bow alignment enters the sweet-spot window, signaling
# release-now-for-bonus.
func _draw_taut_rope() -> void:
	var ship_local: Vector2 = to_local(_ship.position)
	var anchor_local: Vector2 = to_local(_anchor_world_pos)
	# M5.6.9 discrete tier visualization: rope color and thickness pick
	# from one of three states (no, aligned, perfect) instead of blending
	# continuously. Sharp visual feedback so the player can read their
	# current bonus tier at a glance.
	var c: Color = rope_color
	var w: float = rope_thickness
	match get_sweet_spot_tier():
		1:
			c = sweet_spot_aligned_color
			w = rope_thickness * 1.5
		2:
			c = sweet_spot_color
			w = rope_thickness * 2.0
	draw_line(ship_local, anchor_local, c, w)
	if state == State.DEPLOYED_BITTEN and _tension_flash_elapsed < tension_flash_duration:
		var t: float = 1.0 - clampf(_tension_flash_elapsed / maxf(tension_flash_duration, 0.0001), 0.0, 1.0)
		var flash_color: Color = Color(1.0, 1.0, 1.0, 0.85 * t)
		draw_line(ship_local, anchor_local, flash_color, rope_thickness * (1.0 + 2.0 * t))


func _draw_square(center: Vector2, side: float, c: Color) -> void:
	var half: float = side * 0.5
	var rect: PackedVector2Array = PackedVector2Array([
		center + Vector2(-half, -half),
		center + Vector2(half, -half),
		center + Vector2(half, half),
		center + Vector2(-half, half),
	])
	draw_colored_polygon(rect, c)
