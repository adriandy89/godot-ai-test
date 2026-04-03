## Station hub — main interaction point for trade, repair, missions, crew.
extends Control

var station_data: Dictionary = {}
var _current_tab := ""

@onready var station_name_label: Label = %StationNameLabel
@onready var faction_label: Label = %FactionLabel
@onready var btn_hangar: Button = %BtnHangar
@onready var btn_mercado: Button = %BtnMercado
@onready var btn_cantina: Button = %BtnCantina
@onready var btn_misiones: Button = %BtnMisiones
@onready var btn_salir: Button = %BtnSalir
@onready var btn_astillero: Button = %BtnAstillero
@onready var btn_crafting: Button = %BtnCrafting
@onready var btn_guardar: Button = %BtnGuardar
@onready var content_panel: PanelContainer = %ContentPanel
@onready var content_container: VBoxContainer = %ContentContainer
@onready var player_credits: Label = %PlayerCredits
@onready var player_fuel: Label = %PlayerFuel


func _ready() -> void:
	_load_station_data()
	_connect_buttons()
	_update_player_info()
	_show_welcome()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_on_salir()
		get_viewport().set_input_as_handled()


func _load_station_data() -> void:
	# Find station data from DataManager based on current station ID
	var sys: StarSystemData = DataManager.get_system(GameManager.current_system_id)
	if sys:
		for s in sys.stations:
			if s.get("id", "") == GameManager.current_station_id:
				station_data = s
				break

	station_name_label.text = station_data.get("name", "Estación Desconocida")
	var faction: FactionData = DataManager.get_faction(station_data.get("faction", ""))
	faction_label.text = faction.nombre if faction else "Independiente"
	if faction:
		faction_label.add_theme_color_override("font_color", faction.color)


func _connect_buttons() -> void:
	btn_hangar.pressed.connect(func(): _switch_tab("hangar"))
	btn_mercado.pressed.connect(func(): _switch_tab("mercado"))
	btn_cantina.pressed.connect(func(): _switch_tab("cantina"))
	btn_misiones.pressed.connect(func(): _switch_tab("misiones"))
	btn_astillero.pressed.connect(func(): _switch_tab("astillero"))
	btn_crafting.pressed.connect(func(): _switch_tab("crafting"))
	btn_guardar.pressed.connect(func(): _switch_tab("guardar"))
	btn_salir.pressed.connect(_on_salir)

	var services: Array = station_data.get("services", [])
	btn_hangar.disabled = not ("repair" in services)
	btn_mercado.disabled = not ("trade" in services)
	btn_cantina.disabled = not ("cantina" in services)
	btn_misiones.disabled = not ("missions" in services)

	# Auto-save on dock
	if GameManager.player_data:
		GameManager.save_game(0)


func _switch_tab(tab: String) -> void:
	_current_tab = tab
	_clear_content()
	AudioManager.play_sfx("res://assets/kenney_digital-audio/Audio/pepSound3.ogg")

	match tab:
		"hangar": _build_hangar_ui()
		"mercado": _build_market_ui()
		"cantina": _build_cantina_ui()
		"misiones": _build_missions_ui()
		"astillero": _build_shipyard_ui()
		"crafting": _build_crafting_ui()
		"guardar": _build_save_ui()


func _clear_content() -> void:
	for child in content_container.get_children():
		child.queue_free()


func _show_welcome() -> void:
	_clear_content()
	var lbl := RichTextLabel.new()
	lbl.bbcode_enabled = true
	lbl.fit_content = true
	lbl.text = "[center][b]Bienvenido a %s[/b]\n\nSelecciona una sección para comenzar.[/center]" % station_data.get("name", "la estación")
	content_container.add_child(lbl)


# ==================== HANGAR ====================

func _build_hangar_ui() -> void:
	var title := Label.new()
	title.text = "HANGAR - Reparaciones y Mejoras"
	title.add_theme_font_size_override("font_size", 22)
	content_container.add_child(title)

	content_container.add_child(HSeparator.new())

	var ship: ShipData = GameManager.player_data.ship

	# Ship status
	var status := RichTextLabel.new()
	status.bbcode_enabled = true
	status.fit_content = true
	status.text = "[b]%s[/b] (%s)\n" % [ship.nombre, _get_class_name(ship.ship_class)]
	status.text += "Casco: [color=#ff6666]%.0f / %.0f[/color]\n" % [ship.hp, ship.hp_max]
	status.text += "Escudo: [color=#6699ff]%.0f / %.0f[/color]\n" % [ship.shield, ship.shield_max]
	status.text += "Combustible: [color=#ffcc66]%.0f / %.0f[/color]\n" % [ship.fuel, ship.fuel_max]
	status.text += "Armas: %d / %d slots\n" % [ship.weapons.size(), ship.weapon_slots]
	content_container.add_child(status)

	content_container.add_child(HSeparator.new())

	# Repair button
	if ship.hp < ship.hp_max:
		var repair_cost := int((ship.hp_max - ship.hp) * ship.repair_cost_per_hp)
		var btn_repair := Button.new()
		btn_repair.text = "Reparar Casco (%d CR)" % repair_cost
		btn_repair.custom_minimum_size = Vector2(300, 40)
		btn_repair.disabled = GameManager.player_data.credits < repair_cost
		btn_repair.pressed.connect(func():
			if GameManager.spend_credits(repair_cost):
				ship.hp = ship.hp_max
				AudioManager.play_sfx("res://assets/kenney_digital-audio/Audio/powerUp3.ogg")
				_switch_tab("hangar")
				_update_player_info()
		)
		content_container.add_child(btn_repair)

	# Refuel button
	if ship.fuel < ship.fuel_max:
		var fuel_needed: float = ship.fuel_max - ship.fuel
		var fuel_cost := int(fuel_needed * 0.5)
		var btn_fuel := Button.new()
		btn_fuel.text = "Recargar Combustible (%d CR)" % fuel_cost
		btn_fuel.custom_minimum_size = Vector2(300, 40)
		btn_fuel.disabled = GameManager.player_data.credits < fuel_cost
		btn_fuel.pressed.connect(func():
			if GameManager.spend_credits(fuel_cost):
				ship.fuel = ship.fuel_max
				AudioManager.play_sfx("res://assets/kenney_digital-audio/Audio/powerUp5.ogg")
				_switch_tab("hangar")
				_update_player_info()
		)
		content_container.add_child(btn_fuel)

	# Subsystem repair
	var subsystems := {
		"engines": ["Motores", ship.subsystem_engines],
		"weapons": ["Armas", ship.subsystem_weapons],
		"shields": ["Escudos", ship.subsystem_shields],
		"sensors": ["Sensores", ship.subsystem_sensors],
	}
	for key in subsystems:
		var data: Array = subsystems[key]
		if data[1] < 100.0:
			var cost := int((100.0 - data[1]) * 3)
			var btn := Button.new()
			btn.text = "Reparar %s (%.0f%%) - %d CR" % [data[0], data[1], cost]
			btn.custom_minimum_size = Vector2(300, 40)
			btn.disabled = GameManager.player_data.credits < cost
			var k: String = key  # capture
			btn.pressed.connect(func():
				if GameManager.spend_credits(cost):
					ship.repair_subsystem(k, 100.0)
					AudioManager.play_sfx("res://assets/kenney_digital-audio/Audio/powerUp3.ogg")
					_switch_tab("hangar")
					_update_player_info()
			)
			content_container.add_child(btn)


# ==================== MARKET ====================

func _build_market_ui() -> void:
	var title := Label.new()
	title.text = "MERCADO - Compra y Venta"
	title.add_theme_font_size_override("font_size", 22)
	content_container.add_child(title)

	content_container.add_child(HSeparator.new())

	var economy := ""
	var sys: StarSystemData = DataManager.get_system(GameManager.current_system_id)
	if sys:
		economy = sys.get_economy_name()
	var economy_type: String = economy.to_lower()

	var economy_lbl := Label.new()
	economy_lbl.text = "Economía local: %s | Espacio libre: %d" % [economy, GameManager.player_data.get_cargo_space_free()]
	content_container.add_child(economy_lbl)

	content_container.add_child(HSeparator.new())

	# Buy section
	var buy_label := Label.new()
	buy_label.text = "COMPRAR"
	buy_label.add_theme_font_size_override("font_size", 18)
	content_container.add_child(buy_label)

	for item_id in DataManager.items:
		var item: ItemData = DataManager.items[item_id]
		if item.category == ItemData.ItemCategory.QUEST_ITEM:
			continue
		if item.category == ItemData.ItemCategory.BLUEPRINT:
			continue

		var price := item.get_price_at(economy_type)
		var hbox := HBoxContainer.new()

		var name_lbl := Label.new()
		name_lbl.text = item.nombre
		name_lbl.custom_minimum_size = Vector2(200, 0)
		hbox.add_child(name_lbl)

		var cat_lbl := Label.new()
		cat_lbl.text = item.get_category_name()
		cat_lbl.custom_minimum_size = Vector2(150, 0)
		cat_lbl.add_theme_color_override("font_color", Color(0.6, 0.6, 0.7))
		hbox.add_child(cat_lbl)

		var price_lbl := Label.new()
		price_lbl.text = "%d CR" % price
		price_lbl.custom_minimum_size = Vector2(80, 0)
		hbox.add_child(price_lbl)

		var btn_buy := Button.new()
		btn_buy.text = "Comprar"
		btn_buy.custom_minimum_size = Vector2(100, 30)
		var can_buy: bool = GameManager.player_data.credits >= price and GameManager.player_data.get_cargo_space_free() > 0
		btn_buy.disabled = not can_buy
		var _item_id: String = item_id
		var _price: int = price
		btn_buy.pressed.connect(func():
			if GameManager.spend_credits(_price):
				GameManager.player_data.add_cargo(_item_id, 1)
				EventBus.item_bought.emit(DataManager.get_item(_item_id), 1, _price)
				AudioManager.play_sfx("res://assets/kenney_digital-audio/Audio/pepSound1.ogg")
				_switch_tab("mercado")
				_update_player_info()
		)
		hbox.add_child(btn_buy)
		content_container.add_child(hbox)

	content_container.add_child(HSeparator.new())

	# Sell section
	var sell_label := Label.new()
	sell_label.text = "VENDER"
	sell_label.add_theme_font_size_override("font_size", 18)
	content_container.add_child(sell_label)

	var cargo: Dictionary = GameManager.player_data.cargo
	if cargo.is_empty():
		var empty := Label.new()
		empty.text = "No tienes cargo para vender."
		empty.add_theme_color_override("font_color", Color(0.5, 0.5, 0.6))
		content_container.add_child(empty)
	else:
		for item_id in cargo:
			var item := DataManager.get_item(item_id)
			if not item:
				continue
			var quantity: int = cargo[item_id]
			var sell_price := int(item.get_price_at(economy_type) * 0.8)

			var hbox := HBoxContainer.new()
			var name_lbl := Label.new()
			name_lbl.text = "%s x%d" % [item.nombre, quantity]
			name_lbl.custom_minimum_size = Vector2(250, 0)
			hbox.add_child(name_lbl)

			var price_lbl := Label.new()
			price_lbl.text = "%d CR c/u" % sell_price
			price_lbl.custom_minimum_size = Vector2(100, 0)
			hbox.add_child(price_lbl)

			var btn_sell := Button.new()
			btn_sell.text = "Vender"
			btn_sell.custom_minimum_size = Vector2(100, 30)
			var _item_id: String = item_id
			var _sell_price: int = sell_price
			btn_sell.pressed.connect(func():
				if GameManager.player_data.remove_cargo(_item_id, 1):
					GameManager.add_credits(_sell_price)
					EventBus.item_sold.emit(DataManager.get_item(_item_id), 1, _sell_price)
					AudioManager.play_sfx("res://assets/kenney_digital-audio/Audio/pepSound2.ogg")
					_switch_tab("mercado")
					_update_player_info()
			)
			hbox.add_child(btn_sell)
			content_container.add_child(hbox)


# ==================== CANTINA ====================

func _build_cantina_ui() -> void:
	var title := Label.new()
	title.text = "CANTINA - Tripulación y Rumores"
	title.add_theme_font_size_override("font_size", 22)
	content_container.add_child(title)

	content_container.add_child(HSeparator.new())

	# Current crew
	var crew_title := Label.new()
	crew_title.text = "Tu Tripulación (%d / %d)" % [
		GameManager.player_data.crew.size(),
		GameManager.player_data.ship.crew_max
	]
	crew_title.add_theme_font_size_override("font_size", 18)
	content_container.add_child(crew_title)

	if GameManager.player_data.crew.is_empty():
		var empty := Label.new()
		empty.text = "No tienes tripulantes."
		content_container.add_child(empty)
	else:
		for member in GameManager.player_data.crew:
			var crew: CrewData = member
			var hbox := HBoxContainer.new()

			var info := Label.new()
			info.text = "%s - %s Nv.%d (Moral: %.0f%%)" % [
				crew.nombre, crew.get_role_name(), crew.level, crew.morale
			]
			info.custom_minimum_size = Vector2(400, 0)
			hbox.add_child(info)

			var btn_fire := Button.new()
			btn_fire.text = "Despedir"
			btn_fire.custom_minimum_size = Vector2(100, 30)
			var _crew := crew
			btn_fire.pressed.connect(func():
				GameManager.player_data.crew.erase(_crew)
				EventBus.crew_fired.emit(_crew)
				AudioManager.play_sfx("res://assets/kenney_digital-audio/Audio/lowDown.ogg")
				_switch_tab("cantina")
			)
			hbox.add_child(btn_fire)
			content_container.add_child(hbox)

	content_container.add_child(HSeparator.new())

	# Recruit
	var recruit_title := Label.new()
	recruit_title.text = "Disponibles para Contratar"
	recruit_title.add_theme_font_size_override("font_size", 18)
	content_container.add_child(recruit_title)

	# Generate random recruits
	var can_hire: bool = GameManager.player_data.crew.size() < GameManager.player_data.ship.crew_max
	for i in randi_range(2, 5):
		var recruit := _generate_random_crew()
		var hbox := HBoxContainer.new()

		var info := RichTextLabel.new()
		info.bbcode_enabled = true
		info.fit_content = true
		info.custom_minimum_size = Vector2(400, 40)
		info.text = "[b]%s[/b] - %s Nv.%d | %d CR" % [
			recruit.nombre, recruit.get_role_name(), recruit.level, recruit.hire_cost
		]
		hbox.add_child(info)

		var btn_hire := Button.new()
		btn_hire.text = "Contratar"
		btn_hire.custom_minimum_size = Vector2(100, 30)
		btn_hire.disabled = not can_hire or GameManager.player_data.credits < recruit.hire_cost
		var _recruit := recruit
		btn_hire.pressed.connect(func():
			if GameManager.spend_credits(_recruit.hire_cost):
				GameManager.player_data.crew.append(_recruit)
				EventBus.crew_hired.emit(_recruit)
				AudioManager.play_sfx("res://assets/kenney_digital-audio/Audio/powerUp1.ogg")
				_switch_tab("cantina")
				_update_player_info()
		)
		hbox.add_child(btn_hire)
		content_container.add_child(hbox)


func _generate_random_crew() -> CrewData:
	var names := ["Rex", "Luna", "Kira", "Dax", "Nova", "Zion", "Vex", "Sora",
		"Kai", "Mira", "Orion", "Lyra", "Jace", "Nyx", "Cass", "Rune",
		"Thane", "Zara", "Blaze", "Echo", "Ash", "Fern", "Jade", "Pike"]
	var surnames := ["Volkov", "Chen", "Drake", "Reyes", "Okafor", "Singh",
		"Torres", "Kim", "Larsen", "Petrov", "Nakamura", "Hassan", "Rivera"]

	var crew := CrewData.new()
	crew.id = "crew_%d" % randi()
	crew.nombre = "%s %s" % [names[randi() % names.size()], surnames[randi() % surnames.size()]]
	crew.role = randi() % 10 as CrewData.Role
	crew.level = randi_range(1, 5)
	crew.portrait_index = randi_range(1, 18)
	crew.hire_cost = 100 + crew.level * 80 + randi_range(-30, 50)
	crew.salary = 20 + crew.level * 15
	crew.morale = randf_range(50, 90)
	crew.loyalty = randf_range(30, 70)

	# Randomize stats with bias toward role
	for stat in ["combat", "engineering", "science", "diplomacy", "stealth",
				"medicine", "piloting", "navigation"]:
		crew.set(stat, randi_range(10, 40) + crew.level * 5)

	# Boost primary stat
	match crew.role:
		CrewData.Role.PILOTO: crew.piloting += 20
		CrewData.Role.ARTILLERO: crew.combat += 20
		CrewData.Role.INGENIERO: crew.engineering += 20
		CrewData.Role.MEDICO: crew.medicine += 20
		CrewData.Role.NAVEGANTE: crew.navigation += 20
		CrewData.Role.CIENTIFICO: crew.science += 20
		CrewData.Role.MERCENARIO: crew.combat += 25
		CrewData.Role.HACKER: crew.stealth += 20
		CrewData.Role.COCINERO: crew.diplomacy += 15
		CrewData.Role.DIPLOMATICO: crew.diplomacy += 20

	# Random traits
	var all_traits := ["Veterano", "Paranoico", "Optimista", "Tacaño", "Valiente",
		"Cobarde", "Leal", "Rebelde", "Genio", "Torpe", "Carismático", "Solitario"]
	var trait_count := randi_range(0, 2)
	for _i in trait_count:
		var t: String = all_traits[randi() % all_traits.size()]
		if t not in crew.traits:
			crew.traits.append(t)

	return crew


# ==================== MISSIONS ====================

func _build_missions_ui() -> void:
	var title := Label.new()
	title.text = "TABLÓN DE MISIONES"
	title.add_theme_font_size_override("font_size", 22)
	content_container.add_child(title)

	content_container.add_child(HSeparator.new())

	# Active missions
	if not GameManager.player_data.active_missions.is_empty():
		var active_title := Label.new()
		active_title.text = "Misiones Activas"
		active_title.add_theme_font_size_override("font_size", 18)
		content_container.add_child(active_title)

		for mission in GameManager.player_data.active_missions:
			var m: MissionData = mission
			var info := RichTextLabel.new()
			info.bbcode_enabled = true
			info.fit_content = true
			info.text = "[b]%s[/b] (%s)\n%s\n%s" % [
				m.titulo, m.get_type_name(), m.description, m.get_progress_text()
			]
			content_container.add_child(info)

		content_container.add_child(HSeparator.new())

	# Available missions
	var avail_title := Label.new()
	avail_title.text = "Misiones Disponibles"
	avail_title.add_theme_font_size_override("font_size", 18)
	content_container.add_child(avail_title)

	var missions := _generate_random_missions()
	if missions.is_empty():
		var empty := Label.new()
		empty.text = "No hay misiones disponibles en este momento."
		content_container.add_child(empty)
	else:
		for mission in missions:
			var m: MissionData = mission
			var vbox := VBoxContainer.new()
			var info := RichTextLabel.new()
			info.bbcode_enabled = true
			info.fit_content = true
			info.text = "[b]%s[/b] - %s | Dificultad: %d\n%s\n[color=#ffcc66]Recompensa: %d CR, %d XP[/color]" % [
				m.titulo, m.get_type_name(), m.difficulty, m.description, m.reward_credits, m.reward_xp
			]
			vbox.add_child(info)

			var btn_accept := Button.new()
			btn_accept.text = "Aceptar Misión"
			btn_accept.custom_minimum_size = Vector2(200, 35)
			var _mission := m
			btn_accept.pressed.connect(func():
				_mission.status = MissionData.MissionStatus.ACTIVE
				_mission.accepted_at_hour = GameManager.game_time_hours
				GameManager.player_data.active_missions.append(_mission)
				EventBus.mission_accepted.emit(_mission)
				AudioManager.play_sfx("res://assets/kenney_digital-audio/Audio/powerUp7.ogg")
				_switch_tab("misiones")
			)
			vbox.add_child(btn_accept)
			vbox.add_child(HSeparator.new())
			content_container.add_child(vbox)


func _generate_random_missions() -> Array[MissionData]:
	var result: Array[MissionData] = []
	var sys := DataManager.get_system(GameManager.current_system_id)
	if not sys:
		return result

	var templates := [
		{"type": MissionData.MissionType.TRANSPORTE, "titulo": "Entrega a %s",
		 "desc": "Transporta suministros al sistema %s.", "obj_type": "reach"},
		{"type": MissionData.MissionType.BOUNTY, "titulo": "Caza de recompensas",
		 "desc": "Elimina %d naves hostiles en la zona.", "obj_type": "kill"},
		{"type": MissionData.MissionType.EXPLORACION, "titulo": "Explorar %s",
		 "desc": "Viaja al sistema %s y escanea sus planetas.", "obj_type": "reach"},
		{"type": MissionData.MissionType.MINERIA, "titulo": "Contrato minero",
		 "desc": "Recolecta %d unidades de %s.", "obj_type": "collect"},
		{"type": MissionData.MissionType.ESCOLTA, "titulo": "Escolta comercial",
		 "desc": "Protege una nave mercante hasta %s.", "obj_type": "reach"},
	]

	var count := randi_range(2, 4)
	for i in count:
		var template: Dictionary = templates[randi() % templates.size()]
		var mission := MissionData.new()
		mission.id = "proc_%d_%d" % [GameManager.game_time_hours, i]
		mission.mission_type = template.type
		mission.difficulty = randi_range(1, mini(5, GameManager.player_data.level + 2))
		mission.origin_system = GameManager.current_system_id
		mission.is_procedural = true

		# Pick target system
		var target_sys_id := ""
		if sys.connections.size() > 0:
			target_sys_id = sys.connections[randi() % sys.connections.size()]
		var target := DataManager.get_system(target_sys_id)
		var target_name := target.nombre if target else "desconocido"

		match template.type:
			MissionData.MissionType.TRANSPORTE:
				mission.titulo = template.titulo % target_name
				mission.description = template.desc % target_name
				mission.target_system = target_sys_id
				mission.objectives = [{"type": "reach", "target": target_sys_id, "quantity": 1, "current": 0, "done": false}]
			MissionData.MissionType.BOUNTY:
				var kill_count := randi_range(2, 5) * mission.difficulty
				mission.titulo = template.titulo
				mission.description = template.desc % kill_count
				mission.objectives = [{"type": "kill", "target": "enemies", "quantity": kill_count, "current": 0, "done": false}]
			MissionData.MissionType.EXPLORACION:
				mission.titulo = template.titulo % target_name
				mission.description = template.desc % target_name
				mission.target_system = target_sys_id
				mission.objectives = [{"type": "reach", "target": target_sys_id, "quantity": 1, "current": 0, "done": false}]
			MissionData.MissionType.MINERIA:
				var resources := ["hierro", "cobre", "titanio", "cristal_energia"]
				var res_id: String = resources[randi() % resources.size()]
				var res_item := DataManager.get_item(res_id)
				var qty := randi_range(3, 8) * mission.difficulty
				mission.titulo = template.titulo
				mission.description = template.desc % [qty, res_item.nombre if res_item else res_id]
				mission.objectives = [{"type": "collect", "target": res_id, "quantity": qty, "current": 0, "done": false}]
			MissionData.MissionType.ESCOLTA:
				mission.titulo = template.titulo
				mission.description = template.desc % target_name
				mission.target_system = target_sys_id
				mission.objectives = [{"type": "reach", "target": target_sys_id, "quantity": 1, "current": 0, "done": false}]

		mission.reward_credits = int((200 + mission.difficulty * 150) * randi_range(8, 12) / 10.0)
		mission.reward_xp = 50 + mission.difficulty * 40
		mission.time_limit_hours = randi_range(20, 100)

		result.append(mission)

	return result


# ==================== HELPERS ====================

func _update_player_info() -> void:
	player_credits.text = "%d CR" % GameManager.player_data.credits
	player_fuel.text = "Fuel: %.0f" % GameManager.player_data.ship.fuel


func _on_salir() -> void:
	AudioManager.play_sfx("res://assets/kenney_sci-fi-sounds/Audio/doorClose_000.ogg")
	GameManager.current_station_id = ""
	EventBus.player_undocked.emit()
	SceneManager.change_scene("res://scenes/star_system/star_system.tscn")


func _get_class_name(ship_class: ShipData.ShipClass) -> String:
	match ship_class:
		ShipData.ShipClass.LANZADERA: return "Lanzadera"
		ShipData.ShipClass.FRAGATA: return "Fragata"
		ShipData.ShipClass.CARGUERO: return "Carguero"
		ShipData.ShipClass.CRUCERO: return "Crucero"
		ShipData.ShipClass.MINERO: return "Minero"
		ShipData.ShipClass.INTERCEPTOR: return "Interceptor"
		ShipData.ShipClass.ACORAZADO: return "Acorazado"
		ShipData.ShipClass.PORTANAVES: return "Portanaves"
		ShipData.ShipClass.FURTIVA: return "Furtiva"
	return "Desconocido"


# ==================== SHIPYARD ====================

func _build_shipyard_ui() -> void:
	var title := Label.new()
	title.text = "ASTILLERO - Compra y Venta de Naves"
	title.add_theme_font_size_override("font_size", 22)
	content_container.add_child(title)
	content_container.add_child(HSeparator.new())

	var current_ship: ShipData = GameManager.player_data.ship
	var current_info := RichTextLabel.new()
	current_info.bbcode_enabled = true
	current_info.fit_content = true
	current_info.text = "[b]Nave Actual: %s[/b] (%s)\nHP: %.0f | Escudo: %.0f | Velocidad: %.0f\nArmas: %d | Cargo: %d | Tripulación: %d\nValor de intercambio: %d CR" % [
		current_ship.nombre, _get_class_name(current_ship.ship_class),
		current_ship.hp_max, current_ship.shield_max, current_ship.speed_max,
		current_ship.weapon_slots, current_ship.cargo_capacity, current_ship.crew_max,
		int(current_ship.base_price * 0.6)
	]
	content_container.add_child(current_info)
	content_container.add_child(HSeparator.new())

	var avail_label := Label.new()
	avail_label.text = "Naves Disponibles"
	avail_label.add_theme_font_size_override("font_size", 18)
	content_container.add_child(avail_label)

	for ship_id in DataManager.ship_templates:
		var ship: ShipData = DataManager.ship_templates[ship_id]
		if ship.id == current_ship.id:
			continue

		var trade_in: int = int(current_ship.base_price * 0.6)
		var net_cost: int = maxi(0, ship.base_price - trade_in)

		var vbox := VBoxContainer.new()
		var info := RichTextLabel.new()
		info.bbcode_enabled = true
		info.fit_content = true
		info.custom_minimum_size = Vector2(0, 80)
		info.text = "[b]%s[/b] (%s) — %d CR (neto: %d CR)\nHP: %.0f | Escudo: %.0f | Vel: %.0f | Armas: %d | Cargo: %d | Crew: %d" % [
			ship.nombre, _get_class_name(ship.ship_class), ship.base_price, net_cost,
			ship.hp_max, ship.shield_max, ship.speed_max,
			ship.weapon_slots, ship.cargo_capacity, ship.crew_max
		]
		vbox.add_child(info)

		var btn := Button.new()
		btn.text = "Comprar (%d CR)" % net_cost
		btn.custom_minimum_size = Vector2(200, 35)
		btn.disabled = GameManager.player_data.credits < net_cost
		var _ship_id: String = ship_id
		var _net_cost: int = net_cost
		btn.pressed.connect(func():
			if GameManager.spend_credits(_net_cost):
				var new_ship: ShipData = DataManager.ship_templates[_ship_id].duplicate()
				new_ship.hp = new_ship.hp_max
				new_ship.shield = new_ship.shield_max
				new_ship.energy = new_ship.energy_max
				new_ship.fuel = new_ship.fuel_max
				GameManager.player_data.ship = new_ship
				AudioManager.play_sfx("res://assets/kenney_digital-audio/Audio/powerUp7.ogg")
				EventBus.notification_requested.emit("¡Nueva nave: %s!" % new_ship.nombre, "success")
				_switch_tab("astillero")
				_update_player_info()
		)
		vbox.add_child(btn)
		vbox.add_child(HSeparator.new())
		content_container.add_child(vbox)


# ==================== CRAFTING ====================

func _build_crafting_ui() -> void:
	var title := Label.new()
	title.text = "FABRICACIÓN - Crear Items"
	title.add_theme_font_size_override("font_size", 22)
	content_container.add_child(title)
	content_container.add_child(HSeparator.new())

	if not has_node("/root/CraftingSystem"):
		# CraftingSystem not loaded as autoload, instantiate inline
		var CraftScript: GDScript = load("res://scripts/systems/crafting_system.gd") as GDScript
		if not CraftScript:
			var lbl := Label.new()
			lbl.text = "Sistema de fabricación no disponible."
			content_container.add_child(lbl)
			return

	# Show known blueprints (for now show all from DataManager concept)
	var recipes := [
		{"id": "repair_adv", "name": "Kit Reparación Avanzado", "ingredients": {"hierro": 3, "cobre": 2}, "result": "repair_kit", "qty": 3},
		{"id": "shield_craft", "name": "Amplificador Escudo", "ingredients": {"cristal_energia": 2, "titanio": 1}, "result": "shield_booster", "qty": 2},
		{"id": "emp_craft", "name": "Granada EMP", "ingredients": {"cobre": 3, "electronicos": 1}, "result": "emp_grenade", "qty": 2},
		{"id": "fuel_craft", "name": "Celdas de Combustible", "ingredients": {"gases_nobles": 2, "agua": 1}, "result": "fuel_cell", "qty": 5},
		{"id": "medkit_craft", "name": "Botiquín Avanzado", "ingredients": {"polimeros": 2, "agua": 1}, "result": "medkit", "qty": 3},
	]

	for recipe in recipes:
		var r: Dictionary = recipe
		var vbox := VBoxContainer.new()

		var ingredients_text := ""
		var can_craft := true
		for ing_id in r.ingredients:
			var ing_item: ItemData = DataManager.get_item(ing_id)
			var needed: int = r.ingredients[ing_id]
			var have: int = GameManager.player_data.cargo.get(ing_id, 0)
			var color := "green" if have >= needed else "red"
			if have < needed:
				can_craft = false
			ingredients_text += "[color=%s]%s: %d/%d[/color]  " % [
				color, ing_item.nombre if ing_item else ing_id, have, needed
			]

		var result_item: ItemData = DataManager.get_item(r.result)
		var result_name: String = result_item.nombre if result_item else r.result

		var info := RichTextLabel.new()
		info.bbcode_enabled = true
		info.fit_content = true
		info.text = "[b]%s[/b] → %s x%d\n%s" % [r.name, result_name, r.qty, ingredients_text]
		vbox.add_child(info)

		var btn := Button.new()
		btn.text = "Fabricar"
		btn.custom_minimum_size = Vector2(150, 35)
		btn.disabled = not can_craft
		var _recipe := r
		btn.pressed.connect(func():
			# Consume ingredients
			for ing_id in _recipe.ingredients:
				GameManager.player_data.remove_cargo(ing_id, _recipe.ingredients[ing_id])
			# Add result
			GameManager.player_data.add_cargo(_recipe.result, _recipe.qty)
			AudioManager.play_sfx("res://assets/kenney_digital-audio/Audio/powerUp3.ogg")
			EventBus.notification_requested.emit("Fabricado: %s x%d" % [_recipe.name, _recipe.qty], "loot")
			_switch_tab("crafting")
			_update_player_info()
		)
		vbox.add_child(btn)
		vbox.add_child(HSeparator.new())
		content_container.add_child(vbox)


# ==================== SAVE ====================

func _build_save_ui() -> void:
	var title := Label.new()
	title.text = "GUARDAR PARTIDA"
	title.add_theme_font_size_override("font_size", 22)
	content_container.add_child(title)
	content_container.add_child(HSeparator.new())

	for slot in 5:
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 16)

		var info: Dictionary = GameManager.get_save_info(slot)
		var has_save: bool = not info.is_empty()

		var slot_label := Label.new()
		slot_label.text = "Slot %d:" % (slot + 1)
		slot_label.custom_minimum_size = Vector2(80, 0)
		hbox.add_child(slot_label)

		var details := Label.new()
		details.custom_minimum_size = Vector2(300, 0)
		if has_save:
			details.text = "Sistema: %s | Tiempo: %dh | v%s" % [
				info.get("system", "???"), info.get("time", 0), info.get("version", "?")
			]
		else:
			details.text = "- Vacío -"
			details.add_theme_color_override("font_color", Color(0.4, 0.4, 0.5))
		hbox.add_child(details)

		var btn := Button.new()
		btn.text = "Guardar"
		btn.custom_minimum_size = Vector2(120, 35)
		var _slot := slot
		btn.pressed.connect(func():
			if GameManager.save_game(_slot):
				AudioManager.play_sfx("res://assets/kenney_digital-audio/Audio/powerUp7.ogg")
				EventBus.notification_requested.emit("Guardado en Slot %d" % (_slot + 1), "success")
				_switch_tab("guardar")
		)
		hbox.add_child(btn)

		if has_save:
			var btn_del := Button.new()
			btn_del.text = "Borrar"
			btn_del.custom_minimum_size = Vector2(80, 35)
			var _slot2 := slot
			btn_del.pressed.connect(func():
				GameManager.delete_save(_slot2)
				_switch_tab("guardar")
			)
			hbox.add_child(btn_del)

		content_container.add_child(hbox)
