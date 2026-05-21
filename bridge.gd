extends Node2D
class_name Bridge
# Bridge / gangplank deployed from the ship's starboard side. The wheel
# station's ACTION key (Q / /) toggles it. Locks the ship in place when
# the outer edge reaches sand; otherwise hangs over water until retracted.
#
# State machine:
#   STOWED        → invisible, length=0.
#   EXTENDING     → length lerps 0 → bridge_length over extend_duration.
#   OPEN          → fully extended over non-sand. Ship still moves.
#   LOCKED        → fully extended with outer edge on sand. ship.is_docked.
#   RETRACTING    → length lerps back to 0; ship unlocks immediately on entry.
#
# Sails-folded is required to BEGIN extending. Once extended, sails can't
# be raised again (enforced in sails.gd) until the bridge is back to STOWED.

signal state_changed(new_state: int)

enum State { STOWED, EXTENDING, OPEN, LOCKED, RETRACTING }

# How far the bridge reaches outward from the ship's hull (px).
@export var bridge_length: float = 120.0

# How wide the bridge is along the ship's length (px). ~0.3 of hull length.
@export var bridge_width: float = 40.0

# Local offset of the bridge's inner edge from the ship origin (px).
# +Y is starboard. The hull edge sits around y=30.
@export var bridge_inner_y: float = 30.0

# Seconds to fully extend or retract.
@export var extend_duration: float = 0.8

# Sample points along the OUTER edge that test for sand at full extension.
@export var outer_sample_count: int = 5

# Visual: brown for unsafe / over-water; tan for locked-on-sand.
@export var bridge_color_open: Color = Color(0.45, 0.30, 0.16, 0.95)
@export var bridge_color_locked: Color = Color(0.78, 0.62, 0.34, 1.0)

var state: int = State.STOWED
var _length: float = 0.0  # current rendered length (0..bridge_length)

@onready var _ship: Ship = get_parent() as Ship
@onready var _sails: Node = get_node_or_null("/root/Main/Ship/Sails")
@onready var _wheel: Node = get_node_or_null("/root/Main/Ship/Wheel")
@onready var _world_map: Node = get_node_or_null("/root/Main/WorldMap")


func _ready() -> void:
	if _wheel != null and _wheel.has_signal("bridge_toggle_requested"):
		_wheel.bridge_toggle_requested.connect(_on_toggle_requested)


func is_stowed() -> bool:
	return state == State.STOWED


func _on_toggle_requested() -> void:
	match state:
		State.STOWED:
			# Sails-folded gate. (No visual feedback yet — Q is silent if blocked.)
			if _sails != null and _sails.sail_level <= 0.001:
				_set_state(State.EXTENDING)
		State.OPEN, State.LOCKED:
			# Unlock immediately on retract.
			if _ship != null:
				_ship.is_docked = false
			_set_state(State.RETRACTING)
		# EXTENDING / RETRACTING are mid-animation; ignore presses.


func _process(delta: float) -> void:
	var rate: float = bridge_length / maxf(extend_duration, 0.001)
	match state:
		State.EXTENDING:
			_length = minf(_length + rate * delta, bridge_length)
			if _length >= bridge_length:
				_finish_extension()
		State.RETRACTING:
			_length = maxf(_length - rate * delta, 0.0)
			if _length <= 0.0:
				_set_state(State.STOWED)
		_:
			pass
	queue_redraw()


func _finish_extension() -> void:
	# Test outer edge against terrain. If any sample is on sand → LOCKED.
	var on_sand: bool = _outer_edge_touches_sand()
	if on_sand:
		if _ship != null:
			_ship.is_docked = true
			_ship.velocity = Vector2.ZERO
			_ship.angular_velocity = 0.0
		_set_state(State.LOCKED)
	else:
		_set_state(State.OPEN)


func _outer_edge_touches_sand() -> bool:
	if _world_map == null:
		return false
	# Outer edge sample points in WORLD space.
	for i in range(outer_sample_count):
		var t: float = float(i) / float(maxi(outer_sample_count - 1, 1))
		# Bridge spans x ∈ [-bridge_width/2, +bridge_width/2] in ship-local.
		var lx: float = lerpf(-bridge_width * 0.5, bridge_width * 0.5, t)
		var ly: float = bridge_inner_y + bridge_length
		var world: Vector2 = to_global(Vector2(lx, ly))
		if _world_map.get_terrain_at(world) == WorldMap.Terrain.SAND:
			return true
	return false


# Returns the bridge's polygon in ship-local space — used by player.gd to
# allow walking across the gap.
func get_local_polygon() -> PackedVector2Array:
	if _length <= 0.0:
		return PackedVector2Array()
	var hw: float = bridge_width * 0.5
	return PackedVector2Array([
		Vector2(-hw, bridge_inner_y),
		Vector2(hw, bridge_inner_y),
		Vector2(hw, bridge_inner_y + _length),
		Vector2(-hw, bridge_inner_y + _length),
	])


func _set_state(new_state: int) -> void:
	if state == new_state:
		return
	state = new_state
	state_changed.emit(state)


func _draw() -> void:
	if _length <= 0.0:
		return
	var hw: float = bridge_width * 0.5
	var plank: PackedVector2Array = PackedVector2Array([
		Vector2(-hw, bridge_inner_y),
		Vector2(hw, bridge_inner_y),
		Vector2(hw, bridge_inner_y + _length),
		Vector2(-hw, bridge_inner_y + _length),
	])
	var col: Color = bridge_color_locked if state == State.LOCKED else bridge_color_open
	draw_colored_polygon(plank, col)
	# A few darker cross-planks for visual texture.
	var plank_color: Color = Color(col.r * 0.7, col.g * 0.7, col.b * 0.7, col.a)
	var n: int = 4
	for i in range(1, n):
		var y: float = bridge_inner_y + (_length * float(i) / float(n))
		draw_line(Vector2(-hw, y), Vector2(hw, y), plank_color, 1.5)
