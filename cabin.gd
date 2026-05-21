extends "res://station.gd"
# Cabin station: while occupied, opens the bottom-left map panel
# (hud_treasure_map.gd). Controls while in the cabin:
#
#   A / D (left / right) — toggle between the TREASURE MAP fragment
#          and the WORLD MAP view.
#   Q / tack             — toggle greyscale on the CURRENTLY SHOWN map.
#                          Each map has its own independent greyscale state
#                          so players can mark collected treasures without
#                          affecting the world-map view, and vice versa.
#                          Both states PERSIST across cabin visits.
#
# §9 design: while the cabin is occupied, the other player handles BOTH
# wheel and sails alone. The cabin player isn't sailing — they're
# navigating.

# False = show the hand-painted fragment. True = show the full world.
# Reset to false each time the cabin is claimed.
var show_world_map: bool = false

# Per-map greyscale toggles. Independent so Q marks only the visible map.
# Neither resets on re-entry — state is sticky (used as "collected" marker).
var is_treasure_greyscale: bool = false
var is_world_greyscale: bool = false


func _handle_occupied_input(player: Node, _delta: float) -> void:
	# A or D flips between treasure fragment and world map.
	if Input.is_action_just_pressed(player.input_prefix + "_left") \
			or Input.is_action_just_pressed(player.input_prefix + "_right"):
		show_world_map = not show_world_map
	# Q / tack toggles greyscale on whichever map is currently visible.
	if Input.is_action_just_pressed(player.input_prefix + "_tack"):
		if show_world_map:
			is_world_greyscale = not is_world_greyscale
		else:
			is_treasure_greyscale = not is_treasure_greyscale


func _claim(player: Node) -> void:
	super._claim(player)
	# Always open on the fragment first — that's the "what am I looking
	# for" view. Press A/D to flip to the "where am I" world view.
	show_world_map = false
	# is_treasure_greyscale and is_world_greyscale are NOT reset here.
