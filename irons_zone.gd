extends Node2D
# World-space visualization of the irons cone (§4 / §4b polish addendum).
# Renders a translucent red wedge on the water that:
#   - Apex sits at the ship's position (this node is a child of Ship).
#   - Opens in the direction OPPOSITE to wind_direction (upwind = source
#     of the wind = the direction the ship can't sail toward).
#   - Spans `_wind.irons_cone_degrees` (matches the physics exactly).
#   - Extends `length_in_ship_lengths * ship_length` upwind.
#   - Anchored to wind, NOT ship heading — counter-rotates the parent's
#     rotation each frame so the wedge stays put in world space as the
#     ship spins. Players internalize wind as the fixed reference frame.
#   - Hidden when sails are fully furled (alignment is moot, no point
#     warning about a zone you're not affected by).
#
# Place this node as the FIRST child of Ship so it draws under the hull
# (above the sea/waves, below the ship and its station markers).

@export var fill_color: Color = Color(0.95, 0.10, 0.10, 0.18)

# Length of the wedge expressed in ship-lengths (so the wedge scales with
# `ship_length` automatically if the hull is resized).
@export var length_in_ship_lengths: float = 2.0

# How many triangle segments to use along the curved far edge. Higher =
# smoother arc; 14–20 is plenty.
@export var arc_segments: int = 16


var _ship: Ship = null
var _wind: Node = null
var _sails: Node = null


func _ready() -> void:
	# Absolute paths to avoid _ready-order issues (children's _ready fires
	# before parent's in Godot 4).
	_ship = get_node_or_null("/root/Main/Ship") as Ship
	_wind = get_node_or_null("/root/Main/Wind")
	_sails = get_node_or_null("/root/Main/Ship/Sails")


func _process(_delta: float) -> void:
	# Counter-rotate the parent (Ship)'s rotation so this node is effectively
	# in world space. Drawing then happens in unrotated screen coordinates.
	if _ship != null:
		rotation = -_ship.rotation
	queue_redraw()


func _draw() -> void:
	if _ship == null or _wind == null or _sails == null:
		return
	# Hidden when fully furled — declutters the "preparing to tack" moment.
	if _sails.sail_level <= 0.001:
		return

	# Wedge opens upwind (opposite to where the wind blows toward).
	var upwind: Vector2 = -_wind.wind_direction
	var length: float = length_in_ship_lengths * _ship.ship_length
	var half_angle: float = deg_to_rad(_wind.irons_cone_degrees * 0.5)

	# Apex at origin (ship position), then arc of points along the far edge.
	var pts: PackedVector2Array = PackedVector2Array()
	pts.append(Vector2.ZERO)
	for i in range(arc_segments + 1):
		var t: float = float(i) / float(arc_segments)
		var angle: float = lerpf(-half_angle, half_angle, t)
		pts.append(upwind.rotated(angle) * length)

	# Per-vertex colors: apex opaque, arc edge fully transparent → radial fade.
	var colors: PackedColorArray = PackedColorArray()
	var edge_color: Color = Color(fill_color.r, fill_color.g, fill_color.b, 0.0)
	colors.append(fill_color)       # apex
	for i in range(arc_segments + 1):
		colors.append(edge_color)   # far edge

	draw_polygon(pts, colors)
