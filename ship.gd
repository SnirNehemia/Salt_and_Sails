class_name Ship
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

# --- Hull HP (M6) ---

# Maximum (and starting) hull hit points. Design doc says generous so one
# mistake isn't fatal — reef drain at 8 HP/s takes ~12s to sink from full.
@export var max_hull_hp: float = 100.0

# HP drained per second at high speed in reef water (full drain).
# Below reef_low_speed_threshold: no drain. Below reef_high_speed_threshold: half drain.
@export var reef_drain_rate: float = 8.0
@export var reef_low_speed_threshold: float = 40.0   # px/s — below this, reef does nothing
@export var reef_high_speed_threshold: float = 110.0  # px/s — above this, full drain

# After take_damage() fires, this many seconds of discrete hits are ignored.
# Does NOT gate continuous reef drain — only one-shot hits (rocks, etc.).
@export var damage_invincibility_seconds: float = 1.0

# Rock collision — damage and bounce scale linearly with impact speed.
# Below rock_low_speed_threshold → low-tier values; above rock_high_speed_threshold
# → high-tier values; in between → lerp.
@export var rock_low_speed_threshold: float = 60.0   # px/s
@export var rock_high_speed_threshold: float = 160.0  # px/s
@export var rock_damage_low: float = 10.0
@export var rock_damage_high: float = 25.0
@export var rock_bounce_low: float = 50.0    # px/s reflection at slow impact
@export var rock_bounce_high: float = 150.0  # px/s reflection at fast impact
# Seconds of no player input after a rock hit. Ship drifts on bounce velocity.
@export var rock_freeze_duration: float = 2.0
# Camera punch magnitude on rock hit (px), scaled same as damage.
@export var rock_shake_low: float  = 4.0
@export var rock_shake_high: float = 10.0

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
# Cut from 1.0 → 0.5 over M5.6.1: makes the baseline turn slow enough
# that the anchor slingshot becomes the primary cornering tool. With
# deep_water_turn_multiplier = 0.7, deep water = 0.35 rad/s effective.
@export var max_turn_rate: float = 0.5

# How fast the wheel reaches max_turn_rate (rad/s², before mass divides it).
@export var turn_accel: float = 1.5

# Decay rate of angular velocity when wheel is released (per second).
@export var angular_drag: float = 3.0

# At standstill, turn rate is multiplied by this. At max_speed, by 1.0.
# A stalled ship barely turns — creates real tension near hazards.
@export var turn_scale_at_zero_speed: float = 0.2

# --- Terrain-dependent modifiers (M5) ---
# Applied when the ship's center is over deep water. Makes open ocean feel
# like committed long sweeps: faster top speed but wider turning circles.

# Multiplier on max_speed AND thrust in deep water (so the ship actually
# reaches the higher cap, not just lifts the ceiling).
@export var deep_water_speed_multiplier: float = 1.2

# Multiplier on max_turn_rate in deep water. < 1.0 = wider turns offshore.
@export var deep_water_turn_multiplier: float = 0.7

# --- Stations the ship reads from ---

# Wheel station — provides `steering` (-1..+1).
@onready var wheel: Node = $Wheel

# Sails station — provides `sail_level` (0..1).
@onready var sails: Node = $Sails

# Anchor (M5.6) — applies a one-sided rope-length constraint to ship.position
# and ship.velocity at the end of each physics frame when bitten.
@onready var anchor: Node = get_node_or_null("Anchor")

# Wind node in the world — provides `wind_direction` (Vector2) and
# `wind_strength` (float). Read each frame for the alignment formula.
@onready var _wind: Node = get_node_or_null("/root/Main/Wind")
@onready var _camera: Node = get_node_or_null("/root/Main/Camera")

# WorldMap node — used for land collision queries. Optional: if absent,
# the ship sails freely (e.g. legacy scenes without a world).
@onready var _world_map: Node = get_node_or_null("/root/Main/WorldMap")

# Hull collision sample points in ship-local coords. Matches the hull
# polygon vertices in ship.tscn + the center, so an entire 150 × 75 px
# hull is checked against the WorldMap terrain when moving.
const _HULL_SAMPLE_POINTS: Array[Vector2] = [
	Vector2(86, 0), Vector2(46, -38), Vector2(-52, -38),
	Vector2(-64, 0), Vector2(-52, 38), Vector2(46, 38),
	Vector2(0, 0),
]

# --- Tack state machine (M7.1) ---
# READY      — outside the irons cone, sailing normally.
# COUNTDOWN  — bow entered the cone; 1.5s lead-in before beats start.
# RHYTHM     — beats fire at fixed tempo; sail handler taps in time.
# EXITING    — steerer rotated bow out of cone; accumulated impulse
#              applied + 1.5s alignment grace so ship coasts through.
# FAILED     — sail handler missed a beat; partial impulse applied,
#              −20% speed penalty, alignment drops to irons floor.
enum TackState { READY, COUNTDOWN, RHYTHM, EXITING, FAILED }
var tack_state: int = TackState.READY

# Emitted every time hull_hp changes. HUD bar listens here.
signal hull_hp_changed(hp: float, max_hp: float)
# Emitted once when hull_hp reaches 0. Game-over overlay listens here.
signal ship_sunk

# --- Rhythm tack tunables (M7.1) ---

# Time between beats in seconds. ~150 BPM at default 0.4.
@export var beat_tempo_s: float = 0.8

# ± tolerance window around each beat. Tap within this many seconds of
# the beat and it counts as a hit.
@export var beat_window_s: float = 0.08

# Impulse (in ship-lengths/s) added per first beat. Subsequent beats
# follow a diminishing-returns curve: beat_n impulse = base * falloff^(n/2).
# Calibrated so 3 hits ≈ the old M4.5 single-tap impulse.
@export var beat_impulse_base: float = 0.5

# ⭐ Primary feel dial. 0.5 = each 2 extra beats halves the gain.
# Higher → curve flatter (more beats feel rewarding).
# Lower  → curve steeper (players exit sooner).
@export var beat_impulse_falloff: float = 0.5

# Speed multiplied by (1 - penalty) on a FAILED beat. 0.20 = −20% speed.
@export var fail_speed_penalty_pct: float = 0.20

# How long (seconds) to fully apply one beat's impulse. Smooths the
# velocity curve so taps feel like a push rather than a lurch.
@export var beat_impulse_smooth_s: float = 0.10

# Bonus impulse given when the bow exits the irons cone successfully
# (RHYTHM → EXITING). Expressed as a fraction of one base beat impulse.
@export var exit_boost_factor: float = 0.5

# --- Tack runtime state ---

var _tack_timer: float = 0.0   # countdown during COUNTDOWN phase
var _grace_timer: float = 0.0  # grace period during EXITING phase
var _pending_impulse: float = 0.0  # impulse queued for smooth application

# Beat tracker (RHYTHM only).
var _beat_timer: float = 0.0
var _beat_window_active: bool = false
var _beat_tapped: bool = false
var _beat_n: int = 0   # beats successfully hit in this tack (0-indexed)

# --- Public state for HUD ---
# beats_to_next_beat: beats (fractional) until the next beat fires.
#   > 1 during COUNTDOWN (markers approaching off-screen).
#   = 1 when RHYTHM just started.
#   0..1 during the active beat period.
#   < 0 in the post-beat window (marker crossed hit zone, still tappable).
#   9999 when no tack is active.
var beats_to_next_beat: float = 9999.0
var beat_window_open: bool = false
var beat_count: int = 0
var accumulated_impulse: float = 0.0  # px/s hit so far (for HUD meter)

# --- Runtime state ---

var velocity: Vector2 = Vector2.ZERO
var angular_velocity: float = 0.0

# Set by bridge.gd when the bridge locks on sand. While true, the ship is
# completely frozen — _physics_process zeroes velocity and skips motion.
var is_docked: bool = false

# Hull HP runtime state.
var hull_hp: float = 100.0          # initialised to max_hull_hp in _ready
var _invincibility_timer: float = 0.0
var _rock_freeze_timer: float = 0.0
var _sunk: bool = false


func _ready() -> void:
	hull_hp = max_hull_hp
	if sails != null and sails.has_signal("beat_tapped"):
		sails.beat_tapped.connect(_on_beat_tapped)


# Returns 0..1 fill for the COUNTDOWN ring. Reaches 1.0 exactly when the
# first beat fires (end of COUNTDOWN + one beat_tempo_s into RHYTHM), so the
# ring closing is visually in sync with the first beat hit.
func get_tack_progress() -> float:
	if tack_state == TackState.READY or tack_state == TackState.EXITING or tack_state == TackState.FAILED:
		return 0.0
	if beat_count > 0:
		return 1.0
	var duration: float = _wind.countdown_duration_s if _wind != null else 1.5
	var max_beats: float = duration / maxf(beat_tempo_s, 0.001) + 1.0
	return clampf(1.0 - beats_to_next_beat / max_beats, 0.0, 1.0)


func _on_beat_tapped(_player: Node) -> void:
	if tack_state != TackState.RHYTHM:
		return
	if beat_window_open:
		_beat_tapped = true


func _transition_to_rhythm() -> void:
	tack_state = TackState.RHYTHM
	_beat_timer = 0.0
	_beat_window_active = false
	_beat_tapped = false
	_beat_n = 0
	beat_count = 0
	accumulated_impulse = 0.0
	beats_to_next_beat = 1.0
	beat_window_open = false


func _process_beat_hit() -> void:
	var impulse: float = beat_impulse_base * pow(beat_impulse_falloff, float(_beat_n) / 2.0) * ship_length
	# Queue for smooth application — avoids an instantaneous lurch.
	_pending_impulse += impulse
	accumulated_impulse += impulse   # tracked for HUD meter only
	_beat_n += 1
	beat_count = _beat_n
	# Carry the timer forward by exactly one beat period so the next marker
	# continues from where the completed one was — no visual jump.
	_beat_timer -= beat_tempo_s
	_beat_window_active = false
	_beat_tapped = false
	beat_window_open = false


func _transition_to_exiting() -> void:
	tack_state = TackState.EXITING
	_grace_timer = _wind.grace_duration_s if _wind != null else 1.5
	beat_window_open = false
	beats_to_next_beat = 9999.0
	_pending_impulse += exit_boost_factor * beat_impulse_base * ship_length


func _transition_to_failed() -> void:
	tack_state = TackState.FAILED
	_pending_impulse = 0.0  # cancel any queued impulse — failure nullifies the push
	velocity *= (1.0 - fail_speed_penalty_pct)
	beat_window_open = false
	beats_to_next_beat = 9999.0


func _update_rhythm_beat(delta: float) -> void:
	_beat_timer += delta
	# beats_to_next_beat: 1 at start of period, 0 at beat, negative in post-beat window.
	beats_to_next_beat = 1.0 - _beat_timer / beat_tempo_s

	if not _beat_window_active and _beat_timer >= beat_tempo_s - beat_window_s:
		_beat_window_active = true
		beat_window_open = true

	if _beat_timer >= beat_tempo_s + beat_window_s:
		if _beat_tapped:
			_process_beat_hit()
		else:
			_transition_to_failed()


# Called by external hazards (rocks, whirlpool collateral, etc.).
# knockback is added directly to velocity so the ship bounces off.
func take_damage(amount: float, knockback: Vector2 = Vector2.ZERO) -> void:
	if _sunk or _invincibility_timer > 0.0:
		return
	_invincibility_timer = damage_invincibility_seconds
	if knockback != Vector2.ZERO:
		velocity += knockback
	_apply_hull_damage(amount)


func _any_hull_sample_on_terrain(world_pos: Vector2, rot: float, terrain_type: int) -> bool:
	if _world_map == null:
		return false
	for sample in _HULL_SAMPLE_POINTS:
		if _world_map.get_terrain_at(world_pos + sample.rotated(rot)) == terrain_type:
			return true
	return false


func _apply_hull_damage(amount: float) -> void:
	hull_hp = maxf(hull_hp - amount, 0.0)
	hull_hp_changed.emit(hull_hp, max_hull_hp)
	if hull_hp <= 0.0 and not _sunk:
		_sunk = true
		ship_sunk.emit()


func _physics_process(delta: float) -> void:
	# Docked: ship is frozen. Skip all motion + tack state machine (the
	# wind alignment check would still run but is moot when stationary).
	if is_docked:
		velocity = Vector2.ZERO
		angular_velocity = 0.0
		return

	# Rock-stun: no player input for rock_freeze_duration after a hit.
	# The ship drifts on the bounce velocity (drag still runs) so the
	# reflection is visible rather than an instant stop.
	if _rock_freeze_timer > 0.0:
		_rock_freeze_timer = maxf(_rock_freeze_timer - delta, 0.0)
		if _invincibility_timer > 0.0:
			_invincibility_timer -= delta
		var fwd: Vector2 = Vector2.RIGHT.rotated(rotation)
		var fv: Vector2 = fwd * velocity.dot(fwd)
		var lv: Vector2 = velocity - fv
		fv *= 1.0 - clampf(forward_drag * delta, 0.0, 1.0)
		lv *= 1.0 - clampf(lateral_drag * delta, 0.0, 1.0)
		velocity = fv + lv
		position += velocity * delta
		return

	# --- Hull HP ticks (M6) ---
	# Invincibility window counts down after each discrete hit.
	if _invincibility_timer > 0.0:
		_invincibility_timer -= delta

	# Reef water drains HP at a rate based on current speed:
	#   < reef_low_speed_threshold  → no drain (drifting safely)
	#   < reef_high_speed_threshold → half drain (moving through)
	#   ≥ reef_high_speed_threshold → full drain (ploughing through at speed)
	if not _sunk and _world_map != null:
		if _world_map.get_terrain_at(position) == WorldMap.Terrain.REEF_WATER:
			var spd: float = velocity.length()
			var drain_factor: float
			if spd < reef_low_speed_threshold:
				drain_factor = 0.0
			elif spd < reef_high_speed_threshold:
				drain_factor = 0.5
			else:
				drain_factor = 1.0
			if drain_factor > 0.0:
				_apply_hull_damage(reef_drain_rate * drain_factor * delta)

	# Rock look-ahead: capture velocity NOW (before collision zeroes it) so
	# we know direction for knockback. Damage is applied after movement.
	var rock_hit_vel: Vector2 = Vector2.ZERO
	if not _sunk and velocity.length() > 5.0:
		var next_check: Vector2 = position + velocity * delta
		if _any_hull_sample_on_terrain(next_check, rotation, WorldMap.Terrain.ROCK):
			rock_hit_vel = velocity

	# Terrain modifiers (M5): deep water = faster + wider turns.
	var speed_mod: float = 1.0
	var turn_mod: float = 1.0
	if _world_map != null:
		var terrain_here: int = _world_map.get_terrain_at(position)
		if terrain_here == WorldMap.Terrain.DEEP_WATER:
			speed_mod = deep_water_speed_multiplier
			turn_mod = deep_water_turn_multiplier

	# Resolve normalized tunables into pixel-space physics for this frame.
	var max_speed_px: float = max_speed * ship_length * speed_mod
	var thrust_px: float = thrust * ship_length * speed_mod / mass
	var eff_turn_accel: float = turn_accel / mass
	var eff_max_turn_rate: float = max_turn_rate * turn_mod

	# §13 Phase 2/3 — Muted wheel during swing + smooth recovery ramp.
	# `swing_factor` is 1.0 in DEPLOYED_BITTEN and lerps to 0.0 over
	# recovery_duration_s after release. We interpolate the responsiveness
	# multiplier between 1.0 (fully recovered) and swing_wheel_responsiveness
	# (full swing), so the wheel feels weakest mid-swing and smoothly
	# regains full authority during the follow-through.
	var swing_factor: float = anchor.get_swing_factor() if anchor != null else 0.0
	if swing_factor > 0.0:
		var wr: float = lerpf(1.0, anchor.swing_wheel_responsiveness, swing_factor)
		eff_max_turn_rate *= wr
		eff_turn_accel *= wr

	# Pull steering from the wheel station (0 if nobody at the wheel).
	var steer: float = wheel.steering if wheel != null else 0.0

	# Pull sail level from the sails station (0 if no sails configured).
	var sail_level: float = sails.sail_level if sails != null else 0.0

	# Turn rate scales with current speed so a stalled ship barely turns.
	var speed_ratio: float = clamp(velocity.length() / max_speed_px, 0.0, 1.0)
	var turn_scale: float = lerp(turn_scale_at_zero_speed, 1.0, speed_ratio)

	# Grounded-recovery override: if the ship is stopped against land, give
	# full turn power so the player can rotate out instead of being permanently
	# pinned by the at-zero-speed turn penalty. Doesn't affect normal coast
	# scraping at speed (only kicks in when essentially halted).
	if velocity.length() < max_speed_px * 0.05 and _count_hull_samples_on_land(position, rotation) > 0:
		turn_scale = 1.0

	# Active steering ramps toward target turn rate; releasing decays to 0.
	# Two separate cases avoids drag fighting input.
	# M5.6.7: during DEPLOYED_BITTEN the wheel's role shifts entirely to
	# rope-frame lean control (handled in anchor.gd's apply_rope_constraint).
	# Skip the world-frame wheel→angular_velocity update so the two
	# systems don't double-count. Angular_velocity still decays naturally
	# so any residual rotation winds down.
	var in_bitten: bool = anchor != null and anchor.state == Anchor.State.DEPLOYED_BITTEN
	if in_bitten:
		angular_velocity = move_toward(angular_velocity, 0.0, angular_drag * delta)
	elif absf(steer) > 0.01:
		var target_turn_rate: float = steer * eff_max_turn_rate * turn_scale
		angular_velocity = move_toward(angular_velocity, target_turn_rate, eff_turn_accel * delta)
	else:
		angular_velocity = move_toward(angular_velocity, 0.0, angular_drag * delta)

	# Apply rotation freely. We deliberately don't block rotations that
	# would clip the hull into land: in tight corners every direction may
	# increase overlap, which would lock the ship. The per-axis position
	# rule below still prevents the ship from sliding deeper into land, so
	# the player can always rotate to face open water and sail out. Cost
	# is a brief visual hull-clip during the rotation; acceptable for
	# placeholder art.
	rotation += angular_velocity * delta

	# Forward thrust formula: thrust * sail_level * alignment * wind_strength.
	# In Godot 2D, rotation 0 points right, so forward = (cos, sin) = Vector2.RIGHT rotated.
	var forward: Vector2 = Vector2.RIGHT.rotated(rotation)

	# Alignment factor + tack state machine (M7.1).
	# Outside the irons cone: soft-floored alignment (lerp(min, 1, raw)).
	# Inside the cone: `irons_alignment` by default; `grace_alignment`
	# during EXITING so the ship coasts through after a successful tack.
	# When anchor is deployed, irons are suppressed (full alignment).
	var alignment: float = 1.0
	var wind_str: float = 1.0
	if _wind != null:
		var dot: float = forward.dot(_wind.wind_direction)
		# `dot < -cos(cone_half)` means heading is within cone_half degrees
		# of directly upwind — the irons cone.
		var cos_cone_half: float = cos(deg_to_rad(_wind.irons_cone_degrees * 0.5))
		var in_cone: bool = dot < -cos_cone_half

		# Anchor suppresses the IRONS STATE MACHINE (sails player has full
		# freedom during deployment — no tack timing penalty), but wind
		# direction still matters for thrust magnitude. Use the outside-
		# cone formula directly so head-on swings bleed speed and tail-on
		# swings sustain — otherwise alignment=1.0 lets the ship orbit
		# indefinitely with any sail level.
		if anchor != null and (anchor.state == Anchor.State.DEPLOYED_BITTEN or anchor.state == Anchor.State.RAISING):
			var raw: float = (dot + 1.0) * 0.5
			alignment = lerpf(_wind.min_alignment, 1.0, raw)
		else:
			# State machine transitions.
			match tack_state:
				TackState.READY:
					beats_to_next_beat = 9999.0
					if in_cone:
						tack_state = TackState.COUNTDOWN
						_tack_timer = _wind.countdown_duration_s
						beat_count = 0
						_beat_n = 0
						accumulated_impulse = 0.0
				TackState.COUNTDOWN:
					_tack_timer -= delta
					# Keep markers visible and approaching during the lead-in.
					beats_to_next_beat = _tack_timer / beat_tempo_s + 1.0
					if not in_cone:
						tack_state = TackState.READY
						beats_to_next_beat = 9999.0
					elif _tack_timer <= 0.0:
						_transition_to_rhythm()
				TackState.RHYTHM:
					if not in_cone:
						_transition_to_exiting()
					else:
						_update_rhythm_beat(delta)
				TackState.EXITING:
					_grace_timer -= delta
					if _grace_timer <= 0.0:
						tack_state = TackState.READY
				TackState.FAILED:
					if not in_cone:
						tack_state = TackState.READY

			# Resolve alignment from state and cone.
			if in_cone:
				alignment = _wind.grace_alignment if tack_state == TackState.EXITING else _wind.irons_alignment
			else:
				var raw: float = (dot + 1.0) * 0.5
				alignment = lerpf(_wind.min_alignment, 1.0, raw)
		wind_str = _wind.wind_strength

	velocity += forward * thrust_px * sail_level * alignment * wind_str * delta

	# Split velocity into forward and lateral components, apply different drags.
	# Lateral drag is high so the hull "grips" the water and velocity realigns
	# with heading instead of skidding sideways.
	# §13 Phase 2/3 — during a committed swing both axes use the low
	# `swing_drag`. M5.6.6 heavy-release: `forward_drag` STAYS at swing_drag
	# for the full recovery window (forward momentum carries through the
	# follow-through), while `lateral_drag` lerps smoothly back to normal so
	# the hull grips sideways again once the player starts steering. After
	# recovery completes (swing_factor == 0), both snap back to normal.
	var fwd_drag: float = forward_drag
	var lat_drag: float = lateral_drag
	if anchor != null and swing_factor > 0.0:
		fwd_drag = anchor.swing_drag
		lat_drag = lerpf(lateral_drag, anchor.swing_drag, swing_factor)
	var forward_vel: Vector2 = forward * velocity.dot(forward)
	var lateral_vel: Vector2 = velocity - forward_vel
	forward_vel *= 1.0 - clamp(fwd_drag * delta, 0.0, 1.0)
	lateral_vel *= 1.0 - clamp(lat_drag * delta, 0.0, 1.0)
	velocity = forward_vel + lateral_vel

	# Drain pending beat impulse smoothly (forward direction at time of drain).
	if _pending_impulse > 0.001:
		var drain_rate: float = (beat_impulse_base * ship_length) / maxf(beat_impulse_smooth_s, 0.001)
		var apply: float = minf(_pending_impulse, drain_rate * delta)
		velocity += Vector2.RIGHT.rotated(rotation) * apply
		_pending_impulse -= apply

	# Speed cap (in pixel units).
	if velocity.length() > max_speed_px:
		velocity = velocity.normalized() * max_speed_px

	# Apply movement with per-axis land collision. Rule: a move is BLOCKED
	# only if it would put MORE hull samples onto land than currently. This
	# lets the ship escape a stuck pose — moves that keep the count the
	# same (sliding along coast) or reduce it (sailing free) always pass.
	var next_pos: Vector2 = position + velocity * delta
	var current_count: int = _count_hull_samples_on_land(position, rotation)

	var test_x: Vector2 = Vector2(next_pos.x, position.y)
	if _count_hull_samples_on_land(test_x, rotation) > current_count:
		velocity.x = 0.0
	else:
		position.x = next_pos.x
		current_count = _count_hull_samples_on_land(position, rotation)

	var test_y: Vector2 = Vector2(position.x, next_pos.y)
	if _count_hull_samples_on_land(test_y, rotation) > current_count:
		velocity.y = 0.0
	else:
		position.y = next_pos.y

	# Anchor rope constraint (M5.6.3). Rigid land-aware distance pin when
	# bitten; cancels outward radial velocity, preserving tangential
	# velocity → slingshot arc. No-op in non-bitten anchor states.
	if anchor != null:
		anchor.apply_rope_constraint(self, delta)

	# Rock impact: reflect velocity, freeze input, apply speed-scaled damage.
	if rock_hit_vel != Vector2.ZERO:
		var spd: float = rock_hit_vel.length()
		var t: float = clampf(
			(spd - rock_low_speed_threshold) / maxf(rock_high_speed_threshold - rock_low_speed_threshold, 1.0),
			0.0, 1.0)
		var dmg: float = lerpf(rock_damage_low, rock_damage_high, t)
		var bounce: float = lerpf(rock_bounce_low, rock_bounce_high, t)
		velocity = -rock_hit_vel.normalized() * bounce
		angular_velocity = 0.0
		_rock_freeze_timer = rock_freeze_duration
		take_damage(dmg)
		if _camera != null and _camera.has_method("punch"):
			_camera.punch(-rock_hit_vel.normalized(), lerpf(rock_shake_low, rock_shake_high, t))


func _count_hull_samples_on_land(world_pos: Vector2, rot: float) -> int:
	if _world_map == null:
		return 0
	var count: int = 0
	for sample in _HULL_SAMPLE_POINTS:
		var sample_world: Vector2 = world_pos + sample.rotated(rot)
		var terrain: int = _world_map.get_terrain_at(sample_world)
		if terrain == WorldMap.Terrain.SAND \
			or terrain == WorldMap.Terrain.GRASS \
			or terrain == WorldMap.Terrain.FOREST \
			or terrain == WorldMap.Terrain.ROCK:
			count += 1
	return count
