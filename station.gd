extends Area2D
# Base class for ship stations (wheel, sails, dig, etc.).
# Handles: player detection, claim/release on interact press, visual feedback.
# Subclasses override `_handle_occupied_input()` to define their behavior and
# expose state (e.g. wheel.steering, sails.sail_level) for the ship to read.

# --- Tunables ---

# Visual color when no player is using the station.
@export var unoccupied_color: Color = Color(0.35, 0.35, 0.35, 1.0)

# Visual color when a player is using the station.
@export var occupied_color: Color = Color(0.95, 0.95, 0.95, 1.0)

# --- State ---

# The Player currently using this station, or null. Subclasses read this.
var occupant: Node = null

# Players currently overlapping the station's area. Used to claim on interact.
var _overlapping_players: Array = []

@onready var _visual: Polygon2D = $Visual


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_refresh_visual()


func _on_body_entered(body: Node) -> void:
	# Only Players have input_prefix; the deck walls don't, so they're ignored.
	if "input_prefix" in body:
		_overlapping_players.append(body)


func _on_body_exited(body: Node) -> void:
	_overlapping_players.erase(body)


func _physics_process(delta: float) -> void:
	if occupant == null:
		# Look for an overlapping player whose interact is pressed this frame.
		for player in _overlapping_players:
			if Input.is_action_just_pressed(player.input_prefix + "_interact"):
				_claim(player)
				return
	else:
		# Occupied: interact press releases. Otherwise pass input to subclass.
		if Input.is_action_just_pressed(occupant.input_prefix + "_interact"):
			_release()
			return
		_handle_occupied_input(occupant, delta)


func _claim(player: Node) -> void:
	occupant = player
	player.set_occupied(self)
	_refresh_visual()


func _release() -> void:
	if occupant != null:
		occupant.set_occupied(null)
		occupant = null
	_refresh_visual()


# --- Override points for subclasses ---

# Called each physics frame while occupied. Read occupant's input and update
# this station's exposed state (e.g. steering value, sail level).
func _handle_occupied_input(_player: Node, _delta: float) -> void:
	pass


# --- ---

func _refresh_visual() -> void:
	if _visual:
		_visual.color = occupied_color if occupant != null else unoccupied_color
