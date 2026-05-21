extends Camera2D
# Top-level camera that frames the Ship plus any players who have walked
# ashore. Each frame:
#   - target_position = centroid of (Ship + ashore players).
#   - target_zoom     = smallest zoom that fits all tracked points within
#                       `viewport - 2*padding`, clamped to [min_zoom, max_zoom].
# Position and zoom both lerp toward the target so movement stays smooth.
#
# Ashore detection: players with `is_ashore == true` (set by player.gd).

@export var min_zoom: float = 0.5  # most zoomed out
@export var max_zoom: float = 1.5  # most zoomed in
@export var padding_px: float = 240.0
@export var smooth_rate: float = 5.0

var _ship: Node2D = null
var _players: Array = []


func _ready() -> void:
	make_current()
	_ship = get_node_or_null("/root/Main/Ship") as Node2D
	# Snap to ship on the first frame to avoid a visual blink from (0,0).
	if _ship != null:
		global_position = _ship.global_position


func _process(delta: float) -> void:
	if _ship == null:
		return
	var pts: PackedVector2Array = PackedVector2Array()
	pts.append(_ship.global_position)
	for p in get_tree().get_nodes_in_group("players"):
		if p is Node2D and "is_ashore" in p and p.is_ashore:
			pts.append((p as Node2D).global_position)

	var centroid: Vector2 = Vector2.ZERO
	for pt in pts:
		centroid += pt
	centroid /= float(pts.size())

	# Bounding-box span of tracked points.
	var min_p: Vector2 = pts[0]
	var max_p: Vector2 = pts[0]
	for pt in pts:
		min_p = min_p.min(pt)
		max_p = max_p.max(pt)
	var span: Vector2 = max_p - min_p

	# Target zoom: the Camera2D zoom acts as a multiplier where >1 = zoom in,
	# <1 = zoom out. We need the visible area to be >= span + 2*padding on
	# each axis. visible_area = viewport / zoom, so zoom = viewport / visible.
	var vp: Vector2 = get_viewport_rect().size
	var needed_w: float = span.x + padding_px * 2.0
	var needed_h: float = span.y + padding_px * 2.0
	# zoom_x so vp.x / zoom_x >= needed_w → zoom_x <= vp.x / needed_w.
	var zx: float = vp.x / maxf(needed_w, 1.0)
	var zy: float = vp.y / maxf(needed_h, 1.0)
	var z: float = clampf(minf(zx, zy), min_zoom, max_zoom)

	var step: float = clampf(smooth_rate * delta, 0.0, 1.0)
	global_position = global_position.lerp(centroid, step)
	zoom = zoom.lerp(Vector2(z, z), step)
