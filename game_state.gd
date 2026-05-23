extends Node
# Persistent game state shared across scene changes via Autoload.
# Registered as "GameState" in project.godot.

# Path to the map PNG selected in the Map Select screen.
# Defaults to world_01 so Start works even if map select is skipped.
var selected_map_path: String = "res://assets/maps/world_01.png"
