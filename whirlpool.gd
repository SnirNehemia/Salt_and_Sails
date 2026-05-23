extends Node2D
class_name Whirlpool
# Whirlpool hazard (M6.2 per §5). Pulls the ship's velocity toward its center
# within pull_radius. No direct damage — it drags you into rocks and reefs.
# Placeholder visual: concentric arcs that spin over time.

# --- Tunables ---

# Radius (world px) within which the ship feels the pull.
@export var pull_radius: float = 320.0

# Max pull acceleration (px/s²) applied at the center. Scales linearly to
# zero at the edge of pull_radius.
@export var pull_strength: float = 40.0

# Visual: how many concentric ring layers to draw.
@export var ring_count: int = 5
@export var ring_spacing: float = 48.0
@export var ring_thickness: float = 3.0
@export var ring_color: Color = Color(0.3, 0.7, 1.0, 0.7)
# Degrees per second the rings rotate (gives the spiral-drain impression).
@export var spin_rate: float = 90.0

var _ship: Node = null


func _ready() -> void:
	_ship = get_node_or_null("/root/Main/Ship")
	print("[Whirlpool] spawned at world pos %s  ship=%s" % [position, _ship])


func _physics_process(delta: float) -> void:
	if _ship == null or _ship.get("_sunk") == true:
		return
	var to_center: Vector2 = position - _ship.position
	var dist: float = to_center.length()
	if dist >= pull_radius or dist < 1.0:
		return
	# Pull force scales linearly: full at center, zero at edge.
	var strength: float = pull_strength * (1.0 - dist / pull_radius)
	_ship.velocity += to_center.normalized() * strength * delta


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var angle_offset: float = fmod(Time.get_ticks_msec() * 0.001 * spin_rate, 360.0)
	for i in range(ring_count):
		var r: float = ring_spacing * (i + 1)
		var a: float = deg_to_rad(angle_offset + i * 45.0)
		# Draw an arc that covers most of the circle (leaving a small gap to
		# make it look like a spiraling drain rather than full circles).
		draw_arc(Vector2.ZERO, r, a, a + TAU * 0.85, 32, ring_color, ring_thickness, false)
