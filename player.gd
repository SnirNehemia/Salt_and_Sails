extends CharacterBody2D
# Player marker. Same scene is used for P1 and P2 — they differ only by
# `input_prefix` ("p1" / "p2") and `marker_color`. Walks around the ship deck;
# collision with the deck perimeter (a StaticBody2D in Ship.tscn) keeps the
# player aboard. Player is a child of Ship, so the ship's motion carries them.

# --- Tunables ---

# Which input action set this player reads. Set to "p1" or "p2".
@export var input_prefix: String = "p1"

# How fast the player walks across the deck (pixels/sec).
@export var walk_speed: float = 140.0

# Color of the marker circle.
@export var marker_color: Color = Color(0.9, 0.3, 0.3, 1.0)

# --- ---

@onready var _visual: Polygon2D = $Visual


func _ready() -> void:
	_visual.color = marker_color


func _physics_process(_delta: float) -> void:
	# Read input in screen-cardinal directions. We deliberately do NOT rotate
	# the input by the ship's heading: the camera stays unrotated, so pressing
	# "up" always feels like "up on screen", regardless of where the ship is
	# pointing. If the ship is sailing east, W still walks the player toward
	# the screen-top (which happens to be port-side of the ship at that moment).
	var input: Vector2 = Vector2(
		Input.get_axis(input_prefix + "_left", input_prefix + "_right"),
		Input.get_axis(input_prefix + "_up", input_prefix + "_down")
	)
	if input.length() > 1.0:
		input = input.normalized()

	velocity = input * walk_speed
	move_and_slide()
