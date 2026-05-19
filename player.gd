extends CharacterBody2D
# Player marker. Same scene is used for P1 and P2 — they differ only by
# `input_prefix` ("p1" / "p2") and `marker_color`. Walks around the ship deck;
# collision with the deck perimeter (a StaticBody2D in Ship.tscn) keeps the
# player aboard. Player is a child of Ship, so the ship's motion carries them.
# When occupying a station, the player snaps to it and walking is disabled.

# --- Tunables ---

# Which input action set this player reads. Set to "p1" or "p2".
@export var input_prefix: String = "p1"

# How fast the player walks across the deck (pixels/sec).
@export var walk_speed: float = 140.0

# Color of the marker circle.
@export var marker_color: Color = Color(0.9, 0.3, 0.3, 1.0)

# --- State ---

# The station currently occupied by this player, or null. Set by station.gd.
var occupied_station: Node = null

@onready var _visual: Polygon2D = $Visual
@onready var _collision: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	_visual.color = marker_color


# Called by a station when this player claims or releases it.
func set_occupied(station: Node) -> void:
	occupied_station = station
	if station != null:
		# Snap to station's spot. global_position works whether or not we share
		# a parent with the station (we do — both are children of Ship).
		global_position = station.global_position
		velocity = Vector2.ZERO
		# Disable collision so the other player can walk through us at a station.
		_collision.set_deferred("disabled", true)
	else:
		_collision.set_deferred("disabled", false)


func _physics_process(_delta: float) -> void:
	# While at a station, the station owns this player's input — don't walk.
	if occupied_station != null:
		return

	# Screen-cardinal input — see M2 commit for why we don't rotate by ship heading.
	var input: Vector2 = Vector2(
		Input.get_axis(input_prefix + "_left", input_prefix + "_right"),
		Input.get_axis(input_prefix + "_up", input_prefix + "_down")
	)
	if input.length() > 1.0:
		input = input.normalized()

	velocity = input * walk_speed
	move_and_slide()
