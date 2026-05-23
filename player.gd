extends CharacterBody2D
# Player marker. Same scene is used for P1 and P2 — they differ only by
# `input_prefix` ("p1" / "p2") and `marker_color`.
#
# Two modes:
#   - ON SHIP (default): child of Ship; collision keeps the player on the
#     deck. Walking is screen-cardinal. While at a station, walking is
#     disabled and the station owns input.
#   - ASHORE: reparented to /root/Main; walks in world space. Movement onto
#     water is blocked by checking WorldMap.get_terrain_at(). Crossing back
#     across the bridge polygon re-parents the player to Ship.
#
# Transition: when on the bridge polygon (in ship-local space) AND the
# bridge is OPEN or LOCKED, the player crosses freely. Reparenting happens
# when crossing the bridge midpoint.
#
# On-land dig: while ashore + on SAND + holding the action key, dig_progress
# fills. On full, emits `treasure_collected` — hud_victory.gd listens on
# both P1 and P2.

signal treasure_collected(player: Node)

# --- Tunables ---

@export var input_prefix: String = "p1"
@export var walk_speed: float = 140.0
@export var land_walk_speed: float = 100.0
@export var marker_color: Color = Color(0.9, 0.3, 0.3, 1.0)

# Dig tunables (mirror the M5 dig_station defaults — the station is gone now).
@export var dig_distance: float = 60.0
@export var dig_duration: float = 2.0

# Dig zone circle visuals (same two-pass solid + fading ring pattern).
@export var zone_segments: int = 40
@export var zone_fill_color: Color = Color(0.3, 0.9, 0.4, 0.25)
@export var zone_fade_start: float = 0.75

# Progress-bar visuals (drawn above the player marker).
@export var bar_width: float = 40.0
@export var bar_height: float = 6.0
@export var bar_y_offset: float = -18.0
@export var bar_bg_color: Color = Color(0.1, 0.08, 0.05, 0.85)
@export var bar_active_color: Color = Color(0.95, 0.8, 0.4, 1.0)
@export var bar_paused_color: Color = Color(0.55, 0.4, 0.2, 0.9)

# --- State ---

var occupied_station: Node = null

# True while the player has crossed the bridge and is walking in world space.
var is_ashore: bool = false

# Dig state (only meaningful while ashore + not at a station).
var dig_progress: float = 0.0
var dig_active: bool = false
# Index into world_map.treasure_positions currently being dug (-1 = none).
var _dig_target_index: int = -1

@onready var _visual: Polygon2D = $Visual
@onready var _collision: CollisionShape2D = $CollisionShape2D
@onready var _ship: Node2D = null
@onready var _bridge: Node = null
@onready var _world_map: Node = null


func _ready() -> void:
	_visual.color = marker_color
	add_to_group("players")
	# Look up neighbors once. Players spawn as children of Ship so absolute
	# paths are safe at _ready time.
	_ship = get_node_or_null("/root/Main/Ship") as Node2D
	_bridge = get_node_or_null("/root/Main/Ship/Bridge")
	_world_map = get_node_or_null("/root/Main/WorldMap")


func set_occupied(station: Node) -> void:
	occupied_station = station
	if station != null:
		global_position = station.global_position
		velocity = Vector2.ZERO
		_collision.set_deferred("disabled", true)
	else:
		_collision.set_deferred("disabled", false)


func _physics_process(delta: float) -> void:
	if occupied_station != null:
		return

	var input: Vector2 = Vector2(
		Input.get_axis(input_prefix + "_left", input_prefix + "_right"),
		Input.get_axis(input_prefix + "_up", input_prefix + "_down")
	)
	if input.length() > 1.0:
		input = input.normalized()

	if is_ashore:
		_walk_ashore(input, delta)
		_update_dig(delta)
	else:
		_walk_on_ship(input, delta)


# Deck polygon in ship-local coords. Must match the hull/perimeter in
# ship.tscn so the player can't walk through the "railing." Bridge area
# extends this polygon (handled in _on_ship_walkable).
# (Plain var, not const — Vector2() isn't a compile-time constant in GDScript.)
var _DECK_POLYGON: PackedVector2Array = PackedVector2Array([
	Vector2(79, 0), Vector2(43, -30), Vector2(-49, -30),
	Vector2(-58, 0), Vector2(-49, 30), Vector2(43, 30),
])


func _walk_on_ship(input: Vector2, delta: float) -> void:
	# Code-based bounds: the player may only stand inside the deck polygon
	# or on the bridge polygon. Per-axis test so we slide along the railing.
	# input is in screen/world space; polygon check is in ship-local space,
	# so we convert via to_global / to_local each step.
	var step: Vector2 = input * walk_speed * delta
	if step != Vector2.ZERO:
		var cur_global: Vector2 = _ship.to_global(position)
		var next_x_local: Vector2 = _ship.to_local(cur_global + Vector2(step.x, 0))
		if _on_ship_walkable(next_x_local):
			position = next_x_local
		var next_y_local: Vector2 = _ship.to_local(_ship.to_global(position) + Vector2(0, step.y))
		if _on_ship_walkable(next_y_local):
			position = next_y_local
	velocity = input * walk_speed
	_maybe_disembark()


func _on_ship_walkable(local_pos: Vector2) -> bool:
	if Geometry2D.is_point_in_polygon(local_pos, _DECK_POLYGON):
		return true
	return _is_in_bridge_polygon(local_pos)


func _walk_ashore(input: Vector2, delta: float) -> void:
	# In world space (not Ship-parented). No CharacterBody collision against
	# the ship's deck; we move manually and block by terrain.
	var step: Vector2 = input * land_walk_speed * delta
	if step == Vector2.ZERO:
		# Still check if we're stepping back onto the bridge to re-board.
		_maybe_reembark()
		return
	# If the player somehow landed on an unwalkable tile (e.g. disembarked
	# just before the sand starts), let them move freely until they escape.
	var stuck: bool = not _is_walkable(global_position)
	# Per-axis check so we slide along blocked edges.
	var next_x: Vector2 = global_position + Vector2(step.x, 0)
	if stuck or _is_walkable(next_x):
		global_position.x = next_x.x
	var next_y: Vector2 = global_position + Vector2(0, step.y)
	if stuck or _is_walkable(next_y):
		global_position.y = next_y.y
	_maybe_reembark()


func _is_walkable(world_pos: Vector2) -> bool:
	if _world_map == null:
		return true
	var t: int = _world_map.get_terrain_at(world_pos)
	# Water is impassable on foot; everything else is fine.
	return t != WorldMap.Terrain.DEEP_WATER \
		and t != WorldMap.Terrain.SHALLOW_WATER \
		and t != WorldMap.Terrain.REEF_WATER \
		and t != WorldMap.Terrain.UNKNOWN


# --- Bridge crossing ---

func _maybe_disembark() -> void:
	# On-ship → ashore: if the player is on the bridge polygon AND the
	# bridge is LOCKED AND near the outer tip, re-parent.
	# Threshold is 90% of bridge length — physically right next to the
	# sand. The old midpoint threshold was wrong: it transitioned the
	# player to ashore mode while they were still over water, where
	# _is_walkable returns false in every direction → permanently stuck.
	if _bridge == null or _ship == null:
		return
	if not _bridge_walkable():
		return
	var local_pos: Vector2 = position  # local to Ship
	if not _is_in_bridge_polygon(local_pos):
		return
	if "_length" in _bridge and "bridge_inner_y" in _bridge:
		var outer_y: float = _bridge.bridge_inner_y + _bridge._length * 0.9
		if local_pos.y > outer_y:
			_reparent_to_main()


func _maybe_reembark() -> void:
	# Ashore → on-ship: convert global to ship-local; if within the
	# bridge polygon's inner half, re-parent back to ship.
	if _bridge == null or _ship == null:
		return
	if not _bridge_walkable():
		return
	var local_pos: Vector2 = _ship.to_local(global_position)
	if not _is_in_bridge_polygon(local_pos):
		return
	if "_length" in _bridge and "bridge_inner_y" in _bridge:
		var midpoint_y: float = _bridge.bridge_inner_y + _bridge._length * 0.5
		if local_pos.y < midpoint_y:
			_reparent_to_ship()


func _bridge_walkable() -> bool:
	if _bridge == null or not "state" in _bridge:
		return false
	# Only crossable when LOCKED on sand. OPEN bridges hang over water —
	# stepping past midpoint would strand the player on a non-walkable tile.
	return _bridge.state == _bridge.State.LOCKED


func _is_in_bridge_polygon(local_pos: Vector2) -> bool:
	if _bridge == null or not _bridge.has_method("get_local_polygon"):
		return false
	var poly: PackedVector2Array = _bridge.get_local_polygon()
	if poly.is_empty():
		return false
	return Geometry2D.is_point_in_polygon(local_pos, poly)


func _reparent_to_main() -> void:
	var gp: Vector2 = global_position
	var main: Node = get_node_or_null("/root/Main")
	if main == null:
		return
	get_parent().remove_child(self)
	main.add_child(self)
	global_position = gp
	is_ashore = true
	# Re-resolve onready refs in case anything was relative.
	# (They were all absolute paths already, so nothing to do.)


func _reparent_to_ship() -> void:
	var gp: Vector2 = global_position
	if _ship == null:
		return
	get_parent().remove_child(self)
	_ship.add_child(self)
	global_position = gp
	is_ashore = false
	# Reset dig state on re-board so progress doesn't persist on-ship.
	dig_progress = 0.0
	dig_active = false
	_dig_target_index = -1


# --- On-land dig ---

func _update_dig(delta: float) -> void:
	if _world_map == null or not _world_map.has_treasure():
		dig_active = false
		return

	var holding: bool = Input.is_action_pressed(input_prefix + "_tack")
	var on_sand: bool = _world_map.get_terrain_at(global_position) == WorldMap.Terrain.SAND

	if not holding or not on_sand:
		dig_active = false
		return

	# Find the nearest uncollected treasure within dig_distance.
	var best_idx: int = -1
	var best_dist: float = dig_distance
	for i in range(_world_map.treasure_positions.size()):
		if _world_map.is_treasure_collected(i):
			continue
		var d: float = global_position.distance_to(_world_map.treasure_positions[i])
		if d < best_dist:
			best_dist = d
			best_idx = i

	if best_idx == -1:
		dig_active = false
		return

	# Reset progress if we switched to a different treasure.
	if best_idx != _dig_target_index:
		dig_progress = 0.0
		_dig_target_index = best_idx

	dig_active = true
	dig_progress = clampf(dig_progress + delta / dig_duration, 0.0, 1.0)
	if dig_progress >= 1.0:
		_world_map.mark_treasure_collected(_dig_target_index, global_position)
		_dig_target_index = -1
		dig_progress = 0.0
		dig_active = false
		treasure_collected.emit(self)


# --- Drawing ---

func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if not is_ashore:
		return
	# Zone circle shows only while actively digging.
	if dig_active:
		_draw_zone()
	if dig_progress > 0.0 or dig_active:
		_draw_bar()


func _draw_zone() -> void:
	var inner_r: float = dig_distance * zone_fade_start
	var transparent: Color = Color(zone_fill_color.r, zone_fill_color.g, zone_fill_color.b, 0.0)
	# Solid disk.
	var disk: PackedVector2Array = PackedVector2Array()
	disk.append(Vector2.ZERO)
	for i in range(zone_segments + 1):
		var a: float = TAU * float(i) / float(zone_segments)
		disk.append(Vector2(cos(a), sin(a)) * inner_r)
	draw_colored_polygon(disk, zone_fill_color)
	# Fade ring.
	for i in range(zone_segments):
		var a0: float = TAU * float(i) / float(zone_segments)
		var a1: float = TAU * float(i + 1) / float(zone_segments)
		var d0: Vector2 = Vector2(cos(a0), sin(a0))
		var d1: Vector2 = Vector2(cos(a1), sin(a1))
		var quad: PackedVector2Array = PackedVector2Array([
			d0 * inner_r, d1 * inner_r,
			d1 * dig_distance, d0 * dig_distance,
		])
		var cols: PackedColorArray = PackedColorArray([
			zone_fill_color, zone_fill_color, transparent, transparent,
		])
		draw_polygon(quad, cols)


func _draw_bar() -> void:
	var origin: Vector2 = Vector2(-bar_width * 0.5, bar_y_offset)
	draw_rect(Rect2(origin, Vector2(bar_width, bar_height)), bar_bg_color, true)
	var fill_w: float = bar_width * clampf(dig_progress, 0.0, 1.0)
	if fill_w > 0.0:
		var c: Color = bar_active_color if dig_active else bar_paused_color
		draw_rect(Rect2(origin, Vector2(fill_w, bar_height)), c, true)
