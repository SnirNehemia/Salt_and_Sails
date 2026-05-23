extends Node2D
# Top-center hull HP bar. Draws in local space — the node is positioned at
# the horizontal center of the screen in main.tscn. Follows the same
# queue_redraw()-every-frame pattern as hud_sails.gd.

@export var bar_width: float = 300.0
@export var bar_height: float = 18.0

@export var bg_color: Color = Color(0.12, 0.12, 0.12, 0.8)
@export var full_color: Color = Color(0.2, 0.85, 0.3, 1.0)
@export var low_color: Color = Color(0.9, 0.2, 0.2, 1.0)
# Ratio below which the bar switches from green to red.
@export var low_threshold: float = 0.3

@export var label_size: int = 14

var _hp: float = 100.0
var _max_hp: float = 100.0


func _ready() -> void:
	var ship: Node = get_node_or_null("/root/Main/Ship")
	if ship != null and ship.has_signal("hull_hp_changed"):
		ship.hull_hp_changed.connect(_on_hp_changed)
		_hp = ship.hull_hp
		_max_hp = ship.max_hull_hp


func _on_hp_changed(hp: float, max_hp: float) -> void:
	_hp = hp
	_max_hp = max_hp


func _process(_delta: float) -> void:
	var cabin: Node = get_node_or_null("/root/Main/Ship/Cabin")
	visible = cabin != null and cabin.get("occupant") != null
	if visible:
		queue_redraw()


func _draw() -> void:
	var ratio: float = _hp / _max_hp if _max_hp > 0.0 else 0.0
	# Draw centered on node origin (node sits at screen center-top in main.tscn).
	var bar_x: float = -bar_width * 0.5
	var bar_y: float = 0.0

	# Background track.
	draw_rect(Rect2(bar_x, bar_y, bar_width, bar_height), bg_color, true)

	# Filled portion — green when healthy, red when low.
	var fill_color: Color = low_color if ratio < low_threshold else full_color
	var fill_w: float = bar_width * ratio
	if fill_w > 0.0:
		draw_rect(Rect2(bar_x, bar_y, fill_w, bar_height), fill_color, true)

	# HP text below the bar.
	var font: Font = ThemeDB.fallback_font
	var hp_text: String = "%d / %d" % [int(_hp), int(_max_hp)]
	var t_size: Vector2 = font.get_string_size(hp_text, HORIZONTAL_ALIGNMENT_CENTER, -1.0, label_size)
	var t_pos: Vector2 = Vector2(-t_size.x * 0.5, bar_y + bar_height + 2.0 + t_size.y)
	draw_string(font, t_pos, hp_text, HORIZONTAL_ALIGNMENT_CENTER, -1.0, label_size, Color(1, 1, 1, 0.9))
