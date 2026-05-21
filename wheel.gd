extends "res://station.gd"
# Wheel station: while occupied, the occupant's left/right input becomes
# the ship's steering. While unoccupied, steering is 0 and the ship coasts.
#
# Action key (Q / /) at the wheel: emits `bridge_toggle_requested` for the
# Bridge node to listen to. The sails-folded gate is enforced in bridge.gd.

signal bridge_toggle_requested

# Steering value the ship reads. -1.0 = full left, +1.0 = full right, 0.0 = none.
var steering: float = 0.0


func _handle_occupied_input(player: Node, _delta: float) -> void:
	steering = Input.get_axis(player.input_prefix + "_left", player.input_prefix + "_right")
	if Input.is_action_just_pressed(player.input_prefix + "_tack"):
		bridge_toggle_requested.emit()


func _release() -> void:
	steering = 0.0
	super._release()
