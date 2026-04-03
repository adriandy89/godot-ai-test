## Procedural derelict dungeon exploration scene.
## Generates a 4x4 grid of rooms. Player navigates room-by-room via clicks.
extends Control

const DerelictGenerator := preload("res://scenes/derelict/derelict_generator.gd")

const GRID_SIZE: int = 4
const CELL_SIZE: int = 90
const CELL_GAP: int = 6

# Dungeon state
var _dungeon: Array[Array] = []
var _current_pos := Vector2i(0, 0)
var _danger_level: int = 1
var _collected_loot: Dictionary = {}  # item_id -> quantity
var _collected_credits: int = 0
var _earned_xp: int = 0
var _is_dungeon_complete: bool = false

# UI references
var _grid_container: Control
var _cell_buttons: Dictionary = {}  # Vector2i -> Button
var _room_content_panel: PanelContainer
var _room_content_label: RichTextLabel
var _action_container: VBoxContainer
var _crew_status_panel: PanelContainer
var _crew_status_label: RichTextLabel
var _loot_panel: PanelContainer
var _loot_label: RichTextLabel
var _log_label: RichTextLabel
var _log_messages: Array[String] = []

# Previous scene to return to
var _return_scene: String = "res://scenes/star_system/star_system.tscn"


func _ready() -> void:
	# Determine danger level from current star system
	var sys: StarSystemData = DataManager.get_system(GameManager.current_system_id)
	if sys:
		match sys.danger:
			StarSystemData.DangerLevel.SEGURO:
				_danger_level = 1
			StarSystemData.DangerLevel.BAJO:
				_danger_level = 2
			StarSystemData.DangerLevel.MEDIO:
				_danger_level = 3
			StarSystemData.DangerLevel.ALTO:
				_danger_level = 4
			StarSystemData.DangerLevel.EXTREMO:
				_danger_level = 5

	# Generate dungeon
	_dungeon = DerelictGenerator.generate(_danger_level)

	# Build UI
	_build_ui()

	# Enter starting room
	_enter_room(0, 0)

	_add_log("Has abordado el pecio. El aire es frio y estancado.")
	AudioManager.play_sfx("res://assets/kenney_sci-fi-sounds/Audio/doorOpen_002.ogg")


func _build_ui() -> void:
	# Background
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.04, 0.08)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 15)
	margin.add_theme_constant_override("margin_right", 15)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	add_child(margin)

	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 8)
	margin.add_child(main_vbox)

	# --- Title bar ---
	var title_hbox := HBoxContainer.new()
	title_hbox.add_theme_constant_override("separation", 15)
	main_vbox.add_child(title_hbox)

	var title := Label.new()
	title.text = "EXPLORACION DE PECIO - Peligro: %d" % _danger_level
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(0.9, 0.7, 0.4))
	title_hbox.add_child(title)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_hbox.add_child(spacer)

	var btn_exit := Button.new()
	btn_exit.text = "Abandonar Pecio [Esc]"
	btn_exit.custom_minimum_size = Vector2(200, 35)
	btn_exit.pressed.connect(_on_exit_dungeon)
	title_hbox.add_child(btn_exit)

	main_vbox.add_child(HSeparator.new())

	# --- Content area: Map | Room Info | Status ---
	var content_hbox := HBoxContainer.new()
	content_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_hbox.add_theme_constant_override("separation", 10)
	main_vbox.add_child(content_hbox)

	# Left column: Dungeon map + log
	var left_vbox := VBoxContainer.new()
	left_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_vbox.size_flags_stretch_ratio = 1.0
	left_vbox.add_theme_constant_override("separation", 8)
	content_hbox.add_child(left_vbox)

	_build_map_panel(left_vbox)
	_build_log_panel(left_vbox)

	# Center column: Room content and actions
	var center_vbox := VBoxContainer.new()
	center_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_vbox.size_flags_stretch_ratio = 1.2
	center_vbox.add_theme_constant_override("separation", 8)
	content_hbox.add_child(center_vbox)

	_build_room_content_panel(center_vbox)

	# Right column: Crew status + Loot collected
	var right_vbox := VBoxContainer.new()
	right_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_vbox.size_flags_stretch_ratio = 0.8
	right_vbox.add_theme_constant_override("separation", 8)
	content_hbox.add_child(right_vbox)

	_build_crew_status_panel(right_vbox)
	_build_loot_panel(right_vbox)


func _build_map_panel(parent: VBoxContainer) -> void:
	var panel := PanelContainer.new()
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)

	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.06, 0.07, 0.12)
	panel_style.border_color = Color(0.2, 0.25, 0.4)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(4)
	panel_style.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", panel_style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	panel.add_child(vbox)

	var map_title := Label.new()
	map_title.text = "MAPA DEL PECIO"
	map_title.add_theme_font_size_override("font_size", 16)
	map_title.add_theme_color_override("font_color", Color(0.6, 0.7, 0.9))
	map_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(map_title)

	# Grid of room buttons
	_grid_container = Control.new()
	var grid_total: int = GRID_SIZE * CELL_SIZE + (GRID_SIZE - 1) * CELL_GAP
	_grid_container.custom_minimum_size = Vector2(grid_total, grid_total)
	# Center the grid
	var center_container := CenterContainer.new()
	center_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_container.add_child(_grid_container)
	vbox.add_child(center_container)

	for y: int in range(GRID_SIZE):
		for x: int in range(GRID_SIZE):
			var cell_btn := Button.new()
			cell_btn.custom_minimum_size = Vector2(CELL_SIZE, CELL_SIZE)
			cell_btn.size = Vector2(CELL_SIZE, CELL_SIZE)
			cell_btn.position = Vector2(
				x * (CELL_SIZE + CELL_GAP),
				y * (CELL_SIZE + CELL_GAP)
			)
			cell_btn.text = "?"
			cell_btn.disabled = true

			var pos := Vector2i(x, y)
			var _x: int = x
			var _y: int = y
			cell_btn.pressed.connect(func() -> void:
				_enter_room(_x, _y)
			)

			_grid_container.add_child(cell_btn)
			_cell_buttons[pos] = cell_btn

	_update_map_display()


func _build_log_panel(parent: VBoxContainer) -> void:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(0, 100)
	parent.add_child(panel)

	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.04, 0.05, 0.09)
	panel_style.border_color = Color(0.15, 0.2, 0.35)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(4)
	panel_style.set_content_margin_all(8)
	panel.add_theme_stylebox_override("panel", panel_style)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(scroll)

	_log_label = RichTextLabel.new()
	_log_label.bbcode_enabled = true
	_log_label.fit_content = true
	_log_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log_label.add_theme_font_size_override("normal_font_size", 12)
	_log_label.text = ""
	scroll.add_child(_log_label)


func _build_room_content_panel(parent: VBoxContainer) -> void:
	_room_content_panel = PanelContainer.new()
	_room_content_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(_room_content_panel)

	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.07, 0.08, 0.14)
	panel_style.border_color = Color(0.25, 0.3, 0.5)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(4)
	panel_style.set_content_margin_all(12)
	_room_content_panel.add_theme_stylebox_override("panel", panel_style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_room_content_panel.add_child(vbox)

	_room_content_label = RichTextLabel.new()
	_room_content_label.bbcode_enabled = true
	_room_content_label.fit_content = true
	_room_content_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_child(_room_content_label)

	_action_container = VBoxContainer.new()
	_action_container.add_theme_constant_override("separation", 5)
	vbox.add_child(_action_container)


func _build_crew_status_panel(parent: VBoxContainer) -> void:
	_crew_status_panel = PanelContainer.new()
	_crew_status_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(_crew_status_panel)

	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.06, 0.08, 0.12)
	panel_style.border_color = Color(0.2, 0.3, 0.4)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(4)
	panel_style.set_content_margin_all(8)
	_crew_status_panel.add_theme_stylebox_override("panel", panel_style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	_crew_status_panel.add_child(vbox)

	var crew_title := Label.new()
	crew_title.text = "EQUIPO DE ABORDAJE"
	crew_title.add_theme_font_size_override("font_size", 15)
	crew_title.add_theme_color_override("font_color", Color(0.6, 0.8, 1.0))
	vbox.add_child(crew_title)

	_crew_status_label = RichTextLabel.new()
	_crew_status_label.bbcode_enabled = true
	_crew_status_label.fit_content = true
	_crew_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_child(_crew_status_label)

	_update_crew_status()


func _build_loot_panel(parent: VBoxContainer) -> void:
	_loot_panel = PanelContainer.new()
	_loot_panel.custom_minimum_size = Vector2(0, 120)
	parent.add_child(_loot_panel)

	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.08, 0.07, 0.05)
	panel_style.border_color = Color(0.4, 0.35, 0.2)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(4)
	panel_style.set_content_margin_all(8)
	_loot_panel.add_theme_stylebox_override("panel", panel_style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	_loot_panel.add_child(vbox)

	var loot_title := Label.new()
	loot_title.text = "BOTIN RECOGIDO"
	loot_title.add_theme_font_size_override("font_size", 15)
	loot_title.add_theme_color_override("font_color", Color(0.9, 0.8, 0.4))
	vbox.add_child(loot_title)

	_loot_label = RichTextLabel.new()
	_loot_label.bbcode_enabled = true
	_loot_label.fit_content = true
	_loot_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_child(_loot_label)

	_update_loot_display()


func _enter_room(x: int, y: int) -> void:
	if x < 0 or x >= GRID_SIZE or y < 0 or y >= GRID_SIZE:
		return

	# Check adjacency (must be adjacent to current position, or be current position on first entry)
	var target := Vector2i(x, y)
	if target != _current_pos:
		var diff: Vector2i = target - _current_pos
		if absi(diff.x) + absi(diff.y) != 1:
			return  # Not adjacent

	_current_pos = target
	var room: Dictionary = _dungeon[y][x]
	room["discovered"] = true
	room["visited"] = true

	# Discover adjacent rooms on the map
	var connections: Array = room.get("connections", [])
	for conn: Variant in connections:
		var adj: Vector2i = conn as Vector2i
		if adj.x >= 0 and adj.x < GRID_SIZE and adj.y >= 0 and adj.y < GRID_SIZE:
			_dungeon[adj.y][adj.x]["discovered"] = true

	_update_map_display()
	_show_room_content(x, y)
	_update_crew_status()

	AudioManager.play_sfx("res://assets/kenney_sci-fi-sounds/Audio/doorOpen_000.ogg")


func _show_room_content(x: int, y: int) -> void:
	var room: Dictionary = _dungeon[y][x]
	var room_type: String = room["type"]
	var content: Dictionary = room["content"]

	# Clear actions
	for child: Node in _action_container.get_children():
		child.queue_free()

	var text: String = "[b]Sala (%d, %d)[/b] - " % [x, y]

	match room_type:
		"empty":
			text += "[color=#888888]VACIA[/color]\n\n"
			text += content.get("description", "Nada de interes.")
			_add_log("(%d,%d) Sala vacia." % [x, y])

		"loot":
			text += "[color=#ffcc44]SUMINISTROS[/color]\n\n"
			text += content.get("description", "Hay contenedores aqui.") + "\n\n"
			var collected: bool = content.get("collected", false)
			if not collected:
				var items: Array = content.get("items", [])
				var credits: int = content.get("credits", 0)
				text += "Contenido encontrado:\n"
				for item_entry: Variant in items:
					var entry: Dictionary = item_entry as Dictionary
					var item_id: String = entry.get("item_id", "")
					var qty: int = entry.get("quantity", 1)
					var item_data: ItemData = DataManager.get_item(item_id)
					var item_name: String = item_data.nombre if item_data else item_id
					text += "  - %s x%d\n" % [item_name, qty]
				if credits > 0:
					text += "  - %d Creditos\n" % credits

				var btn_collect := Button.new()
				btn_collect.text = "Recoger Botin"
				btn_collect.custom_minimum_size = Vector2(200, 40)
				btn_collect.pressed.connect(func() -> void:
					_collect_loot(room)
					_show_room_content(x, y)
				)
				_action_container.add_child(btn_collect)
			else:
				text += "[color=#666666]Ya recogido.[/color]"

		"enemy":
			var defeated: bool = content.get("defeated", false)
			var enemy_name: String = content.get("enemy_name", "Hostil")
			var enemy_count: int = content.get("enemy_count", 1)
			if not defeated:
				text += "[color=#ff4444]HOSTILES[/color]\n\n"
				text += "%s x%d detectados!\n" % [enemy_name, enemy_count]
				text += "Dificultad: %.1f\n" % content.get("difficulty", 1.0)

				var btn_fight := Button.new()
				btn_fight.text = "Combatir!"
				btn_fight.custom_minimum_size = Vector2(200, 40)
				btn_fight.pressed.connect(func() -> void:
					var difficulty: float = content.get("difficulty", 1.0)
					var won: bool = _resolve_combat(difficulty)
					if won:
						content["defeated"] = true
						_add_log("[color=#66ff66]Victoria contra %s![/color]" % enemy_name)
						var xp_reward: int = content.get("xp_reward", 10)
						var credit_reward: int = content.get("credit_reward", 0)
						_earned_xp += xp_reward
						_collected_credits += credit_reward
						_add_log("+%d XP, +%d CR" % [xp_reward, credit_reward])
						AudioManager.play_sfx("res://assets/kenney_digital-audio/Audio/powerUp7.ogg")
					else:
						_add_log("[color=#ff4444]Derrota! La tripulacion se retira herida.[/color]")
						AudioManager.play_sfx("res://assets/kenney_sci-fi-sounds/Audio/explosionCrunch_002.ogg")
					_show_room_content(x, y)
					_update_crew_status()
				)
				_action_container.add_child(btn_fight)

				var btn_retreat := Button.new()
				btn_retreat.text = "Retirarse"
				btn_retreat.custom_minimum_size = Vector2(200, 35)
				btn_retreat.pressed.connect(func() -> void:
					_add_log("Te retiras del combate.")
					# Move back to previous safe position if possible
					_show_room_content(x, y)
				)
				_action_container.add_child(btn_retreat)
			else:
				text += "[color=#666666]DESPEJADO[/color]\n\n"
				text += "Los restos de %s yacen en el suelo." % enemy_name

		"hazard":
			var triggered: bool = content.get("triggered", false)
			var hazard_type: String = content.get("hazard_type", "unknown")
			text += "[color=#ff8800]PELIGRO: %s[/color]\n\n" % hazard_type.to_upper()
			text += content.get("description", "Zona peligrosa.") + "\n"
			if not triggered:
				var damage: float = content.get("damage", 10.0)
				text += "\nDano estimado a la tripulacion: %.0f HP\n" % damage
				# Hazard triggers automatically on entry
				_trigger_hazard(content)
				content["triggered"] = true
				_update_crew_status()
			else:
				text += "\n[color=#666666]El peligro ya ha pasado.[/color]"

		"locked":
			var is_unlocked: bool = content.get("is_unlocked", false)
			if not is_unlocked:
				text += "[color=#cc88ff]CERRADA[/color]\n\n"
				text += content.get("description", "Puerta blindada.") + "\n"
				var skill_req: int = content.get("skill_required", 50)
				text += "Requisito: Hacking/Ingenieria >= %d\n" % skill_req

				var can_unlock: bool = _check_unlock_capability(skill_req)
				var btn_hack := Button.new()
				btn_hack.text = "Hackear Cerradura" if can_unlock else "Habilidad insuficiente"
				btn_hack.custom_minimum_size = Vector2(200, 40)
				btn_hack.disabled = not can_unlock
				btn_hack.pressed.connect(func() -> void:
					content["is_unlocked"] = true
					_add_log("[color=#cc88ff]Puerta desbloqueada![/color]")
					AudioManager.play_sfx("res://assets/kenney_sci-fi-sounds/Audio/computerNoise_002.ogg")
					_show_room_content(x, y)
				)
				_action_container.add_child(btn_hack)
			else:
				text += "[color=#66ff66]DESBLOQUEADA[/color]\n\n"
				text += "La puerta ha sido abierta.\n"
				var hidden: Dictionary = content.get("hidden_content", {})
				var h_collected: bool = hidden.get("collected", false)
				if not h_collected:
					var items: Array = hidden.get("items", [])
					var credits: int = hidden.get("credits", 0)
					text += "\nContenido secreto:\n"
					for item_entry: Variant in items:
						var entry: Dictionary = item_entry as Dictionary
						var item_id: String = entry.get("item_id", "")
						var qty: int = entry.get("quantity", 1)
						var item_data: ItemData = DataManager.get_item(item_id)
						var item_name: String = item_data.nombre if item_data else item_id
						text += "  - %s x%d\n" % [item_name, qty]
					if credits > 0:
						text += "  - %d Creditos\n" % credits

					var btn_collect := Button.new()
					btn_collect.text = "Recoger Botin Secreto"
					btn_collect.custom_minimum_size = Vector2(200, 40)
					btn_collect.pressed.connect(func() -> void:
						_collect_loot(hidden)
						_show_room_content(x, y)
					)
					_action_container.add_child(btn_collect)
				else:
					text += "[color=#666666]Ya recogido.[/color]"

		"boss":
			var defeated: bool = content.get("defeated", false)
			var enemy_name: String = content.get("enemy_name", "Jefe")
			if not defeated:
				text += "[color=#ff2222]JEFE: %s[/color]\n\n" % enemy_name
				text += content.get("description", "Un enemigo poderoso.") + "\n"
				text += "Dificultad: %.1f\n" % content.get("difficulty", 5.0)

				var btn_fight := Button.new()
				btn_fight.text = "Enfrentar al Jefe!"
				btn_fight.custom_minimum_size = Vector2(200, 45)
				btn_fight.pressed.connect(func() -> void:
					var difficulty: float = content.get("difficulty", 5.0)
					var won: bool = _resolve_combat(difficulty)
					if won:
						content["defeated"] = true
						var xp_reward: int = content.get("xp_reward", 100)
						var credit_reward: int = content.get("credit_reward", 500)
						_earned_xp += xp_reward
						_collected_credits += credit_reward
						# Collect boss loot
						var boss_loot: Array = content.get("boss_loot", [])
						for entry_var: Variant in boss_loot:
							var entry: Dictionary = entry_var as Dictionary
							var item_id: String = entry.get("item_id", "")
							var qty: int = entry.get("quantity", 1)
							_collected_loot[item_id] = _collected_loot.get(item_id, 0) + qty
						_add_log("[color=#ffcc00]JEFE DERROTADO: %s![/color]" % enemy_name)
						_add_log("+%d XP, +%d CR + Botin especial!" % [xp_reward, credit_reward])
						_is_dungeon_complete = true
						AudioManager.play_sfx("res://assets/kenney_digital-audio/Audio/powerUp12.ogg")
					else:
						_add_log("[color=#ff4444]El jefe es demasiado fuerte! Retirada![/color]")
						AudioManager.play_sfx("res://assets/kenney_sci-fi-sounds/Audio/lowFrequency_explosion_001.ogg")
					_show_room_content(x, y)
					_update_crew_status()
					_update_loot_display()
				)
				_action_container.add_child(btn_fight)
			else:
				text += "[color=#ffcc00]JEFE DERROTADO[/color]\n\n"
				text += "%s ha sido eliminado.\n" % enemy_name
				text += "[color=#66ff66]Mision completada! Puedes abandonar el pecio.[/color]"

	_room_content_label.text = text
	_update_loot_display()


func _resolve_combat(difficulty: float) -> bool:
	# Auto-resolve combat based on crew stats
	if not GameManager.player_data:
		return false

	var crew_power: float = 0.0
	var crew_count: int = 0

	for member: Resource in GameManager.player_data.crew:
		var crew: CrewData = member as CrewData
		if not crew or crew.hp <= 0.0:
			continue

		crew_count += 1
		# Combat contribution based on role and stats
		var contribution: float = crew.combat * 0.5
		contribution += crew.level * 5.0

		# Role bonuses
		match crew.role:
			CrewData.Role.MERCENARIO:
				contribution += crew.combat * 0.4
			CrewData.Role.ARTILLERO:
				contribution += crew.combat * 0.3
			CrewData.Role.INGENIERO:
				contribution += crew.engineering * 0.15
			CrewData.Role.MEDICO:
				contribution += crew.medicine * 0.1

		# Trait bonuses
		if crew.has_trait("Veterano"):
			contribution *= 1.2
		if crew.has_trait("Valiente"):
			contribution *= 1.1
		if crew.has_trait("Cobarde"):
			contribution *= 0.8

		# Morale effect
		contribution *= (0.5 + crew.morale / 200.0)

		crew_power += contribution

	if crew_count == 0:
		return false

	# Factor in player combat skill
	crew_power += GameManager.player_data.skill_combat * 2.0

	# Difficulty is the enemy's effective power
	var enemy_power: float = difficulty * 50.0

	# Random variance
	var roll: float = randf_range(0.7, 1.3)
	var final_power: float = crew_power * roll

	var victory: bool = final_power > enemy_power

	# Deal damage to crew regardless of outcome
	var damage_taken: float = enemy_power * randf_range(0.1, 0.3)
	if not victory:
		damage_taken *= 2.0  # More damage on defeat

	_distribute_crew_damage(damage_taken)

	return victory


func _distribute_crew_damage(total_damage: float) -> void:
	if not GameManager.player_data:
		return

	var alive_crew: Array[CrewData] = []
	for member: Resource in GameManager.player_data.crew:
		var crew: CrewData = member as CrewData
		if crew and crew.hp > 0.0:
			alive_crew.append(crew)

	if alive_crew.is_empty():
		return

	# Distribute damage across crew
	var per_crew: float = total_damage / alive_crew.size()
	for crew: CrewData in alive_crew:
		var actual_damage: float = per_crew * randf_range(0.5, 1.5)
		crew.hp = maxf(0.0, crew.hp - actual_damage)
		# Reduce morale from combat damage
		crew.change_morale(-actual_damage * 0.2)
		if crew.hp <= 0.0:
			_add_log("[color=#ff0000]%s ha caido en combate![/color]" % crew.nombre)
			EventBus.crew_died.emit(crew)


func _trigger_hazard(content: Dictionary) -> void:
	var damage: float = content.get("damage", 10.0)
	var hazard_type: String = content.get("hazard_type", "unknown")

	_add_log("[color=#ff8800]Peligro! %s - %.0f dano a la tripulacion.[/color]" % [hazard_type, damage])
	_distribute_crew_damage(damage)
	AudioManager.play_sfx("res://assets/kenney_sci-fi-sounds/Audio/explosionCrunch_000.ogg")


func _collect_loot(room: Dictionary) -> void:
	var items: Array = room.get("items", [])
	var credits: int = room.get("credits", 0)

	for item_entry: Variant in items:
		var entry: Dictionary = item_entry as Dictionary
		var item_id: String = entry.get("item_id", "")
		var qty: int = entry.get("quantity", 1)
		_collected_loot[item_id] = _collected_loot.get(item_id, 0) + qty

		var item_data: ItemData = DataManager.get_item(item_id)
		var item_name: String = item_data.nombre if item_data else item_id
		_add_log("+%d %s" % [qty, item_name])

	if credits > 0:
		_collected_credits += credits
		_add_log("+%d Creditos" % credits)

	room["collected"] = true
	AudioManager.play_sfx("res://assets/kenney_digital-audio/Audio/pepSound5.ogg")
	_update_loot_display()


func _check_unlock_capability(skill_required: int) -> bool:
	if not GameManager.player_data:
		return false

	for member: Resource in GameManager.player_data.crew:
		var crew: CrewData = member as CrewData
		if not crew or crew.hp <= 0.0:
			continue

		# Hacker trait or engineering skill
		if crew.has_trait("Hacker") or crew.role == CrewData.Role.HACKER:
			if crew.stealth >= skill_required:
				return true
		if crew.engineering >= skill_required:
			return true

	# Captain engineering skill
	if GameManager.player_data.skill_engineering >= skill_required:
		return true

	return false


func _update_map_display() -> void:
	for y: int in range(GRID_SIZE):
		for x: int in range(GRID_SIZE):
			var pos := Vector2i(x, y)
			var btn: Button = _cell_buttons[pos]
			var room: Dictionary = _dungeon[y][x]
			var is_current: bool = (pos == _current_pos)
			var is_discovered: bool = room.get("discovered", false)
			var is_visited: bool = room.get("visited", false)
			var room_type: String = room["type"]

			# Style the button
			var style := StyleBoxFlat.new()
			style.set_corner_radius_all(4)
			style.set_content_margin_all(2)

			if is_current:
				style.bg_color = Color(0.2, 0.5, 0.8)
				style.border_color = Color(0.4, 0.7, 1.0)
				style.set_border_width_all(3)
			elif is_visited:
				style.bg_color = Color(0.15, 0.18, 0.25)
				style.border_color = Color(0.3, 0.35, 0.45)
				style.set_border_width_all(1)
			elif is_discovered:
				style.bg_color = Color(0.1, 0.12, 0.18)
				style.border_color = Color(0.25, 0.3, 0.4)
				style.set_border_width_all(1)
			else:
				style.bg_color = Color(0.05, 0.05, 0.08)
				style.border_color = Color(0.1, 0.12, 0.18)
				style.set_border_width_all(1)

			btn.add_theme_stylebox_override("normal", style)

			# Set button text based on discovery state
			if is_current:
				btn.text = ">><<"
			elif is_visited:
				btn.text = _get_room_type_icon(room_type)
			elif is_discovered:
				btn.text = "?"
			else:
				btn.text = ""

			# Enable/disable based on adjacency
			if is_discovered and not is_current:
				var diff: Vector2i = pos - _current_pos
				var is_adjacent: bool = (absi(diff.x) + absi(diff.y) == 1)
				btn.disabled = not is_adjacent
			else:
				btn.disabled = true


func _get_room_type_icon(room_type: String) -> String:
	match room_type:
		"empty":
			return "---"
		"loot":
			return "$$$"
		"enemy":
			return "!!!"
		"hazard":
			return "/!\\"
		"locked":
			return "[X]"
		"boss":
			return "XXX"
	return "???"


func _update_crew_status() -> void:
	if not GameManager.player_data:
		_crew_status_label.text = "Sin datos de tripulacion."
		return

	var text: String = ""
	if GameManager.player_data.crew.is_empty():
		text = "[color=#888888]No hay tripulantes.\nExplorar solo es muy peligroso.[/color]"
	else:
		for member: Resource in GameManager.player_data.crew:
			var crew: CrewData = member as CrewData
			if not crew:
				continue
			var hp_color: String = "#66ff66"
			if crew.hp <= 0.0:
				hp_color = "#ff0000"
			elif crew.hp < crew.hp_max * 0.3:
				hp_color = "#ff4444"
			elif crew.hp < crew.hp_max * 0.6:
				hp_color = "#ffaa44"

			var status: String = "OK"
			if crew.hp <= 0.0:
				status = "CAIDO"
			elif crew.hp < crew.hp_max * 0.3:
				status = "CRITICO"

			text += "[b]%s[/b] (%s Nv.%d)\n" % [crew.nombre, crew.get_role_name(), crew.level]
			text += "  HP: [color=%s]%.0f/%.0f[/color]" % [hp_color, crew.hp, crew.hp_max]
			text += "  Moral: %.0f%%  [%s]\n" % [crew.morale, status]

	_crew_status_label.text = text


func _update_loot_display() -> void:
	var text: String = ""

	if _collected_loot.is_empty() and _collected_credits == 0 and _earned_xp == 0:
		text = "[color=#888888]Nada recogido aun.[/color]"
	else:
		if _collected_credits > 0:
			text += "[color=#ffcc44]Creditos: %d[/color]\n" % _collected_credits
		if _earned_xp > 0:
			text += "[color=#66ccff]XP: %d[/color]\n" % _earned_xp

		for item_id: String in _collected_loot:
			var qty: int = _collected_loot[item_id]
			var item_data: ItemData = DataManager.get_item(item_id)
			var item_name: String = item_data.nombre if item_data else item_id
			text += "%s x%d\n" % [item_name, qty]

	_loot_label.text = text


func _add_log(message: String) -> void:
	_log_messages.append(message)
	# Keep last 30 messages
	if _log_messages.size() > 30:
		_log_messages = _log_messages.slice(_log_messages.size() - 30)

	var full_text: String = ""
	for msg: String in _log_messages:
		full_text += msg + "\n"
	_log_label.text = full_text


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_on_exit_dungeon()


func _on_exit_dungeon() -> void:
	# Transfer collected loot to player inventory
	_apply_rewards()
	AudioManager.play_sfx("res://assets/kenney_sci-fi-sounds/Audio/doorClose_002.ogg")
	SceneManager.change_scene(_return_scene)


func _apply_rewards() -> void:
	if not GameManager.player_data:
		return

	# Add credits
	if _collected_credits > 0:
		GameManager.add_credits(_collected_credits)

	# Add XP
	if _earned_xp > 0:
		var leveled: bool = GameManager.player_data.add_xp(_earned_xp)
		if leveled:
			EventBus.player_level_up.emit(GameManager.player_data.level)

	# Add items to cargo
	for item_id: String in _collected_loot:
		var qty: int = _collected_loot[item_id]
		var added: bool = GameManager.player_data.add_cargo(item_id, qty)
		if not added:
			# Cargo full, try adding what we can one by one
			for _i: int in range(qty):
				if not GameManager.player_data.add_cargo(item_id, 1):
					break

	EventBus.cargo_changed.emit()

	# Notification
	var notification_text: String = "Pecio explorado!"
	if _is_dungeon_complete:
		notification_text = "Pecio completado! Jefe derrotado!"
	EventBus.notification_requested.emit(notification_text, "info")
