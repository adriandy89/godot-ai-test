## Draws connection lines between star systems on the galaxy map.
extends Control

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	if owner and owner.has_method("_draw_connections"):
		owner._draw_connections()
