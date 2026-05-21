extends "res://station.gd"
# Sails station: while occupied, occupant taps up/down to raise/lower the
# sails in discrete steps. The commanded level (`_target_level`) changes
# instantly, but the actual `sail_level` smoothly chases it — that's the
# delay between a player tapping the rigging and the canvas catching wind.
# The ship reads `sail_level`; the HUD does too.
#
# M4.5: the occupant's `_tack` key (Q for p1, RShift for p2) emits the
# `tack_thrown` signal — the ship listens for this and uses it to
# transition out of the IRONS_WINDOW state.

signal tack_thrown(player: Node)

# How much each up/down tap changes the commanded sail level.
@export var step: float = 0.25

# How fast actual sail_level chases the commanded target.
# Units are sail-level-units per second. response_rate = 0.8 → going from
# fully furled (0) to fully raised (1) takes 1.25 seconds; a single 10% tap
# resolves in ~0.125 seconds. Lower this to make sails feel sluggish.
@export var response_rate: float = 0.8

# Current physical position of the sails — what the ship and HUD read.
var sail_level: float = 0.0

# Player-commanded target. Set by tapping up/down at the station.
var _target_level: float = 0.0

# Bridge reference for the raise-block check. Resolved lazily because
# children's _ready order is undefined.
var _bridge: Node = null


func _handle_occupied_input(player: Node, _delta: float) -> void:
	if Input.is_action_just_pressed(player.input_prefix + "_up"):
		# Block raising while the bridge isn't stowed — you can't unfurl
		# canvas with the gangplank out. Lower still works.
		if _bridge_is_stowed():
			_target_level = clampf(_target_level + step, 0.0, 1.0)
	elif Input.is_action_just_pressed(player.input_prefix + "_down"):
		_target_level = clampf(_target_level - step, 0.0, 1.0)
	if Input.is_action_just_pressed(player.input_prefix + "_tack"):
		tack_thrown.emit(player)


func _bridge_is_stowed() -> bool:
	if _bridge == null:
		_bridge = get_node_or_null("/root/Main/Ship/Bridge")
	if _bridge == null or not _bridge.has_method("is_stowed"):
		return true  # no bridge in scene → unblocked
	return _bridge.is_stowed()


func _physics_process(delta: float) -> void:
	# Inherited: handle claim/release + dispatch to _handle_occupied_input.
	super._physics_process(delta)
	# Smoothly slide actual sail level toward the commanded target.
	sail_level = move_toward(sail_level, _target_level, response_rate * delta)
