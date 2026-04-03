## Save/Load slot selection UI. Used from main menu and stations.
extends Control

signal slot_selected(slot: int, action: String)

var _mode := "load"  # "save" or "load"
var _container: VBoxContainer


func _ready() -> void:
	_build_ui()


func setup(mode: String) -> void:
	_mode = mode
	_refresh_slots()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.85)
	bg.set_anchors_preset(PRESET_FULL_RECT)
	add_child(bg)

	var center := VBoxContainer.new()
	center.set_anchors_preset(PRESET_CENTER)
	center.grow_horizontal = GROW_DIRECTION_BOTH
	center.grow_vertical = GROW_DIRECTION_BOTH
	center.custom_minimum_size = Vector2(600, 500)
	center.add_theme_constant_override("separation", 12)
	add_child(center)

	var title := Label.new()
	title.text = "GUARDAR PARTIDA" if _mode == "save" else "CARGAR PARTIDA"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	center.add_child(title)
	center.add_child(HSeparator.new())

	_container = VBoxContainer.new()
	_container.add_theme_constant_override("separation", 8)
	center.add_child(_container)

	_refresh_slots()

	var btn_back := Button.new()
	btn_back.text = "VOLVER"
	btn_back.custom_minimum_size = Vector2(200, 40)
	btn_back.pressed.connect(func(): visible = false)
	center.add_child(btn_back)


func _refresh_slots() -> void:
	if not _container:
		return
	for child in _container.get_children():
		child.queue_free()

	for slot in 5:
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 16)

		var info: Dictionary = GameManager.get_save_info(slot)
		var has_save: bool = not info.is_empty()

		var slot_label := Label.new()
		slot_label.custom_minimum_size = Vector2(80, 0)
		slot_label.text = "Slot %d" % (slot + 1)
		hbox.add_child(slot_label)

		var details := Label.new()
		details.custom_minimum_size = Vector2(300, 0)
		if has_save:
			details.text = "Sistema: %s | Tiempo: %dh" % [
				info.get("system", "???"), info.get("time", 0)
			]
		else:
			details.text = "- Vacío -"
			details.add_theme_color_override("font_color", Color(0.4, 0.4, 0.5))
		hbox.add_child(details)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(120, 35)
		var _slot := slot
		if _mode == "save":
			btn.text = "Guardar"
			btn.pressed.connect(func():
				GameManager.save_game(_slot)
				AudioManager.play_sfx("res://assets/kenney_digital-audio/Audio/powerUp7.ogg")
				EventBus.notification_requested.emit("Partida guardada en Slot %d" % (_slot + 1), "success")
				_refresh_slots()
			)
		else:
			btn.text = "Cargar"
			btn.disabled = not has_save
			btn.pressed.connect(func():
				if GameManager.load_game(_slot):
					AudioManager.play_sfx("res://assets/kenney_digital-audio/Audio/pepSound1.ogg")
					SceneManager.change_scene("res://scenes/galaxy_map/galaxy_map.tscn")
			)
		hbox.add_child(btn)

		if has_save and _mode == "save":
			var btn_del := Button.new()
			btn_del.text = "Borrar"
			btn_del.custom_minimum_size = Vector2(80, 35)
			btn_del.pressed.connect(func():
				GameManager.delete_save(_slot)
				_refresh_slots()
			)
			hbox.add_child(btn_del)

		_container.add_child(hbox)
