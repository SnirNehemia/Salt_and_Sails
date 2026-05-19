extends Node2D
# Visual sail indicator (replaces the old "Sails: X%" text).
# Draws a wooden yard (brown horizontal beam) at the top with a white sail
# (light gray fold stripes for shading) unfurling downward as sail_level
# rises. Tack state recolors the sail via pastel tints:
#   NORMAL        → neutral white sail
#   TACK_WARNING  → sail fades from white to pastel YELLOW over the warning
#   TACK_WINDOW   → pastel ORANGE (the moment to press)
#   IRONS_STALLED → pastel RED (failed tack)
#   TACK_GRACE    → pastel GREEN (successful tack)
# Sail height stays at sail_level throughout — only the color changes.
#
# Temporary placeholder. M7's polish pass will replace this with real art.

# --- Tunables ---

# Yard (the wooden beam at the top) dimensions and color.
@export var yard_width: float = 130.0
@export var yard_height: float = 12.0
@export var yard_color: Color = Color(0.42, 0.27, 0.15, 1.0)

# Sail body. Hangs below the yard, width is yard_width - 2*sail_inset.
@export var sail_max_height: float = 95.0
@export var sail_inset: float = 6.0
@export var sail_color: Color = Color(0.96, 0.95, 0.92, 1.0)
@export var sail_shadow_color: Color = Color(0.72, 0.71, 0.68, 1.0)

# Number and width of vertical fold stripes (the gray shading suggesting
# fabric gathers). Drawn evenly across the sail width.
@export var fold_count: int = 3
@export var fold_width: float = 4.0

# Pastel tint colors for the tack states. The sail's base color is
# multiplied by the active tint each frame.
@export var pastel_yellow: Color = Color(1.0, 0.96, 0.55, 1.0)
@export var pastel_orange: Color = Color(1.0, 0.78, 0.5, 1.0)
@export var pastel_red: Color = Color(1.0, 0.6, 0.6, 1.0)
@export var pastel_green: Color = Color(0.65, 0.95, 0.7, 1.0)

# --- ---

var _sails: Node = null
var _ship: Ship = null


func _ready() -> void:
	_sails = get_node_or_null("/root/Main/Ship/Sails")
	_ship = get_node_or_null("/root/Main/Ship") as Ship


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	# Yard — always drawn, never tinted (it's wood, the sail state doesn't
	# change it visually).
	draw_rect(Rect2(0, 0, yard_width, yard_height), yard_color, true)

	if _sails == null or _ship == null:
		return

	var sail_level: float = _sails.sail_level
	var render_height: float = sail_level * sail_max_height

	# Resolve tint from tack state. Sail height stays at sail_level.
	var tint: Color = Color(1, 1, 1, 1)
	if _ship != null:
		match _ship.tack_state:
			Ship.TackState.TACK_WARNING:
				# Gradually paint yellow as countdown progresses.
				tint = Color(1, 1, 1, 1).lerp(pastel_yellow, _ship.get_tack_progress())
			Ship.TackState.TACK_WINDOW:
				tint = pastel_orange
			Ship.TackState.IRONS_STALLED:
				tint = pastel_red
			Ship.TackState.TACK_GRACE:
				tint = pastel_green

	# Don't bother drawing if the sail is fully furled.
	if render_height <= 0.5:
		return

	var sail_x: float = sail_inset
	var sail_w: float = yard_width - 2.0 * sail_inset
	var sail_y: float = yard_height
	var body_color: Color = sail_color * tint
	draw_rect(Rect2(sail_x, sail_y, sail_w, render_height), body_color, true)

	# Vertical fold stripes for shading.
	var fold_color: Color = sail_shadow_color * tint
	for i in range(fold_count):
		var t: float = float(i + 1) / float(fold_count + 1)
		var fx: float = sail_x + (sail_w - fold_width) * t
		draw_rect(Rect2(fx, sail_y, fold_width, render_height), fold_color, true)
