## Displays floating notifications on screen.
extends CanvasLayer

const MAX_NOTIFICATIONS := 5
const NOTIFICATION_DURATION := 3.0
const SLIDE_DISTANCE := 40.0

var _container: VBoxContainer


func _ready() -> void:
	layer = 90
	_container = VBoxContainer.new()
	_container.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_container.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_container.position = Vector2(-320, 80)
	_container.custom_minimum_size = Vector2(300, 0)
	_container.add_theme_constant_override("separation", 8)
	add_child(_container)

	EventBus.notification_requested.connect(_show_notification)
	EventBus.reputation_changed.connect(_on_rep_changed)
	EventBus.player_level_up.connect(_on_level_up)
	EventBus.crew_hired.connect(func(c): _show_notification("Contratado: %s" % c.nombre, "crew"))
	EventBus.enemy_destroyed.connect(func(_d): _show_notification("Enemigo eliminado", "combat"))
	EventBus.mission_accepted.connect(func(m): _show_notification("Misión aceptada: %s" % m.titulo, "mission"))
	EventBus.mission_completed.connect(func(m): _show_notification("Misión completada: %s" % m.titulo, "success"))
	EventBus.system_discovered.connect(func(id: String):
		var sys: StarSystemData = DataManager.get_system(id)
		if sys:
			_show_notification("Sistema descubierto: %s" % sys.nombre, "explore")
	)


func _show_notification(text: String, type := "info") -> void:
	var panel := PanelContainer.new()
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 14)

	match type:
		"loot": lbl.add_theme_color_override("font_color", Color(1, 0.85, 0.3))
		"combat": lbl.add_theme_color_override("font_color", Color(1, 0.4, 0.3))
		"success": lbl.add_theme_color_override("font_color", Color(0.3, 1, 0.4))
		"explore": lbl.add_theme_color_override("font_color", Color(0.4, 0.8, 1))
		"mission": lbl.add_theme_color_override("font_color", Color(0.9, 0.7, 1))
		"crew": lbl.add_theme_color_override("font_color", Color(0.6, 0.9, 0.6))
		"rep": lbl.add_theme_color_override("font_color", Color(0.8, 0.8, 0.4))
		_: lbl.add_theme_color_override("font_color", Color(0.8, 0.8, 0.9))

	panel.add_child(lbl)
	_container.add_child(panel)

	# Animate in
	panel.modulate.a = 0.0
	panel.position.x = SLIDE_DISTANCE
	var tween := create_tween()
	tween.tween_property(panel, "modulate:a", 1.0, 0.3)
	tween.parallel().tween_property(panel, "position:x", 0.0, 0.3).set_ease(Tween.EASE_OUT)
	tween.tween_interval(NOTIFICATION_DURATION)
	tween.tween_property(panel, "modulate:a", 0.0, 0.5)
	tween.tween_callback(panel.queue_free)

	# Remove old if too many
	while _container.get_child_count() > MAX_NOTIFICATIONS:
		var oldest := _container.get_child(0)
		_container.remove_child(oldest)
		oldest.queue_free()


func _on_rep_changed(faction_id: String, new_val: int, delta: int) -> void:
	var faction: FactionData = DataManager.get_faction(faction_id)
	if not faction:
		return
	var sign_str := "+" if delta > 0 else ""
	_show_notification("%s: %s%d (ahora %d)" % [faction.nombre, sign_str, delta, new_val], "rep")


func _on_level_up(level: int) -> void:
	_show_notification("¡Nivel %d alcanzado!" % level, "success")
