## Shipyard UI — programmatically built panel for buying/exchanging ships.
## Called from station.gd via build_ui(container).
extends RefCounted

var _container: VBoxContainer
var _comparison_container: VBoxContainer
var _selected_ship_id: String = ""


func build_ui(container: VBoxContainer) -> void:
	_container = container
	_selected_ship_id = ""

	# Title
	var title := Label.new()
	title.text = "ASTILLERO - Compra de Naves"
	title.add_theme_font_size_override("font_size", 22)
	_container.add_child(title)

	_container.add_child(HSeparator.new())

	# Current ship summary
	var player: PlayerData = GameManager.player_data
	var current_ship: ShipData = player.ship
	var current_info := RichTextLabel.new()
	current_info.bbcode_enabled = true
	current_info.fit_content = true
	current_info.text = "[b]Tu nave actual:[/b] %s (%s)" % [
		current_ship.nombre, _get_class_name(current_ship.ship_class)
	]
	current_info.text += "  |  Valor de intercambio: [color=#ffcc66]%d CR[/color]" % _get_trade_in_value(current_ship)
	_container.add_child(current_info)

	_container.add_child(HSeparator.new())

	# Ship list header
	var list_header := Label.new()
	list_header.text = "Naves Disponibles"
	list_header.add_theme_font_size_override("font_size", 18)
	_container.add_child(list_header)

	# Build ship list
	var available_ships: Array[ShipData] = _get_available_ships()
	if available_ships.is_empty():
		var empty := Label.new()
		empty.text = "No hay naves disponibles para tu nivel de reputacion."
		empty.add_theme_color_override("font_color", Color(0.6, 0.6, 0.7))
		_container.add_child(empty)
	else:
		for ship_template: ShipData in available_ships:
			_build_ship_row(ship_template, current_ship, player)

	_container.add_child(HSeparator.new())

	# Comparison section (filled when a ship is selected)
	var comp_label := Label.new()
	comp_label.text = "Comparacion de Naves"
	comp_label.add_theme_font_size_override("font_size", 18)
	_container.add_child(comp_label)

	_comparison_container = VBoxContainer.new()
	_container.add_child(_comparison_container)

	var hint := Label.new()
	hint.text = "Selecciona una nave para ver la comparacion."
	hint.add_theme_color_override("font_color", Color(0.5, 0.5, 0.6))
	_comparison_container.add_child(hint)


# ---------- Ship list ----------


func _build_ship_row(ship_template: ShipData, current_ship: ShipData, player: PlayerData) -> void:
	var hbox := HBoxContainer.new()

	# Name and class
	var name_lbl := Label.new()
	name_lbl.text = "%s (%s)" % [ship_template.nombre, _get_class_name(ship_template.ship_class)]
	name_lbl.custom_minimum_size = Vector2(250, 0)
	hbox.add_child(name_lbl)

	# Price
	var net_cost: int = _get_net_cost(ship_template, current_ship)
	var price_lbl := Label.new()
	price_lbl.text = "%d CR" % ship_template.base_price
	price_lbl.custom_minimum_size = Vector2(100, 0)
	hbox.add_child(price_lbl)

	# Net cost after trade-in
	var net_lbl := Label.new()
	net_lbl.text = "(Neto: %d CR)" % net_cost
	net_lbl.custom_minimum_size = Vector2(120, 0)
	if net_cost <= 0:
		net_lbl.add_theme_color_override("font_color", Color(0.4, 1.0, 0.4))
	hbox.add_child(net_lbl)

	# Compare button
	var btn_compare := Button.new()
	btn_compare.text = "Comparar"
	btn_compare.custom_minimum_size = Vector2(90, 30)
	var _ship_id: String = ship_template.id
	btn_compare.pressed.connect(func() -> void:
		_selected_ship_id = _ship_id
		_show_comparison(current_ship, ship_template)
	)
	hbox.add_child(btn_compare)

	# Buy button
	var btn_buy := Button.new()
	btn_buy.text = "Comprar"
	btn_buy.custom_minimum_size = Vector2(90, 30)
	var can_afford: bool = player.credits >= net_cost
	var is_same_ship: bool = ship_template.id == current_ship.id
	btn_buy.disabled = not can_afford or is_same_ship
	if is_same_ship:
		btn_buy.text = "Actual"
	btn_buy.pressed.connect(func() -> void:
		_buy_ship(ship_template)
	)
	hbox.add_child(btn_buy)

	_container.add_child(hbox)


# ---------- Comparison ----------


func _show_comparison(current: ShipData, candidate: ShipData) -> void:
	# Clear old comparison
	for child: Node in _comparison_container.get_children():
		child.queue_free()

	var rtl := RichTextLabel.new()
	rtl.bbcode_enabled = true
	rtl.fit_content = true
	rtl.custom_minimum_size = Vector2(0, 200)

	var text: String = "[table=3]"
	text += "[cell][b]Estadistica[/b][/cell][cell][b]%s[/b][/cell][cell][b]%s[/b][/cell]" % [current.nombre, candidate.nombre]

	text += _comparison_row("Casco", current.hp_max, candidate.hp_max)
	text += _comparison_row("Blindaje", current.armor, candidate.armor)
	text += _comparison_row("Escudo", current.shield_max, candidate.shield_max)
	text += _comparison_row("Regen Escudo", current.shield_regen, candidate.shield_regen)
	text += _comparison_row("Velocidad", current.speed_max, candidate.speed_max)
	text += _comparison_row("Aceleracion", current.acceleration, candidate.acceleration)
	text += _comparison_row("Rotacion", current.rotation_speed, candidate.rotation_speed)
	text += _comparison_row("Energia", current.energy_max, candidate.energy_max)
	text += _comparison_row("Regen Energia", current.energy_regen, candidate.energy_regen)
	text += _comparison_row("Combustible", current.fuel_max, candidate.fuel_max)
	text += _comparison_row_int("Slots Armas", current.weapon_slots, candidate.weapon_slots)
	text += _comparison_row_int("Slots Sistemas", current.system_slots, candidate.system_slots)
	text += _comparison_row_int("Carga", current.cargo_capacity, candidate.cargo_capacity)
	text += _comparison_row_int("Tripulacion", current.crew_max, candidate.crew_max)

	text += "[/table]"
	rtl.text = text
	_comparison_container.add_child(rtl)


func _comparison_row(stat_name: String, current_val: float, candidate_val: float) -> String:
	var diff: float = candidate_val - current_val
	var color: String = "#ffffff"
	var arrow: String = ""
	if diff > 0.01:
		color = "#66ff66"
		arrow = " +"
	elif diff < -0.01:
		color = "#ff6666"
		arrow = " "
	return "[cell]%s[/cell][cell]%.0f[/cell][cell][color=%s]%.0f%s%.0f[/color][/cell]" % [
		stat_name, current_val, color, candidate_val, arrow, absf(diff)
	]


func _comparison_row_int(stat_name: String, current_val: int, candidate_val: int) -> String:
	var diff: int = candidate_val - current_val
	var color: String = "#ffffff"
	var arrow: String = ""
	if diff > 0:
		color = "#66ff66"
		arrow = " +"
	elif diff < 0:
		color = "#ff6666"
		arrow = " "
	return "[cell]%s[/cell][cell]%d[/cell][cell][color=%s]%d%s%d[/color][/cell]" % [
		stat_name, current_val, color, candidate_val, arrow, absi(diff)
	]


# ---------- Purchase ----------


func _buy_ship(new_template: ShipData) -> void:
	var player: PlayerData = GameManager.player_data
	if player == null:
		return
	var current_ship: ShipData = player.ship
	var net_cost: int = _get_net_cost(new_template, current_ship)

	if player.credits < net_cost:
		EventBus.notification_requested.emit("Creditos insuficientes.", "warning")
		return

	# Check cargo capacity — warn if new ship has less space
	var cargo_used: int = player.get_cargo_space_used()
	if cargo_used > new_template.cargo_capacity:
		EventBus.notification_requested.emit(
			"Demasiado cargo! Vende items primero (tienes %d, la nave tiene %d)." % [
				cargo_used, new_template.cargo_capacity
			], "warning"
		)
		return

	# Spend credits (net cost can be negative if trade-in exceeds purchase)
	if net_cost > 0:
		if not GameManager.spend_credits(net_cost):
			return
	else:
		GameManager.add_credits(-net_cost)

	# Transfer weapons that still fit
	var old_weapons: Array[Resource] = current_ship.weapons.duplicate()

	# Build the new ship from template
	var new_ship := ShipData.new()
	new_ship.id = new_template.id
	new_ship.nombre = new_template.nombre
	new_ship.ship_class = new_template.ship_class
	new_ship.sprite_path = new_template.sprite_path
	new_ship.hp = new_template.hp_max
	new_ship.hp_max = new_template.hp_max
	new_ship.armor = new_template.armor
	new_ship.shield = new_template.shield_max
	new_ship.shield_max = new_template.shield_max
	new_ship.shield_regen = new_template.shield_regen
	new_ship.speed_max = new_template.speed_max
	new_ship.acceleration = new_template.acceleration
	new_ship.rotation_speed = new_template.rotation_speed
	new_ship.energy = new_template.energy_max
	new_ship.energy_max = new_template.energy_max
	new_ship.energy_regen = new_template.energy_regen
	new_ship.fuel = new_template.fuel_max
	new_ship.fuel_max = new_template.fuel_max
	new_ship.weapon_slots = new_template.weapon_slots
	new_ship.system_slots = new_template.system_slots
	new_ship.cargo_capacity = new_template.cargo_capacity
	new_ship.crew_max = new_template.crew_max
	new_ship.base_price = new_template.base_price
	new_ship.repair_cost_per_hp = new_template.repair_cost_per_hp

	# Transfer weapons (up to new slot count)
	var transfer_count: int = mini(old_weapons.size(), new_ship.weapon_slots)
	for i: int in range(transfer_count):
		new_ship.weapons.append(old_weapons[i])

	player.ship = new_ship

	# Trim crew if new ship has fewer slots
	while player.crew.size() > new_ship.crew_max:
		var dismissed: Resource = player.crew.pop_back()
		EventBus.crew_fired.emit(dismissed)

	AudioManager.play_sfx("res://assets/kenney_digital-audio/Audio/powerUp11.ogg")
	EventBus.notification_requested.emit(
		"Nave adquirida: %s" % new_ship.nombre, "info"
	)
	EventBus.player_credits_changed.emit(player.credits)

	# Rebuild UI to reflect changes
	_rebuild_ui()


func _rebuild_ui() -> void:
	for child: Node in _container.get_children():
		child.queue_free()
	# Defer the rebuild so freed nodes are gone
	_container.call_deferred("add_child", _create_rebuild_timer())


func _create_rebuild_timer() -> Timer:
	var timer := Timer.new()
	timer.wait_time = 0.05
	timer.one_shot = true
	timer.autostart = true
	timer.timeout.connect(func() -> void:
		timer.queue_free()
		build_ui(_container)
	)
	return timer


# ---------- Helpers ----------


func _get_available_ships() -> Array[ShipData]:
	var result: Array[ShipData] = []
	var player: PlayerData = GameManager.player_data
	if player == null:
		return result

	# Determine faction of the current station to gate high-end ships
	var station_faction: String = ""
	var sys: StarSystemData = DataManager.get_system(GameManager.current_system_id)
	if sys:
		for s: Dictionary in sys.stations:
			if str(s.get("id", "")) == GameManager.current_station_id:
				station_faction = str(s.get("faction", ""))
				break

	var faction_rep: int = 0
	if station_faction != "":
		faction_rep = int(player.faction_reputations.get(station_faction, 0))

	for ship_id: String in DataManager.ship_templates:
		var ship: ShipData = DataManager.ship_templates[ship_id] as ShipData
		if ship == null:
			continue
		# Skip player's current ship model
		if ship.id == player.ship.id:
			continue
		# Filter by price tier gated to reputation
		# Cheap ships (< 15000): always available
		# Mid ships (15000-40000): require reputation >= 0 (Neutral)
		# Expensive ships (> 40000): require reputation >= 20 (Respected)
		if ship.base_price > 40000 and faction_rep < 20:
			continue
		if ship.base_price > 15000 and faction_rep < 0:
			continue
		result.append(ship)

	# Sort by price
	result.sort_custom(func(a: ShipData, b: ShipData) -> bool:
		return a.base_price < b.base_price
	)
	return result


func _get_trade_in_value(ship: ShipData) -> int:
	# 60% of base price
	return int(ship.base_price * 0.6)


func _get_net_cost(new_ship: ShipData, current_ship: ShipData) -> int:
	return new_ship.base_price - _get_trade_in_value(current_ship)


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
