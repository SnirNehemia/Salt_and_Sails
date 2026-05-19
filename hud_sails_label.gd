extends Label
# Temporary HUD indicator for the sails. Reads sail_level from the Sails
# station and updates the label text each frame. Replace with proper HUD
# art in M7's polish pass.

var _sails: Node = null


func _ready() -> void:
	_sails = get_node_or_null("../../Ship/Sails")


func _process(_delta: float) -> void:
	if _sails != null:
		text = "Sails: %d%%" % int(_sails.sail_level * 100)
