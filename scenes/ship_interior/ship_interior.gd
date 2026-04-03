## FTL-style ship interior management screen.
## Shows 6 rooms in a grid layout, crew assignment, room damage/repair.
extends Control

# Room definitions: name -> { hp, hp_max, assigned_crew_ids, status_effects, description }
var rooms: Dictionary = {}

# Room names and their grid positions (col, row) in a 3x2 grid
const ROOM_LAYOUT: Dictionary = {
	"bridge": Vector2i(0, 0),
	"engineering": Vector2i(1, 0),
	"weapons": Vector2i(2, 0),
	"medbay": Vector2i(0, 1),
	"cargo": Vector2i(1, 1),
	"crew_quarters": Vector2i(2, 1),
}

const ROOM_DISPLAY_NAMES: Dictionary = {
	"bridge": "Puente",
	"engineering": "Ingenieria",
	"weapons": "Armamento",
	"medbay": "Enfermeria",
	"cargo": "Bodega",
	"crew_quarters": "Camarotes",
}

const ROOM_DESCRIPTIONS: Dictionary = {
	"bridge": "Centro de mando. Pilotos y navegantes mejoran evasion y velocidad de giro.",
	"engineering": "Sala de maquinas. Ingenieros mejoran regeneracion de escudo y velocidad de reparacion.",
	"weapons": "Control de armas. Artilleros mejoran dano y cadencia de fuego.",
	"medbay": "Bahia medica. Medicos curan a la tripulacion herida.",
	"cargo": "Bahia de carga. Cualquier tripulante mejora la seguridad del cargo.",
	"crew_quarters": "Camarotes. Cocineros mejoran la regeneracion de moral.",
}

# Repair rate per second when an engineer is in engineering room
const BASE_REPAIR_RATE: float = 2.0
# Heal rate per second when a medic is in medbay
const BASE_HEAL_RATE: float = 3.0
# Morale regen per second when a cocinero is in crew quarters
const BASE_MORALE_REGEN: float = 1.0

# UI references (built programmatically)
var _room_panels: Dictionary = {}  # room_name -> PanelContainer
var _room_hp_bars: Dictionary = {}  # room_name -> ProgressBar
var _room_hp_labels: Dictionary = {}  # room_name -> Label
var _room_crew_labels: Dictionary = {}  # room_name -> Label
var _room_status_labels: Dictionary = {}  # room_name -> Label
var _room_bonus_labels: Dictionary = {}  # room_name -> Label
var _crew_list_container: VBoxContainer
var _info_label: RichTextLabel
var _ship_status_label: RichTextLabel

# Track previous scene for return
var _previous_scene: String = "res://scenes/star_system/star_system.tscn"


func _ready() -> void:
	_initialize_rooms()
	_sync_crew_assignments()
	_build_ui()
	AudioManager.play_sfx("res://assets/kenney_sci-fi-sounds/Audio/doorOpen_001.ogg")


func _initialize_rooms() -> void:
	for room_name: String in ROOM_LAYOUT:
		rooms[room_name] = {
			"hp": 100.0,
			"hp_max": 100.0,
			"assigned_crew_ids": [] as Array[String],
			"status_effects": [] as Array[String],  # "fire", "breach"
		}


func _sync_crew_assignments() -> void:
	# Read existing crew assignments from CrewData.assigned_station
	if not GameManager.player_data:
		return
	for member: Resource in GameManager.player_data.crew:
		var crew: CrewData = member as CrewData
		if not crew:
			continue
		var station: String = crew.assigned_station
		if station != "" and station in rooms:
			var crew_ids: Array = rooms[station]["assigned_crew_ids"]
			if crew.id not in crew_ids:
				crew_ids.append(crew.id)


func _build_ui() -> void:
	# Root layout
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.06, 0.1)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 15)
	margin.add_theme_constant_override("margin_bottom", 15)
	add_child(margin)

	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 8)
	margin.add_child(main_vbox)

	# Title bar
	var title_hbox := HBoxContainer.new()
	title_hbox.add_theme_constant_override("separation", 20)
	main_vbox.add_child(title_hbox)

	var title := Label.new()
	title.text = "INTERIOR DE LA NAVE"
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(0.8, 0.9, 1.0))
	title_hbox.add_child(title)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_hbox.add_child(spacer)

	_ship_status_label = RichTextLabel.new()
	_ship_status_label.bbcode_enabled = true
	_ship_status_label.fit_content = true
	_ship_status_label.custom_minimum_size = Vector2(400, 30)
	title_hbox.add_child(_ship_status_label)

	var btn_close := Button.new()
	btn_close.text = "Cerrar [Esc]"
	btn_close.custom_minimum_size = Vector2(120, 35)
	btn_close.pressed.connect(_on_close)
	title_hbox.add_child(btn_close)

	main_vbox.add_child(HSeparator.new())

	# Main content: rooms grid on the left, crew panel on the right
	var content_hbox := HBoxContainer.new()
	content_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_hbox.add_theme_constant_override("separation", 15)
	main_vbox.add_child(content_hbox)

	# --- Room Grid (left side) ---
	var rooms_panel := PanelContainer.new()
	rooms_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rooms_panel.size_flags_stretch_ratio = 2.0
	content_hbox.add_child(rooms_panel)

	var rooms_margin := MarginContainer.new()
	rooms_margin.add_theme_constant_override("margin_left", 10)
	rooms_margin.add_theme_constant_override("margin_right", 10)
	rooms_margin.add_theme_constant_override("margin_top", 10)
	rooms_margin.add_theme_constant_override("margin_bottom", 10)
	rooms_panel.add_child(rooms_margin)

	var rooms_vbox := VBoxContainer.new()
	rooms_vbox.add_theme_constant_override("separation", 5)
	rooms_margin.add_child(rooms_vbox)

	var rooms_title := Label.new()
	rooms_title.text = "SALAS DE LA NAVE"
	rooms_title.add_theme_font_size_override("font_size", 18)
	rooms_title.add_theme_color_override("font_color", Color(0.6, 0.8, 1.0))
	rooms_vbox.add_child(rooms_title)

	# Build 3x2 grid
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	rooms_vbox.add_child(grid)

	# Sort rooms by grid position for proper layout order
	var sorted_rooms: Array[String] = []
	for room_name: String in ROOM_LAYOUT:
		sorted_rooms.append(room_name)
	sorted_rooms.sort_custom(func(a: String, b: String) -> bool:
		var pa: Vector2i = ROOM_LAYOUT[a]
		var pb: Vector2i = ROOM_LAYOUT[b]
		if pa.y != pb.y:
			return pa.y < pb.y
		return pa.x < pb.x
	)

	for room_name: String in sorted_rooms:
		var room_panel := _build_room_panel(room_name)
		grid.add_child(room_panel)

	# --- Crew & Info Panel (right side) ---
	var right_vbox := VBoxContainer.new()
	right_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_vbox.size_flags_stretch_ratio = 1.0
	right_vbox.add_theme_constant_override("separation", 8)
	content_hbox.add_child(right_vbox)

	# Crew assignment list
	var crew_panel := PanelContainer.new()
	crew_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vbox.add_child(crew_panel)

	var crew_margin := MarginContainer.new()
	crew_margin.add_theme_constant_override("margin_left", 10)
	crew_margin.add_theme_constant_override("margin_right", 10)
	crew_margin.add_theme_constant_override("margin_top", 10)
	crew_margin.add_theme_constant_override("margin_bottom", 10)
	crew_panel.add_child(crew_margin)

	var crew_vbox := VBoxContainer.new()
	crew_vbox.add_theme_constant_override("separation", 4)
	crew_margin.add_child(crew_vbox)

	var crew_title := Label.new()
	crew_title.text = "TRIPULACION"
	crew_title.add_theme_font_size_override("font_size", 18)
	crew_title.add_theme_color_override("font_color", Color(0.6, 0.8, 1.0))
	crew_vbox.add_child(crew_title)

	var crew_scroll := ScrollContainer.new()
	crew_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	crew_vbox.add_child(crew_scroll)

	_crew_list_container = VBoxContainer.new()
	_crew_list_container.add_theme_constant_override("separation", 4)
	_crew_list_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	crew_scroll.add_child(_crew_list_container)

	# Info panel at the bottom
	var info_panel := PanelContainer.new()
	info_panel.custom_minimum_size = Vector2(0, 120)
	right_vbox.add_child(info_panel)

	var info_margin := MarginContainer.new()
	info_margin.add_theme_constant_override("margin_left", 10)
	info_margin.add_theme_constant_override("margin_right", 10)
	info_margin.add_theme_constant_override("margin_top", 5)
	info_margin.add_theme_constant_override("margin_bottom", 5)
	info_panel.add_child(info_margin)

	_info_label = RichTextLabel.new()
	_info_label.bbcode_enabled = true
	_info_label.fit_content = true
	_info_label.text = "[i]Selecciona una sala o tripulante para ver detalles.[/i]"
	info_margin.add_child(_info_label)

	# Damage test button (for debug/testing)
	var debug_hbox := HBoxContainer.new()
	debug_hbox.add_theme_constant_override("separation", 10)
	main_vbox.add_child(debug_hbox)

	var btn_damage := Button.new()
	btn_damage.text = "[DEBUG] Danar sala aleatoria"
	btn_damage.custom_minimum_size = Vector2(250, 30)
	btn_damage.pressed.connect(func() -> void:
		damage_random_room(randf_range(10.0, 30.0))
		AudioManager.play_sfx("res://assets/kenney_sci-fi-sounds/Audio/explosionCrunch_001.ogg")
	)
	debug_hbox.add_child(btn_damage)

	var btn_fire := Button.new()
	btn_fire.text = "[DEBUG] Incendio aleatorio"
	btn_fire.custom_minimum_size = Vector2(200, 30)
	btn_fire.pressed.connect(func() -> void:
		var room_keys: Array = rooms.keys()
		var target: String = room_keys[randi() % room_keys.size()]
		var effects: Array = rooms[target]["status_effects"]
		if "fire" not in effects:
			effects.append("fire")
			AudioManager.play_sfx("res://assets/kenney_sci-fi-sounds/Audio/explosionCrunch_003.ogg")
	)
	debug_hbox.add_child(btn_fire)

	# Initial population
	_refresh_crew_list()
	_update_all_room_panels()
	_update_ship_status()


func _build_room_panel(room_name: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(200, 150)

	# Style the panel
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.12, 0.18)
	style.border_color = Color(0.25, 0.35, 0.5)
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(8)
	panel.add_theme_stylebox_override("panel", style)
	_room_panels[room_name] = panel

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	panel.add_child(vbox)

	# Room name label
	var name_label := Label.new()
	var display_name: String = ROOM_DISPLAY_NAMES.get(room_name, room_name)
	name_label.text = display_name.to_upper()
	name_label.add_theme_font_size_override("font_size", 16)
	name_label.add_theme_color_override("font_color", Color(0.9, 0.85, 0.6))
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(name_label)

	# HP bar
	var hp_hbox := HBoxContainer.new()
	hp_hbox.add_theme_constant_override("separation", 5)
	vbox.add_child(hp_hbox)

	var hp_icon := Label.new()
	hp_icon.text = "HP:"
	hp_icon.add_theme_font_size_override("font_size", 12)
	hp_icon.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
	hp_hbox.add_child(hp_icon)

	var hp_bar := ProgressBar.new()
	hp_bar.min_value = 0
	hp_bar.max_value = 100
	hp_bar.value = 100
	hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_bar.custom_minimum_size = Vector2(0, 16)
	hp_bar.show_percentage = false
	hp_hbox.add_child(hp_bar)
	_room_hp_bars[room_name] = hp_bar

	var hp_label := Label.new()
	hp_label.text = "100"
	hp_label.add_theme_font_size_override("font_size", 12)
	hp_label.custom_minimum_size = Vector2(35, 0)
	hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hp_hbox.add_child(hp_label)
	_room_hp_labels[room_name] = hp_label

	# Status effects label
	var status_label := Label.new()
	status_label.text = ""
	status_label.add_theme_font_size_override("font_size", 12)
	status_label.add_theme_color_override("font_color", Color(1.0, 0.4, 0.3))
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(status_label)
	_room_status_labels[room_name] = status_label

	# Assigned crew label
	var crew_label := Label.new()
	crew_label.text = "Sin tripulacion"
	crew_label.add_theme_font_size_override("font_size", 12)
	crew_label.add_theme_color_override("font_color", Color(0.5, 0.6, 0.7))
	crew_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	crew_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(crew_label)
	_room_crew_labels[room_name] = crew_label

	# Bonus label
	var bonus_label := Label.new()
	bonus_label.text = ""
	bonus_label.add_theme_font_size_override("font_size", 11)
	bonus_label.add_theme_color_override("font_color", Color(0.4, 0.8, 0.5))
	bonus_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(bonus_label)
	_room_bonus_labels[room_name] = bonus_label

	# Make panel interactive — click to show info
	panel.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb: InputEventMouseButton = event as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				_show_room_info(room_name)
				AudioManager.play_sfx("res://assets/kenney_digital-audio/Audio/pepSound3.ogg")
	)

	return panel


func _refresh_crew_list() -> void:
	# Clear existing
	for child: Node in _crew_list_container.get_children():
		child.queue_free()

	if not GameManager.player_data:
		return

	if GameManager.player_data.crew.is_empty():
		var empty := Label.new()
		empty.text = "No hay tripulantes."
		empty.add_theme_color_override("font_color", Color(0.5, 0.5, 0.6))
		_crew_list_container.add_child(empty)
		return

	for member: Resource in GameManager.player_data.crew:
		var crew: CrewData = member as CrewData
		if not crew:
			continue
		var crew_entry := _build_crew_entry(crew)
		_crew_list_container.add_child(crew_entry)


func _build_crew_entry(crew: CrewData) -> HBoxContainer:
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 5)
	hbox.custom_minimum_size = Vector2(0, 36)

	# Crew info
	var info_vbox := VBoxContainer.new()
	info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vbox.add_theme_constant_override("separation", 0)
	hbox.add_child(info_vbox)

	var name_label := Label.new()
	name_label.text = "%s (%s Nv.%d)" % [crew.nombre, crew.get_role_name(), crew.level]
	name_label.add_theme_font_size_override("font_size", 13)
	info_vbox.add_child(name_label)

	var hp_color: String = "#66ff66" if crew.hp > crew.hp_max * 0.5 else "#ff6666"
	var station_text: String = ROOM_DISPLAY_NAMES.get(crew.assigned_station, "Libre") if crew.assigned_station != "" else "Libre"
	var detail_label := Label.new()
	detail_label.text = "HP: %.0f  Moral: %.0f%%  Puesto: %s" % [crew.hp, crew.morale, station_text]
	detail_label.add_theme_font_size_override("font_size", 11)
	detail_label.add_theme_color_override("font_color", Color(0.6, 0.65, 0.7))
	info_vbox.add_child(detail_label)

	# Assignment dropdown
	var option := OptionButton.new()
	option.custom_minimum_size = Vector2(130, 30)
	option.add_item("Libre", 0)
	var idx: int = 1
	for room_name: String in ROOM_LAYOUT:
		var display: String = ROOM_DISPLAY_NAMES.get(room_name, room_name)
		option.add_item(display, idx)
		# Select current assignment
		if crew.assigned_station == room_name:
			option.select(idx)
		idx += 1

	# If currently free, select index 0
	if crew.assigned_station == "":
		option.select(0)

	var _crew_ref: CrewData = crew
	option.item_selected.connect(func(selected_idx: int) -> void:
		# Unassign from current room
		_unassign_crew(_crew_ref)
		# Assign to new room if not "Libre"
		if selected_idx > 0:
			var room_keys: Array[String] = []
			for rn: String in ROOM_LAYOUT:
				room_keys.append(rn)
			var target_room: String = room_keys[selected_idx - 1]
			assign_crew_to_room(_crew_ref, target_room)
		_update_all_room_panels()
		_refresh_crew_list()
		AudioManager.play_sfx("res://assets/kenney_digital-audio/Audio/pepSound1.ogg")
	)
	hbox.add_child(option)

	return hbox


func _unassign_crew(crew: CrewData) -> void:
	var old_station: String = crew.assigned_station
	if old_station != "" and old_station in rooms:
		var crew_ids: Array = rooms[old_station]["assigned_crew_ids"]
		crew_ids.erase(crew.id)
	crew.assigned_station = ""


func assign_crew_to_room(crew: CrewData, room_name: String) -> void:
	if room_name not in rooms:
		return
	# Unassign from any previous room
	_unassign_crew(crew)
	# Assign to new room
	crew.assigned_station = room_name
	var crew_ids: Array = rooms[room_name]["assigned_crew_ids"]
	if crew.id not in crew_ids:
		crew_ids.append(crew.id)
	EventBus.crew_assigned.emit(crew, room_name)


func _get_crew_by_id(crew_id: String) -> CrewData:
	if not GameManager.player_data:
		return null
	for member: Resource in GameManager.player_data.crew:
		var crew: CrewData = member as CrewData
		if crew and crew.id == crew_id:
			return crew
	return null


func _get_crew_in_room(room_name: String) -> Array[CrewData]:
	var result: Array[CrewData] = []
	if room_name not in rooms:
		return result
	var crew_ids: Array = rooms[room_name]["assigned_crew_ids"]
	for cid: Variant in crew_ids:
		var crew: CrewData = _get_crew_by_id(str(cid))
		if crew:
			result.append(crew)
	return result


func damage_random_room(amount: float) -> void:
	var room_keys: Array = rooms.keys()
	if room_keys.is_empty():
		return
	var target: String = room_keys[randi() % room_keys.size()]
	var room: Dictionary = rooms[target]
	var current_hp: float = room["hp"]
	var new_hp: float = maxf(0.0, current_hp - amount)
	room["hp"] = new_hp

	# Chance for status effect on heavy damage
	if amount >= 20.0 and randf() < 0.3:
		var effects: Array = room["status_effects"]
		if "fire" not in effects:
			effects.append("fire")
	if amount >= 30.0 and randf() < 0.2:
		var effects: Array = room["status_effects"]
		if "breach" not in effects:
			effects.append("breach")

	var display: String = ROOM_DISPLAY_NAMES.get(target, target)
	EventBus.notification_requested.emit(
		"%s danado! (-%.0f HP)" % [display, amount], "warning"
	)
	_update_all_room_panels()


func get_room_bonus(room_name: String) -> float:
	if room_name not in rooms:
		return 0.0

	var room: Dictionary = rooms[room_name]
	var hp_ratio: float = room["hp"] / room["hp_max"]
	if hp_ratio <= 0.0:
		return 0.0

	var crew_in_room: Array[CrewData] = _get_crew_in_room(room_name)
	if crew_in_room.is_empty():
		return 0.0

	var best_bonus: float = 0.0
	for crew: CrewData in crew_in_room:
		var crew_bonus: float = 0.0
		match room_name:
			"bridge":
				# Pilot/navigator roles give best bonus
				if crew.role == CrewData.Role.PILOTO:
					crew_bonus = crew.piloting / 100.0
				elif crew.role == CrewData.Role.NAVEGANTE:
					crew_bonus = crew.navigation / 100.0
				else:
					crew_bonus = 0.15  # minor bonus for non-specialists
			"engineering":
				if crew.role == CrewData.Role.INGENIERO:
					crew_bonus = crew.engineering / 100.0
				else:
					crew_bonus = 0.15
			"weapons":
				if crew.role == CrewData.Role.ARTILLERO:
					crew_bonus = crew.combat / 100.0
				elif crew.role == CrewData.Role.MERCENARIO:
					crew_bonus = crew.combat / 100.0 * 0.8
				else:
					crew_bonus = 0.1
			"medbay":
				if crew.role == CrewData.Role.MEDICO:
					crew_bonus = crew.medicine / 100.0
				else:
					crew_bonus = 0.1
			"cargo":
				# Any crew gives a flat bonus
				crew_bonus = 0.3 + crew.combat / 200.0
			"crew_quarters":
				if crew.role == CrewData.Role.COCINERO:
					crew_bonus = crew.diplomacy / 100.0 * 0.5 + 0.5
				else:
					crew_bonus = 0.15
		best_bonus = maxf(best_bonus, crew_bonus)

	# Scale by room HP
	return best_bonus * hp_ratio


func _process(delta: float) -> void:
	_handle_repairs(delta)
	_handle_healing(delta)
	_handle_morale_regen(delta)
	_handle_status_effects(delta)
	_update_all_room_panels()
	_update_ship_status()


func _handle_repairs(delta: float) -> void:
	# Engineers in engineering room repair other damaged rooms
	var engineering_bonus: float = get_room_bonus("engineering")
	if engineering_bonus <= 0.0:
		return

	var repair_amount: float = BASE_REPAIR_RATE * engineering_bonus * delta
	for room_name: String in rooms:
		var room: Dictionary = rooms[room_name]
		var hp: float = room["hp"]
		var hp_max: float = room["hp_max"]
		if hp < hp_max:
			room["hp"] = minf(hp + repair_amount, hp_max)


func _handle_healing(delta: float) -> void:
	# Medics in medbay heal injured crew
	var medbay_bonus: float = get_room_bonus("medbay")
	if medbay_bonus <= 0.0:
		return
	if not GameManager.player_data:
		return

	var heal_amount: float = BASE_HEAL_RATE * medbay_bonus * delta
	for member: Resource in GameManager.player_data.crew:
		var crew: CrewData = member as CrewData
		if not crew:
			continue
		if crew.hp < crew.hp_max:
			crew.hp = minf(crew.hp + heal_amount, crew.hp_max)


func _handle_morale_regen(delta: float) -> void:
	# Cocinero in crew quarters restores morale
	var quarters_bonus: float = get_room_bonus("crew_quarters")
	if quarters_bonus <= 0.0:
		return
	if not GameManager.player_data:
		return

	var regen_amount: float = BASE_MORALE_REGEN * quarters_bonus * delta
	for member: Resource in GameManager.player_data.crew:
		var crew: CrewData = member as CrewData
		if not crew:
			continue
		if crew.morale < 100.0:
			crew.change_morale(regen_amount)


func _handle_status_effects(delta: float) -> void:
	for room_name: String in rooms:
		var room: Dictionary = rooms[room_name]
		var effects: Array = room["status_effects"]

		# Fire deals damage over time
		if "fire" in effects:
			var fire_damage: float = 5.0 * delta
			room["hp"] = maxf(0.0, room["hp"] - fire_damage)
			# Crew in the room also take damage
			for crew: CrewData in _get_crew_in_room(room_name):
				crew.hp = maxf(0.0, crew.hp - 2.0 * delta)

			# Engineers can extinguish fires
			var eng_bonus: float = get_room_bonus("engineering")
			if eng_bonus > 0.3 and randf() < 0.02 * eng_bonus:
				effects.erase("fire")
				EventBus.notification_requested.emit(
					"Incendio en %s extinguido!" % ROOM_DISPLAY_NAMES.get(room_name, room_name), "info"
				)

		# Breach slowly drains room HP
		if "breach" in effects:
			var breach_damage: float = 2.0 * delta
			room["hp"] = maxf(0.0, room["hp"] - breach_damage)

			# Engineers can seal breaches
			var eng_bonus: float = get_room_bonus("engineering")
			if eng_bonus > 0.4 and randf() < 0.015 * eng_bonus:
				effects.erase("breach")
				EventBus.notification_requested.emit(
					"Brecha en %s sellada!" % ROOM_DISPLAY_NAMES.get(room_name, room_name), "info"
				)


func _update_all_room_panels() -> void:
	for room_name: String in rooms:
		_update_room_panel(room_name)


func _update_room_panel(room_name: String) -> void:
	if room_name not in _room_hp_bars:
		return

	var room: Dictionary = rooms[room_name]
	var hp: float = room["hp"]
	var hp_max: float = room["hp_max"]
	var hp_ratio: float = hp / hp_max if hp_max > 0.0 else 0.0

	# HP bar
	var hp_bar: ProgressBar = _room_hp_bars[room_name]
	hp_bar.value = hp_ratio * 100.0

	# HP label
	var hp_label: Label = _room_hp_labels[room_name]
	hp_label.text = "%.0f" % hp

	# HP bar color via stylebox
	var bar_style := StyleBoxFlat.new()
	if hp_ratio > 0.6:
		bar_style.bg_color = Color(0.2, 0.7, 0.3)
	elif hp_ratio > 0.3:
		bar_style.bg_color = Color(0.8, 0.7, 0.2)
	else:
		bar_style.bg_color = Color(0.8, 0.2, 0.2)
	bar_style.set_corner_radius_all(2)
	hp_bar.add_theme_stylebox_override("fill", bar_style)

	# Status effects
	var effects: Array = room["status_effects"]
	var status_label: Label = _room_status_labels[room_name]
	var status_parts: Array[String] = []
	if "fire" in effects:
		status_parts.append("FUEGO!")
	if "breach" in effects:
		status_parts.append("BRECHA!")
	status_label.text = " ".join(status_parts)
	status_label.visible = not status_parts.is_empty()

	# Crew assignment
	var crew_label: Label = _room_crew_labels[room_name]
	var crew_in: Array[CrewData] = _get_crew_in_room(room_name)
	if crew_in.is_empty():
		crew_label.text = "Sin tripulacion"
		crew_label.add_theme_color_override("font_color", Color(0.4, 0.45, 0.5))
	else:
		var names: Array[String] = []
		for c: CrewData in crew_in:
			names.append("%s (%s)" % [c.nombre, c.get_role_name()])
		crew_label.text = ", ".join(names)
		crew_label.add_theme_color_override("font_color", Color(0.7, 0.8, 0.9))

	# Bonus
	var bonus: float = get_room_bonus(room_name)
	var bonus_label: Label = _room_bonus_labels[room_name]
	if bonus > 0.0:
		var bonus_text: String = _get_bonus_description(room_name, bonus)
		bonus_label.text = bonus_text
		bonus_label.add_theme_color_override("font_color", Color(0.4, 0.8, 0.5))
	else:
		bonus_label.text = ""

	# Panel border color based on state
	var panel: PanelContainer = _room_panels[room_name]
	var style: StyleBoxFlat = panel.get_theme_stylebox("panel") as StyleBoxFlat
	if style:
		if "fire" in effects:
			style.border_color = Color(1.0, 0.3, 0.1)
		elif "breach" in effects:
			style.border_color = Color(0.8, 0.5, 0.1)
		elif hp_ratio < 0.3:
			style.border_color = Color(0.7, 0.2, 0.2)
		elif bonus > 0.0:
			style.border_color = Color(0.3, 0.6, 0.4)
		else:
			style.border_color = Color(0.25, 0.35, 0.5)


func _get_bonus_description(room_name: String, bonus: float) -> String:
	var pct: int = int(bonus * 100)
	match room_name:
		"bridge":
			return "+%d%% Evasion/Giro" % pct
		"engineering":
			return "+%d%% Escudo/Reparacion" % pct
		"weapons":
			return "+%d%% Dano/Cadencia" % pct
		"medbay":
			return "+%d%% Curacion" % pct
		"cargo":
			return "+%d%% Seguridad" % pct
		"crew_quarters":
			return "+%d%% Regen Moral" % pct
	return "+%d%%" % pct


func _update_ship_status() -> void:
	if not GameManager.player_data or not GameManager.player_data.ship:
		return
	var ship: ShipData = GameManager.player_data.ship
	_ship_status_label.text = (
		"[b]%s[/b] | Casco: [color=#ff6666]%.0f/%.0f[/color] | " % [ship.nombre, ship.hp, ship.hp_max]
		+ "Escudo: [color=#6699ff]%.0f/%.0f[/color] | " % [ship.shield, ship.shield_max]
		+ "Tripulacion: %d/%d" % [GameManager.player_data.crew.size(), ship.crew_max]
	)


func _show_room_info(room_name: String) -> void:
	var desc: String = ROOM_DESCRIPTIONS.get(room_name, "")
	var room: Dictionary = rooms[room_name]
	var display: String = ROOM_DISPLAY_NAMES.get(room_name, room_name)
	var hp: float = room["hp"]
	var hp_max: float = room["hp_max"]
	var bonus: float = get_room_bonus(room_name)

	var text: String = "[b]%s[/b]\n%s\n\n" % [display.to_upper(), desc]
	text += "Estado: %.0f / %.0f HP\n" % [hp, hp_max]

	var effects: Array = room["status_effects"]
	if not effects.is_empty():
		text += "[color=#ff4444]Efectos: %s[/color]\n" % ", ".join(effects)

	if bonus > 0.0:
		text += "[color=#66cc66]Bonificacion activa: %s[/color]\n" % _get_bonus_description(room_name, bonus)
	else:
		text += "[color=#888888]Sin bonificacion (asigna tripulacion apropiada)[/color]\n"

	_info_label.text = text


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_on_close()


func _on_close() -> void:
	AudioManager.play_sfx("res://assets/kenney_sci-fi-sounds/Audio/doorClose_001.ogg")
	SceneManager.change_scene(_previous_scene)
