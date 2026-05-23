extends Node2D
class_name WorldMap
# PNG-based world loader (per PIRATE_GAME_DESIGN.md §12).
#
# The world is a hand-painted PNG where each pixel is one tile. The pixel
# COLOR (exact-match RGB) maps to a terrain type via the palette below —
# the single source of truth. After loading, the loader:
#   - displays the PNG as a Sprite2D scaled by `tile_size` (nearest-neighbor,
#     so each PNG pixel becomes a crisp tile_size square in world space).
#   - builds a 2D `_terrain_grid` for runtime queries (`get_terrain_at`).
#   - sets the ship's Camera2D limits to the world bounds.
#   - re-spawns the ship at the world center.
#
# Authoring rules (§12): PNG only, NO antialiasing, pencil tool. Pick the
# exact hex values below — fuzzy/blurred colors will be flagged as UNKNOWN.

# --- Palette (one source of truth — never duplicate these hex codes) ---

const PALETTE_DEEP_WATER: Color = Color("#1a4a72")
const PALETTE_SHALLOW_WATER: Color = Color("#4d9bc7")
const PALETTE_REEF_WATER: Color = Color("#7a5a92")
const PALETTE_SAND: Color = Color("#e8d49a")
const PALETTE_GRASS: Color = Color("#6ba848")
const PALETTE_FOREST: Color = Color("#2a5a30")
const PALETTE_ROCK: Color = Color("#808080")     # solid gray — damages hull on contact
# Special markers — render as a normal terrain but signal something to the loader.
const PALETTE_SPAWN: Color = Color("#ff0000")       # bright red: ship spawn point
const PALETTE_TREASURE: Color = Color("#ff00ff")    # bright magenta: buried-treasure tile
const PALETTE_WHIRLPOOL: Color = Color("#00e5ff")   # bright cyan: whirlpool center

enum Terrain { DEEP_WATER, SHALLOW_WATER, REEF_WATER, SAND, GRASS, FOREST, ROCK, UNKNOWN }


# Color → terrain enum lookup. Built at _ready() so we can use 24-bit RGB
# integer keys for exact-match comparison (avoids any float fuzziness).
var _color_to_terrain: Dictionary = {}

# --- Tunables ---ddddddddddddd

@export var png_path: String = "res://assets/maps/world_01.png"

# Treasure-map fragment for the Cabin station to display. Hand-painted by
# the designer — any palette colors + brown stains + a hand-drawn X. The
# X is purely visual; the precise treasure tile is the magenta pixel in
# the world PNG above.
@export var treasure_map_path: String = "res://assets/treasure_maps/fragment_01.png"

# World pixels per PNG pixel. At ship_length = 150 px, tile_size = 32 means
# the ship spans ~5 tiles — channels of 2–3 tiles feel like a real squeeze.
@export var tile_size: float = 32.0

# If true, the loader will re-spawn the Ship at the world center on load
# and clamp the Camera2D limits to world bounds.
@export var position_ship_on_load: bool = true
@export var clamp_camera_on_load: bool = true

# --- Runtime state ---

var _terrain_grid: Array = []  # _terrain_grid[y][x] -> Terrain enum
var _grid_width: int = 0
var _grid_height: int = 0
var _bounds: Rect2 = Rect2()
var _sprite: Sprite2D = null

# Spawn marker (red pixel) position, if any was painted.
var _spawn_world_pos: Vector2 = Vector2.ZERO
var _spawn_found: bool = false

# Treasure markers (magenta pixels). All positions collected; multiple allowed.
# M7.0: world_map tracks collection state and found-mark positions for the
# cabin map overlay.
var treasure_positions: Array[Vector2] = []
var found_mark_positions: Array[Vector2] = []   # world-space dig positions
var _treasures_collected: Array[bool] = []

# Whirlpool marker (cyan pixel) positions. WorldMap spawns a Whirlpool node
# at each recorded position after loading.
var whirlpool_positions: Array[Vector2] = []

# Treasure-map fragment texture (loaded from `treasure_map_path`). Read by
# hud_treasure_map.gd. Null if the file is missing or fails to load.
var _treasure_map_texture: Texture2D = null


func _ready() -> void:
	_color_to_terrain = {
		_color_key(PALETTE_DEEP_WATER): Terrain.DEEP_WATER,
		_color_key(PALETTE_SHALLOW_WATER): Terrain.SHALLOW_WATER,
		_color_key(PALETTE_REEF_WATER): Terrain.REEF_WATER,
		_color_key(PALETTE_SAND): Terrain.SAND,
		_color_key(PALETTE_GRASS): Terrain.GRASS,
		_color_key(PALETTE_FOREST): Terrain.FOREST,
		_color_key(PALETTE_ROCK): Terrain.ROCK,
	}
	_load_world()
	_load_treasure_map()
	if position_ship_on_load:
		_position_ship_at_spawn()
	if clamp_camera_on_load:
		_set_camera_limits()
	# Defer so all scene _ready() calls finish before we add dynamic nodes.
	_spawn_whirlpools.call_deferred()


# --- Public query API ---

func get_terrain_at(world_pos: Vector2) -> int:
	# Outside the painted world → treat as deep water (sailable void).
	if _terrain_grid.is_empty():
		return Terrain.DEEP_WATER
	var tx: int = int(world_pos.x / tile_size)
	var ty: int = int(world_pos.y / tile_size)
	if tx < 0 or tx >= _grid_width or ty < 0 or ty >= _grid_height:
		return Terrain.DEEP_WATER
	return _terrain_grid[ty][tx]


func get_world_bounds() -> Rect2:
	return _bounds


func has_treasure() -> bool:
	return treasure_positions.size() > 0


func get_treasure_positions() -> Array[Vector2]:
	return treasure_positions


func get_treasures_total() -> int:
	return treasure_positions.size()


func get_treasures_collected_count() -> int:
	var n: int = 0
	for c in _treasures_collected:
		if c:
			n += 1
	return n


func is_treasure_collected(idx: int) -> bool:
	if idx < 0 or idx >= _treasures_collected.size():
		return true
	return _treasures_collected[idx]


# Called by player.gd on dig completion. Records the digger's world position
# as a found mark (rendered on the cabin world-map view).
func mark_treasure_collected(idx: int, digger_world_pos: Vector2) -> void:
	if idx < 0 or idx >= _treasures_collected.size():
		return
	if _treasures_collected[idx]:
		return  # already collected — ignore duplicate calls
	_treasures_collected[idx] = true
	found_mark_positions.append(digger_world_pos)


# Treasure-map fragment texture for the Cabin HUD. Null if no fragment
# PNG was loaded — caller should render a "NO MAP" placeholder.
func get_treasure_map_texture() -> Texture2D:
	return _treasure_map_texture


# Rendered world texture (with marker pixels patched to their terrain
# colors). Used by the Cabin HUD's world-map view. Null until _ready().
func get_world_map_texture() -> Texture2D:
	if _sprite == null:
		return null
	return _sprite.texture


# --- Internal ---

func _load_world() -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	var path: String = gs.selected_map_path if gs != null else png_path
	if not ResourceLoader.exists(path):
		var msg: String = "[WorldMap] PNG not found at %s — paint one in your image editor and drop it there. Game will run with an empty world." % path
		push_warning(msg)
		print(msg)
		return

	var texture: Texture2D = load(path) as Texture2D
	if texture == null:
		push_error("Failed to load world PNG as Texture2D: %s" % path)
		return

	var image: Image = texture.get_image()
	if image == null:
		push_error("Texture2D has no image data: %s" % path)
		return

	# Force a known format so byte indexing is consistent.
	if image.get_format() != Image.FORMAT_RGBA8:
		image.convert(Image.FORMAT_RGBA8)

	_grid_width = image.get_width()
	_grid_height = image.get_height()
	_bounds = Rect2(0, 0, _grid_width * tile_size, _grid_height * tile_size)

	# Render image: a copy of the source with marker pixels patched to a
	# normal terrain color, so the metadata dots don't show in-game.
	var render_image: Image = image.duplicate() as Image
	var spawn_key: int = _color_key(PALETTE_SPAWN)
	var treasure_key: int = _color_key(PALETTE_TREASURE)
	var whirlpool_key: int = _color_key(PALETTE_WHIRLPOOL)
	whirlpool_positions.clear()

	# Build the terrain grid. Walk raw bytes to dodge any sRGB / linear
	# conversion the engine might apply via Color floats.
	var data: PackedByteArray = image.get_data()
	_terrain_grid = []
	var unknown_count: int = 0
	_spawn_found = false
	treasure_positions.clear()
	found_mark_positions.clear()
	for y in range(_grid_height):
		var row: Array = []
		for x in range(_grid_width):
			var i: int = (y * _grid_width + x) * 4
			var key: int = data[i] * 65536 + data[i + 1] * 256 + data[i + 2]
			var terrain: int

			if key == spawn_key:
				# Spawn marker: record position (first one wins), patch the
				# render image so the player never sees the red dot.
				if not _spawn_found:
					_spawn_world_pos = Vector2((x + 0.5) * tile_size, (y + 0.5) * tile_size)
					_spawn_found = true
				render_image.set_pixel(x, y, PALETTE_DEEP_WATER)
				terrain = Terrain.DEEP_WATER
			elif key == treasure_key:
				# Treasure marker: collect ALL magenta pixels (M7.0 multi-X).
				# Render as sand so the dot disappears in-game.
				treasure_positions.append(Vector2((x + 0.5) * tile_size, (y + 0.5) * tile_size))
				render_image.set_pixel(x, y, PALETTE_SAND)
				terrain = Terrain.SAND
			elif key == whirlpool_key:
				# Whirlpool marker: record center position (multiple allowed),
				# render as shallow water so the cyan dot disappears in-game.
				whirlpool_positions.append(Vector2((x + 0.5) * tile_size, (y + 0.5) * tile_size))
				render_image.set_pixel(x, y, PALETTE_SHALLOW_WATER)
				terrain = Terrain.SHALLOW_WATER
			else:
				terrain = _color_to_terrain.get(key, Terrain.UNKNOWN)
				if terrain == Terrain.UNKNOWN:
					unknown_count += 1
			row.append(terrain)
		_terrain_grid.append(row)

	# Build the per-treasure collected state (all false on fresh load).
	_treasures_collected.resize(treasure_positions.size())
	_treasures_collected.fill(false)

	if unknown_count > 0:
		push_warning(
			"World PNG has %d pixels with colors that don't match any palette entry. " % unknown_count
			+ "Check for antialiasing or stray brush colors — use the pencil tool and the exact hex values from PIRATE_GAME_DESIGN.md §12."
		)

	# Use the patched image (spawn markers hidden) for rendering.
	var render_texture: ImageTexture = ImageTexture.create_from_image(render_image)
	_create_sprite(render_texture)
	print("WorldMap loaded: %d × %d tiles, %d × %d world pixels" % [_grid_width, _grid_height, int(_bounds.size.x), int(_bounds.size.y)])
	if _spawn_found:
		print("  Spawn marker found at %s" % _spawn_world_pos)
	else:
		print("  No spawn marker — ship will spawn at world center.")
	if treasure_positions.size() > 0:
		print("  Treasure markers found: %d" % treasure_positions.size())
	else:
		print("[WorldMap] No treasure markers (#ff00ff) in world PNG — dig will stay inactive.")
	print("  Whirlpool markers found: %d" % whirlpool_positions.size())


func _load_treasure_map() -> void:
	_treasure_map_texture = null
	if not ResourceLoader.exists(treasure_map_path):
		push_warning("[WorldMap] No treasure map fragment at %s — cabin will show NO MAP." % treasure_map_path)
		print("[WorldMap] No treasure map fragment at %s — cabin will show NO MAP." % treasure_map_path)
		return
	var tex: Texture2D = load(treasure_map_path) as Texture2D
	if tex == null:
		push_error("Failed to load treasure map as Texture2D: %s" % treasure_map_path)
		return
	_treasure_map_texture = tex
	print("Treasure map fragment loaded: %d × %d px" % [tex.get_width(), tex.get_height()])


func _create_sprite(texture: Texture2D) -> void:
	if _sprite != null:
		_sprite.queue_free()
	_sprite = Sprite2D.new()
	_sprite.texture = texture
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST  # crisp pixels, no blur
	_sprite.centered = false
	_sprite.position = Vector2.ZERO
	_sprite.scale = Vector2.ONE * tile_size
	add_child(_sprite)


func _position_ship_at_spawn() -> void:
	if _bounds.size == Vector2.ZERO:
		return
	var ship: Node = get_node_or_null("/root/Main/Ship")
	if ship == null:
		return
	ship.position = _spawn_world_pos if _spawn_found else _bounds.size * 0.5


func _set_camera_limits() -> void:
	if _bounds.size == Vector2.ZERO:
		return
	# M5.5: camera moved out of Ship into Main as a top-level framing camera.
	var camera: Camera2D = get_node_or_null("/root/Main/Camera") as Camera2D
	if camera == null:
		return
	camera.limit_left = int(_bounds.position.x)
	camera.limit_top = int(_bounds.position.y)
	camera.limit_right = int(_bounds.position.x + _bounds.size.x)
	camera.limit_bottom = int(_bounds.position.y + _bounds.size.y)


const _WHIRLPOOL_SCENE: PackedScene = preload("res://whirlpool.tscn")

func _spawn_whirlpools() -> void:
	if whirlpool_positions.is_empty():
		return
	var parent: Node = get_parent()
	for wp_pos in whirlpool_positions:
		var wp: Node2D = _WHIRLPOOL_SCENE.instantiate()
		wp.position = wp_pos
		parent.add_child(wp)
	print("[WorldMap] Spawned %d whirlpool(s)." % whirlpool_positions.size())


func _color_key(c: Color) -> int:
	return c.r8 * 65536 + c.g8 * 256 + c.b8
