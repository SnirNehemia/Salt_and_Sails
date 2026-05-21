extends "res://station.gd"
# Dig station (bow): hold the ACTION key (Q / /) while at this station
# to dig. Progress fills only when BOTH gating conditions hold:
#   1. ship.velocity.length() < dig_speed_threshold (drifting / stopped),
#   2. ship center is within dig_distance of WorldMap's treasure tile.
# If either fails, progress PAUSES (does not reset).
# On full progress, `treasure_collected` fires once.
#
# Claim / release: INTERACTION key (E / Enter) as normal.

signal treasure_collected

# World-px radius from the magenta treasure tile within which dig is valid.
# Also controls the radius of the green zone circle shown while digging.
@export var dig_distance: float = 120.0

# Ship speed (px/sec) below which dig progress can fill.
@export var dig_speed_threshold: float = 30.0

# Seconds of valid held-action progress required to collect the treasure.
@export var dig_duration: float = 2.0

# 0..1 fill. Always 0 when unoccupied.
var dig_progress: float = 0.0

# True when both gating conditions are met this frame.
var dig_active: bool = false

var _collected: bool = false

# --- Progress-bar visual tunables ---
@export var bar_width: float = 60.0
@export var bar_height: float = 8.0
@export var bar_y_offset: float = -20.0
@export var bar_bg_color: Color = Color(0.1, 0.08, 0.05, 0.85)
@export var bar_active_color: Color = Color(0.95, 0.8, 0.4, 1.0)
@export var bar_paused_color: Color = Color(0.55, 0.4, 0.2, 0.9)

# --- Dig-zone circle visual tunables ---
@export var zone_segments: int = 40
# Fill color of the solid interior of the dig circle.
@export var zone_fill_color: Color = Color(0.3, 0.9, 0.4, 0.25)
# Where the fade ring begins, as a fraction of dig_distance (0..1).
# 0.75 = solid for 75% of radius, then fades over the outer 25%.
@export var zone_fade_start: float = 0.75

@onready var _ship: Ship = get_node_or_null("/root/Main/Ship") as Ship
@onready var _world_map: Node = get_node_or_null("/root/Main/WorldMap")


func _handle_occupied_input(player: Node, delta: float) -> void:
	if _collected:
		return
	# Dig fills only while the ACTION key (Q / /) is held.
	# Releasing pauses progress; re-hold to continue. Interact (E) releases.
	var holding: bool = Input.is_action_pressed(player.input_prefix + "_tack")
	dig_active = holding and _conditions_met()
	if dig_active:
		dig_progress = clampf(dig_progress + delta / dig_duration, 0.0, 1.0)
		if dig_progress >= 1.0:
			_collected = true
			treasure_collected.emit()


func _release() -> void:
	dig_progress = 0.0
	dig_active = false
	_collected = false
	super._release()


func _conditions_met() -> bool:
	if _ship == null or _world_map == null:
		return false
	if not _world_map.has_treasure():
		return false
	if _ship.velocity.length() >= dig_speed_threshold:
		return false
	return _ship.position.distance_to(_world_map.get_treasure_pos()) < dig_distance


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if occupant == null or _collected:
		return
	_draw_zone()
	# Progress bar above the station.
	var origin: Vector2 = Vector2(-bar_width * 0.5, bar_y_offset)
	draw_rect(Rect2(origin, Vector2(bar_width, bar_height)), bar_bg_color, true)
	var fill_w: float = bar_width * clampf(dig_progress, 0.0, 1.0)
	if fill_w > 0.0:
		var c: Color = bar_active_color if dig_active else bar_paused_color
		draw_rect(Rect2(origin, Vector2(fill_w, bar_height)), c, true)


func _draw_zone() -> void:
	# Circle centered on ship origin (not the bow station offset) to match
	# the physics check. Station is at (60,0) in ship-local space, so the
	# ship origin in station-local draw space is (-position.x, -position.y).
	var center: Vector2 = Vector2(-position.x, -position.y)
	var inner_r: float = dig_distance * zone_fade_start
	var transparent: Color = Color(zone_fill_color.r, zone_fill_color.g, zone_fill_color.b, 0.0)

	# 1. Solid inner disk.
	var disk_pts: PackedVector2Array = PackedVector2Array()
	disk_pts.append(center)
	for i in range(zone_segments + 1):
		var a: float = TAU * float(i) / float(zone_segments)
		disk_pts.append(center + Vector2(cos(a), sin(a)) * inner_r)
	draw_colored_polygon(disk_pts, zone_fill_color)

	# 2. Fade ring from inner_r to dig_distance. Each segment is a quad
	#    (4-vertex polygon) with inner edge at zone_fill_color and outer
	#    edge at transparent, so the gradient only appears at the border.
	for i in range(zone_segments):
		var a0: float = TAU * float(i) / float(zone_segments)
		var a1: float = TAU * float(i + 1) / float(zone_segments)
		var d0: Vector2 = Vector2(cos(a0), sin(a0))
		var d1: Vector2 = Vector2(cos(a1), sin(a1))
		var quad: PackedVector2Array = PackedVector2Array([
			center + d0 * inner_r,
			center + d1 * inner_r,
			center + d1 * dig_distance,
			center + d0 * dig_distance,
		])
		var colors: PackedColorArray = PackedColorArray([
			zone_fill_color, zone_fill_color, transparent, transparent,
		])
		draw_polygon(quad, colors)
