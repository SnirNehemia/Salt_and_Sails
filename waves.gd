extends Node2D
# Procedurally drawn wave marks scattered across the sea so the player can
# perceive ship speed and direction. Pure decoration — no gameplay effect.

# Half-width/height of the wave field, in pixels. Waves are drawn from
# -extent to +extent on both axes.
@export var extent: float = 4000.0

# Spacing between wave marks in the base grid.
@export var spacing: float = 90.0

# Length of each little dash.
@export var dash_length: float = 10.0

# Stroke thickness.
@export var thickness: float = 2.0

# Color of the wave marks (white, semi-transparent on the sea blue).
@export var wave_color: Color = Color(1, 1, 1, 0.22)


func _draw() -> void:
	var n: int = int(extent / spacing)
	for ix in range(-n, n + 1):
		for iy in range(-n, n + 1):
			# Deterministic jitter so the grid doesn't look like a grid.
			var jitter_x: float = sin(float(ix) * 12.9898 + float(iy) * 78.233) * spacing * 0.35
			var jitter_y: float = cos(float(ix) * 39.346 + float(iy) * 11.135) * spacing * 0.35
			var pos: Vector2 = Vector2(ix * spacing + jitter_x, iy * spacing + jitter_y)
			var half: Vector2 = Vector2(dash_length * 0.5, 0)
			draw_line(pos - half, pos + half, wave_color, thickness)
