extends ColorRect
# Ambient full-screen red tint while the ship is in the irons cone — present
# during COUNTDOWN, RHYTHM, and FAILED, but NOT EXITING (the grace period
# means the ship is coasting through successfully).
#
# Color fades in/out so it isn't jarring. Pure visual cue; no gameplay effect.

@export var irons_color: Color = Color(0.85, 0.15, 0.15, 0.10)
@export var clear_color: Color = Color(0, 0, 0, 0)
@export var fade_rate: float = 6.0  # Per-second blend toward target.

var _ship: Ship = null


func _ready() -> void:
	_ship = get_node_or_null("/root/Main/Ship") as Ship
	color = clear_color
	# Don't intercept input — the overlay is decorative.
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if _ship == null:
		return
	var in_irons: bool = (
		_ship.tack_state == Ship.TackState.COUNTDOWN
		or _ship.tack_state == Ship.TackState.RHYTHM
		or _ship.tack_state == Ship.TackState.FAILED
	)
	var target: Color = irons_color if in_irons else clear_color
	color = color.lerp(target, clampf(fade_rate * delta, 0.0, 1.0))
