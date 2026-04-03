## Floating damage number that rises and fades out.
extends Node2D

var value := 0.0
var color := Color.RED


func _ready() -> void:
	var label := Label.new()
	label.text = str(int(value))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 2)
	label.position = Vector2(-30, -20)
	add_child(label)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "position:y", position.y - 50, 0.8).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate:a", 0.0, 0.8).set_delay(0.3)
	tween.chain().tween_callback(queue_free)


static func spawn(parent: Node, pos: Vector2, dmg: float, dmg_type: String) -> void:
	var DmgNumScript: GDScript = preload("res://scripts/utils/damage_number.gd")
	var num := Node2D.new()
	num.set_script(DmgNumScript)
	num.position = pos + Vector2(randf_range(-15, 15), randf_range(-10, 10))
	num.value = dmg
	match dmg_type:
		"ballistic": num.color = Color(1.0, 0.6, 0.2)
		"energy": num.color = Color(0.3, 0.7, 1.0)
		"missile": num.color = Color(1.0, 0.3, 0.3)
		"shield": num.color = Color(0.3, 0.5, 1.0)
		"heal": num.color = Color(0.3, 1.0, 0.4)
		_: num.color = Color.WHITE
	parent.add_child(num)
