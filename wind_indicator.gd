extends Node2D
# On-screen wind indicator. Lives in the HUD CanvasLayer so it stays in
# screen-space regardless of camera position. Rotates to point in the
# direction the wind is blowing toward (tip = where the wind pushes you).
#
# Pure visual — reads from the Wind node, no gameplay effect.

@export var arrow_color: Color = Color(1.0, 1.0, 1.0, 0.9)
@export var shaft_length: float = 44.0
@export var shaft_thickness: float = 3.0
@export var arrowhead_size: float = 14.0

var _wind: Node = null


func _ready() -> void:
	_wind = get_node_or_null("/root/Main/Wind")


func _process(_delta: float) -> void:
	if _wind != null:
		rotation = _wind.wind_direction.angle()
		queue_redraw()


func _draw() -> void:
	# Arrow centered on this node's origin, pointing along +X (rotation 0).
	# When this node's `rotation` is set, the whole arrow rotates with it.
	var tail: Vector2 = Vector2(-shaft_length * 0.5, 0)
	var tip: Vector2 = Vector2(shaft_length * 0.5, 0)
	draw_line(tail, tip, arrow_color, shaft_thickness)

	var head_back: Vector2 = tip - Vector2(arrowhead_size, 0)
	var head_points: PackedVector2Array = PackedVector2Array([
		tip,
		head_back + Vector2(0, -arrowhead_size * 0.5),
		head_back + Vector2(0, arrowhead_size * 0.5),
	])
	draw_colored_polygon(head_points, arrow_color)
