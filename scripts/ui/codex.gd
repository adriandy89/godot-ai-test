## Codex/Journal — auto-filled encyclopedia of game knowledge.
extends Control

var _entries: Dictionary = {}  # category -> Array[{id, title, text, discovered}]
var _container: VBoxContainer
var _content_label: RichTextLabel
var _current_category := ""


func _ready() -> void:
	_init_entries()
	_build_ui()


func _init_entries() -> void:
	# Systems
	_entries["Sistemas"] = []
	for sys_id in DataManager.galaxy:
		var sys: StarSystemData = DataManager.galaxy[sys_id]
		var discovered: bool = sys_id in GameManager.player_data.discovered_systems
		_entries["Sistemas"].append({
			"id": sys_id, "title": sys.nombre if discovered else "???",
			"text": _format_system(sys) if discovered else "Sistema no descubierto.",
			"discovered": discovered,
		})

	# Factions
	_entries["Facciones"] = []
	for fac_id in DataManager.factions:
		var fac: FactionData = DataManager.factions[fac_id]
		var rep: int = GameManager.player_data.faction_reputations.get(fac_id, 0)
		_entries["Facciones"].append({
			"id": fac_id, "title": fac.nombre,
			"text": "[b]%s[/b]\n%s\n\nReputación: %d (%s)\nAgresividad: %.0f%%\nComercio: %.0f%%" % [
				fac.nombre, fac.description, rep, fac.get_rank_name(),
				fac.aggressiveness * 100, fac.trade_willingness * 100
			],
			"discovered": true,
		})

	# Ships
	_entries["Naves"] = []
	for ship_id in DataManager.ship_templates:
		var ship: ShipData = DataManager.ship_templates[ship_id]
		_entries["Naves"].append({
			"id": ship_id, "title": ship.nombre,
			"text": "[b]%s[/b]\nHP: %.0f | Escudo: %.0f | Velocidad: %.0f\nArmas: %d | Cargo: %d | Tripulación: %d\nPrecio: %d CR" % [
				ship.nombre, ship.hp_max, ship.shield_max, ship.speed_max,
				ship.weapon_slots, ship.cargo_capacity, ship.crew_max, ship.base_price
			],
			"discovered": true,
		})

	# Items
	_entries["Items"] = []
	for item_id in DataManager.items:
		var item: ItemData = DataManager.items[item_id]
		_entries["Items"].append({
			"id": item_id, "title": item.nombre,
			"text": "[b]%s[/b] (%s)\n%s\nPrecio base: %d CR" % [
				item.nombre, item.get_category_name(), item.description, item.base_price
			],
			"discovered": true,
		})

	# Weapons
	_entries["Armas"] = []
	for w_id in DataManager.weapon_templates:
		var w: WeaponData = DataManager.weapon_templates[w_id]
		_entries["Armas"].append({
			"id": w_id, "title": w.nombre,
			"text": "[b]%s[/b] (%s)\nDaño: %.0f | Cadencia: %.2fs | Alcance: %.0f\nDPS: %.1f | Precio: %d CR" % [
				w.nombre, w.get_type_name(), w.damage, w.fire_rate,
				w.range_distance, w.get_dps(), w.base_price
			],
			"discovered": true,
		})


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.02, 0.06, 0.95)
	bg.set_anchors_preset(PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 40)
	margin.add_theme_constant_override("margin_right", 40)
	margin.add_theme_constant_override("margin_top", 30)
	margin.add_theme_constant_override("margin_bottom", 30)
	add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 20)
	margin.add_child(hbox)

	# Left sidebar - categories
	var sidebar := VBoxContainer.new()
	sidebar.custom_minimum_size = Vector2(200, 0)
	sidebar.add_theme_constant_override("separation", 8)

	var title := Label.new()
	title.text = "CÓDEX"
	title.add_theme_font_size_override("font_size", 28)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sidebar.add_child(title)
	sidebar.add_child(HSeparator.new())

	for category in _entries:
		var btn := Button.new()
		btn.text = "%s (%d)" % [category, _entries[category].size()]
		btn.custom_minimum_size = Vector2(0, 40)
		var cat: String = category
		btn.pressed.connect(func(): _show_category(cat))
		sidebar.add_child(btn)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sidebar.add_child(spacer)

	var btn_close := Button.new()
	btn_close.text = "CERRAR"
	btn_close.custom_minimum_size = Vector2(0, 40)
	btn_close.pressed.connect(func(): visible = false)
	sidebar.add_child(btn_close)

	hbox.add_child(sidebar)

	# Right content
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 8)

	_container = VBoxContainer.new()
	_container.add_theme_constant_override("separation", 4)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	_content_label = RichTextLabel.new()
	_content_label.bbcode_enabled = true
	_content_label.fit_content = true
	_content_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	scroll.add_child(_container)
	content.add_child(scroll)
	hbox.add_child(content)


func _show_category(category: String) -> void:
	_current_category = category
	for child in _container.get_children():
		child.queue_free()

	var cat_title := Label.new()
	cat_title.text = category.to_upper()
	cat_title.add_theme_font_size_override("font_size", 22)
	_container.add_child(cat_title)
	_container.add_child(HSeparator.new())

	for entry in _entries.get(category, []):
		var ent: Dictionary = entry
		var panel := PanelContainer.new()
		var lbl := RichTextLabel.new()
		lbl.bbcode_enabled = true
		lbl.fit_content = true
		lbl.custom_minimum_size = Vector2(0, 60)
		lbl.text = ent.get("text", "")
		panel.add_child(lbl)
		_container.add_child(panel)


func _format_system(sys: StarSystemData) -> String:
	var faction: FactionData = DataManager.get_faction(sys.controlling_faction)
	var fac_name: String = faction.nombre if faction else "Sin control"
	return "[b]%s[/b]\nEconomía: %s | Peligro: %s\nFacción: %s\nPlanetas: %d | Estaciones: %d" % [
		sys.nombre, sys.get_economy_name(), sys.get_danger_name(),
		fac_name, sys.planets.size(), sys.stations.size()
	]
