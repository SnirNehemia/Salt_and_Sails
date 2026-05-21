extends Control
# Victory overlay: shown when DigStation.treasure_collected fires. Pauses
# the scene tree (so the ship freezes) and reloads main.tscn on any key.
# This node runs while paused so we can keep listening for input.
#
# Slotted into the existing HUD CanvasLayer — no need for its own layer.

@export var bg_color: Color = Color(0, 0, 0, 0.75)
@export var title_text: String = "TREASURE FOUND"
@export var subtitle_text: String = "Press any key to sail again"
@export var title_color: Color = Color(1, 0.95, 0.7, 1)
@export var subtitle_color: Color = Color(0.85, 0.85, 0.85, 1)
@export var title_size: int = 72
@export var subtitle_size: int = 24
@export var fade_seconds: float = 0.4

# Short input lockout so the dig key-press that triggered the final
# frame doesn't immediately restart the scene.
@export var input_lockout_seconds: float = 0.5

var _shown: bool = false
var _alpha: float = 0.0
var _lockout: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	# M5.5: dig moved off the ship. Both players can dig on land; either
	# emitting `treasure_collected` triggers victory.
	for player_name in ["P1", "P2"]:
		var p: Node = get_node_or_null("/root/Main/Ship/" + player_name)
		if p != null and p.has_signal("treasure_collected"):
			p.treasure_collected.connect(_on_treasure_collected)


func _on_treasure_collected(_player: Node = null) -> void:
	if _shown:
		return
	_shown = true
	_lockout = input_lockout_seconds
	visible = true
	get_tree().paused = true


func _process(delta: float) -> void:
	if not _shown:
		return
	if _lockout > 0.0:
		_lockout -= delta
	_alpha = move_toward(_alpha, 1.0, delta / maxf(fade_seconds, 0.0001))
	queue_redraw()


func _draw() -> void:
	if not _shown:
		return
	var vp: Vector2 = size
	# Background.
	var bg: Color = bg_color
	bg.a *= _alpha
	draw_rect(Rect2(Vector2.ZERO, vp), bg, true)

	# Title (centered).
	var font: Font = ThemeDB.fallback_font
	var t_size: Vector2 = font.get_string_size(title_text, HORIZONTAL_ALIGNMENT_CENTER, -1.0, title_size)
	var t_pos: Vector2 = Vector2((vp.x - t_size.x) * 0.5, vp.y * 0.5 - 10.0)
	var tc: Color = title_color
	tc.a *= _alpha
	draw_string(font, t_pos, title_text, HORIZONTAL_ALIGNMENT_CENTER, -1.0, title_size, tc)

	# Subtitle.
	var s_size: Vector2 = font.get_string_size(subtitle_text, HORIZONTAL_ALIGNMENT_CENTER, -1.0, subtitle_size)
	var s_pos: Vector2 = Vector2((vp.x - s_size.x) * 0.5, vp.y * 0.5 + 40.0 + s_size.y)
	var sc: Color = subtitle_color
	sc.a *= _alpha
	draw_string(font, s_pos, subtitle_text, HORIZONTAL_ALIGNMENT_CENTER, -1.0, subtitle_size, sc)


func _unhandled_input(event: InputEvent) -> void:
	if not _shown or _lockout > 0.0:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		get_tree().paused = false
		get_tree().reload_current_scene()
