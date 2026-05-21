extends "res://station.gd"
# Cabin station: while occupied, opens the right-side map panel
# (hud_treasure_map.gd). The occupant's tack key (Q for p1, `/` for p2)
# toggles between the hand-painted TREASURE MAP fragment and a view of
# the full WORLD MAP — the cabin player's job is to mentally match the
# two and call out where to sail.
#
# §9 design: while the cabin is occupied, the other player handles BOTH
# wheel and sails alone. The cabin player isn't sailing — they're
# navigating. Direction keys are intentionally idle here so the input
# load on the cabin player is light.

# False = show the hand-painted fragment. True = show the full world.
# HUD reads this every frame to pick which texture to display.
var show_world_map: bool = false


func _handle_occupied_input(player: Node, _delta: float) -> void:
	if Input.is_action_just_pressed(player.input_prefix + "_tack"):
		show_world_map = not show_world_map


func _claim(player: Node) -> void:
	super._claim(player)
	# Always open on the fragment first — that's the "what am I looking
	# for" view. Press tack to flip to the "where am I" world view.
	show_world_map = false
