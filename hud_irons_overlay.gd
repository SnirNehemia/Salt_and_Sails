extends Control
# Screen-space feedback overlays (two independent layers):
#
#  1. Irons tint  — soft uniform red wash during COUNTDOWN / RHYTHM / FAILED.
#  2. Damage vignette — solid red strips along screen edges on each hull hit.
#     Width and opacity scale with damage taken; continuous reef drain keeps
#     the strips visible for as long as the ship is taking damage.

# --- Irons tint ---
@export var irons_color: Color = Color(0.85, 0.15, 0.15, 0.10)
@export var irons_fade_rate: float = 6.0

# --- Damage vignette ---
@export var vignette_color: Color           = Color(0.90, 0.08, 0.08, 1.0)
@export var vignette_max_alpha: float       = 0.55   # peak opacity at full intensity
@export var vignette_max_extent_frac: float = 0.18   # max strip width as fraction of shorter screen dim
@export var vignette_damage_scale: float    = 4.0    # damage/max_hp → intensity (clamped 0–1)
@export var vignette_min_intensity: float   = 0.30   # floor for any damage event (keeps reef visible)
@export var vignette_fade_rate: float       = 0.8    # intensity units lost per second

# --- Runtime ---

var _ship: Ship = null
var _irons_alpha: float = 0.0
var _vignette: float = 0.0
var _prev_hp: float = -1.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ship = get_node_or_null("/root/Main/Ship") as Ship
	if _ship != null:
		_prev_hp = _ship.hull_hp
		if _ship.has_signal("hull_hp_changed"):
			_ship.hull_hp_changed.connect(_on_hp_changed)


func _on_hp_changed(hp: float, max_hp: float) -> void:
	if _prev_hp >= 0.0 and hp < _prev_hp and max_hp > 0.0:
		var damage: float = _prev_hp - hp
		var intensity: float = clampf(damage / max_hp * vignette_damage_scale, vignette_min_intensity, 1.0)
		_vignette = maxf(_vignette, intensity)
	_prev_hp = hp


func _process(delta: float) -> void:
	if _ship == null:
		return
	var in_irons: bool = (
		_ship.tack_state == Ship.TackState.COUNTDOWN
		or _ship.tack_state == Ship.TackState.RHYTHM
		or _ship.tack_state == Ship.TackState.FAILED
	)
	var target_alpha: float = 1.0 if in_irons else 0.0
	_irons_alpha = move_toward(_irons_alpha, target_alpha, irons_fade_rate * delta)
	_vignette = move_toward(_vignette, 0.0, vignette_fade_rate * delta)
	queue_redraw()


func _draw() -> void:
	var vp: Vector2 = get_viewport_rect().size

	# Layer 1 — irons tint.
	if _irons_alpha > 0.001:
		var c: Color = irons_color
		c.a *= _irons_alpha
		draw_rect(Rect2(Vector2.ZERO, vp), c, true)

	# Layer 2 — damage vignette: four solid edge strips.
	if _vignette > 0.001:
		var extent: float = _vignette * vignette_max_extent_frac * minf(vp.x, vp.y)
		var c: Color = vignette_color
		c.a = _vignette * vignette_max_alpha
		draw_rect(Rect2(0.0,           0.0,           vp.x,   extent), c, true)  # top
		draw_rect(Rect2(0.0,           vp.y - extent, vp.x,   extent), c, true)  # bottom
		draw_rect(Rect2(0.0,           0.0,           extent, vp.y),   c, true)  # left
		draw_rect(Rect2(vp.x - extent, 0.0,           extent, vp.y),   c, true)  # right
