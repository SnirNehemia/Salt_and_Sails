extends "res://station.gd"
# Wheel station: while occupied, the occupant's left/right input becomes
# the ship's steering. While unoccupied, steering is 0 and the ship coasts.

# Steering value the ship reads. -1.0 = full left, +1.0 = full right, 0.0 = none.
var steering: float = 0.0


func _handle_occupied_input(player: Node, _delta: float) -> void:
	steering = Input.get_axis(player.input_prefix + "_left", player.input_prefix + "_right")


func _release() -> void:
	steering = 0.0
	super._release()
