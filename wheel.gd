extends "res://station.gd"
# Wheel station: while occupied, the occupant's left/right input becomes
# the ship's steering. While unoccupied, steering is 0 and the ship coasts.
#
# Action key (Q / /) at the wheel: emits `bridge_toggle_requested` for the
# Bridge node to listen to. The sails-folded gate is enforced in bridge.gd.
#
# Anchor gesture (M5.6):
#   - Hold S (_down): enter AIMING; A/D shifts aim angle; steering suppressed.
#   - Release S: drop anchor. Bites instantly if sails < threshold, else drags.
#   - W (_up) press: cancels AIMING, or raises a DEPLOYED anchor (instant).

signal bridge_toggle_requested

# Steering value the ship reads. -1.0 = full left, +1.0 = full right, 0.0 = none.
var steering: float = 0.0

@onready var _anchor: Node = get_node_or_null("/root/Main/Ship/Anchor")


func _handle_occupied_input(player: Node, _delta: float) -> void:
	var down_held: bool = Input.is_action_pressed(player.input_prefix + "_down")
	var up_pressed: bool = Input.is_action_just_pressed(player.input_prefix + "_up")

	# Anchor gesture (state-machine driven by S hold/release and W press).
	if _anchor != null:
		match _anchor.state:
			Anchor.State.STOWED:
				if down_held:
					_anchor.start_aiming()
			Anchor.State.AIMING:
				if up_pressed:
					_anchor.cancel()
				elif not down_held:
					_anchor.drop()
				else:
					var aim: float = Input.get_axis(
						player.input_prefix + "_left",
						player.input_prefix + "_right"
					)
					_anchor.update_aim(-aim, _delta)
			Anchor.State.DEPLOYED_BITTEN:
				if up_pressed:
					_anchor.raise_anchor()

	# Steering: suppressed while AIMING (A/D are aim controls).
	if _anchor != null and _anchor.state == Anchor.State.AIMING:
		steering = 0.0
	else:
		steering = Input.get_axis(player.input_prefix + "_left", player.input_prefix + "_right")

	if Input.is_action_just_pressed(player.input_prefix + "_tack"):
		bridge_toggle_requested.emit()


func _release() -> void:
	steering = 0.0
	# Cancel a mid-aim anchor (no accidental drop on station release).
	if _anchor != null and _anchor.state == Anchor.State.AIMING:
		_anchor.cancel()
	super._release()
