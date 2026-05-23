extends Node2D
# Diegetic hull damage visualization. Attached to HullVisual in ship.tscn.
# Modulates HullVisual (and its Hull + Bow children) and rotates it for a
# port list. At critical HP adds a sine-wave twitch on top.
#
# Tiers (by hp ratio):
#   [0.66 – 1.0]  full     — no change
#   [0.33 – 0.66] wounded  — mild desaturation
#   [0.15 – 0.33] heavy    — stronger desaturation + port list
#   [0.00 – 0.15] critical — near-grey + heavy list + sine twitch

# --- Tunables ---

@export var tint_wounded: Color  = Color(0.82, 0.72, 0.62, 1.0)
@export var tint_heavy: Color    = Color(0.65, 0.57, 0.50, 1.0)
@export var tint_critical: Color = Color(0.50, 0.44, 0.40, 1.0)

# Port-list angle (degrees) at heavy and critical tiers.
@export var list_heavy_deg: float    = 6.0
@export var list_critical_deg: float = 12.0

# Sine twitch applied on top of the list at critical HP.
@export var twitch_amplitude_deg: float = 4.0   # peak extra rotation
@export var twitch_frequency: float     = 3.0   # oscillations per second

var _ship: Node = null
var _time: float = 0.0


func _ready() -> void:
	_ship = get_parent()  # HullVisual's parent is Ship


func _process(delta: float) -> void:
	_time += delta
	if _ship == null:
		return

	var max_hp: float = _ship.get("max_hull_hp")
	var hp: float     = _ship.get("hull_hp")
	if max_hp == null or max_hp <= 0.0:
		return
	var ratio: float = clampf(hp / max_hp, 0.0, 1.0)

	var tint: Color
	var list_deg: float
	var twitch_deg: float = 0.0

	if ratio > 0.66:
		tint     = Color.WHITE
		list_deg = 0.0
	elif ratio > 0.33:
		tint     = tint_wounded
		list_deg = 0.0
	elif ratio > 0.15:
		tint     = tint_heavy
		list_deg = list_heavy_deg
	else:
		tint      = tint_critical
		list_deg  = list_critical_deg
		twitch_deg = sin(_time * twitch_frequency * TAU) * twitch_amplitude_deg

	modulate = tint
	# Negative = list to port (counter-clockwise in Godot's Y-down space).
	rotation = deg_to_rad(-list_deg + twitch_deg)
