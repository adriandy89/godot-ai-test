## Galaxy map — top-down view of all star systems.
## Redesigned for clarity: large clickable stars, visible connections, auto-select current system.
extends Control

const CONNECTION_COLOR := Color(0.2, 0.35, 0.55, 0.5)
const CONNECTION_HIGHLIGHT := Color(0.4, 0.7, 1.0, 0.9)
const MAP_SCALE := 1.3
const MAP_OFFSET := Vector2(860, 500)
const STAR_SIZE := 28.0  # radius of clickable star area
const STAR_ICON_SIZE := 16.0  # visual star dot size

var _selected_system: StarSystemData = null
var _hovered_system: StarSystemData = null
var _system_nodes: Dictionary = {}

@onready var map_container: Control = %MapContainer
@onready var connections_draw: Control = %ConnectionsDraw
@onready var systems_container: Control = %SystemsContainer
@onready var player_icon: TextureRect = %PlayerIcon
@onready var info_panel: PanelContainer = %InfoPanel
@onready var lbl_system_name: Label = %LblSystemName
@onready var lbl_system_info: RichTextLabel = %LblSystemInfo
@onready var btn_travel: Button = %BtnTravel
@onready var btn_enter: Button = %BtnEnter
@onready var fuel_bar: ProgressBar = %FuelBar
@onready var fuel_label: Label = %FuelLabel
@onready var credits_label: Label = %CreditsLabel


func _ready() -> void:
	# Discover adjacent systems to Sol at game start so connections are visible
	_ensure_neighbors_discovered()

	_build_galaxy()
	_update_hud()
	_position_player_icon()

	btn_travel.pressed.connect(_on_travel)
	btn_enter.pressed.connect(_on_enter_system)

	# Auto-select current system on load so the info panel is visible immediately
	var current_sys: StarSystemData = DataManager.get_system(GameManager.current_system_id)
	if current_sys:
		_on_system_clicked(current_sys)

	# Show hint for new players
	if GameManager.game_time_hours == 0:
		EventBus.notification_requested.emit("Haz clic en un sistema estelar para ver su información", "info")
		EventBus.notification_requested.emit("Presiona ENTRAR AL SISTEMA para comenzar a explorar", "explore")


func _ensure_neighbors_discovered() -> void:
	var current_sys: StarSystemData = DataManager.get_system(GameManager.current_system_id)
	if not current_sys:
		return
	for conn_id in current_sys.connections:
		var neighbor: StarSystemData = DataManager.get_system(conn_id)
		if neighbor and not neighbor.is_discovered:
			neighbor.is_discovered = true


func _build_galaxy() -> void:
	for sys_id in DataManager.galaxy:
		var sys: StarSystemData = DataManager.galaxy[sys_id]
		var node := _create_system_node(sys)
		systems_container.add_child(node)
		_system_nodes[sys_id] = node

	connections_draw.queue_redraw()


func _create_system_node(sys: StarSystemData) -> Control:
	var container := Control.new()
	var center := sys.position * MAP_SCALE + MAP_OFFSET
	var half := STAR_SIZE
	container.position = center - Vector2(half, half)
	container.custom_minimum_size = Vector2(half * 2, half * 2)
	container.size = Vector2(half * 2, half * 2)
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Clickable button covering the whole area
	var btn := Button.new()
	btn.position = Vector2.ZERO
	btn.size = Vector2(half * 2, half * 2)
	btn.custom_minimum_size = Vector2(half * 2, half * 2)
	btn.flat = true
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.tooltip_text = sys.nombre if sys.is_discovered else "Sistema desconocido"
	btn.mouse_entered.connect(func(): _on_system_hover(sys))
	btn.mouse_exited.connect(func(): _on_system_unhover())
	btn.pressed.connect(func(): _on_system_clicked(sys))
	container.add_child(btn)

	# Glow behind star (bigger, semi-transparent)
	var glow := ColorRect.new()
	var glow_size := STAR_ICON_SIZE * 3
	glow.position = Vector2(half - glow_size / 2, half - glow_size / 2)
	glow.custom_minimum_size = Vector2(glow_size, glow_size)
	glow.size = Vector2(glow_size, glow_size)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if sys.is_discovered:
		glow.color = Color(sys.star_color, 0.15)
	else:
		glow.color = Color(0.2, 0.2, 0.3, 0.08)
	container.add_child(glow)

	# Star icon (bright center dot)
	var icon := ColorRect.new()
	icon.position = Vector2(half - STAR_ICON_SIZE / 2, half - STAR_ICON_SIZE / 2)
	icon.custom_minimum_size = Vector2(STAR_ICON_SIZE, STAR_ICON_SIZE)
	icon.size = Vector2(STAR_ICON_SIZE, STAR_ICON_SIZE)
	icon.color = sys.star_color if sys.is_discovered else Color(0.3, 0.3, 0.4)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.add_child(icon)

	# Name label (below star)
	var lbl := Label.new()
	if sys.is_discovered:
		lbl.text = sys.nombre
		lbl.add_theme_color_override("font_color", Color(0.8, 0.85, 0.95, 0.9))
	else:
		lbl.text = "???"
		lbl.add_theme_color_override("font_color", Color(0.4, 0.4, 0.5, 0.5))
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.position = Vector2(-15, half * 2 + 2)
	lbl.custom_minimum_size = Vector2(half * 2 + 30, 22)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.add_child(lbl)

	# Faction color ring
	if sys.is_discovered and not sys.controlling_faction.is_empty():
		var faction: FactionData = DataManager.get_faction(sys.controlling_faction)
		if faction:
			var ring := ColorRect.new()
			var ring_size := STAR_ICON_SIZE + 6
			ring.position = Vector2(half - ring_size / 2, half - ring_size / 2)
			ring.custom_minimum_size = Vector2(ring_size, ring_size)
			ring.size = Vector2(ring_size, ring_size)
			ring.color = Color(faction.color, 0.4)
			ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
			# Insert behind the icon
			container.add_child(ring)
			container.move_child(ring, 1)

	# Current system marker (pulsing border)
	if sys.id == GameManager.current_system_id:
		var marker := ColorRect.new()
		var marker_size := STAR_ICON_SIZE + 12
		marker.position = Vector2(half - marker_size / 2, half - marker_size / 2)
		marker.custom_minimum_size = Vector2(marker_size, marker_size)
		marker.size = Vector2(marker_size, marker_size)
		marker.color = Color(0.3, 1.0, 0.4, 0.35)
		marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
		container.add_child(marker)
		container.move_child(marker, 1)

	# Dim undiscovered systems
	if not sys.is_discovered:
		container.modulate = Color(0.5, 0.5, 0.6, 0.4)

	return container


func _on_system_hover(sys: StarSystemData) -> void:
	_hovered_system = sys
	connections_draw.queue_redraw()


func _on_system_unhover() -> void:
	_hovered_system = null
	connections_draw.queue_redraw()


func _on_system_clicked(sys: StarSystemData) -> void:
	if not sys.is_discovered:
		return

	_selected_system = sys
	_show_system_info(sys)
	connections_draw.queue_redraw()
	AudioManager.play_sfx("res://assets/kenney_digital-audio/Audio/pepSound3.ogg")


func _show_system_info(sys: StarSystemData) -> void:
	info_panel.visible = true
	lbl_system_name.text = sys.nombre

	var faction: FactionData = DataManager.get_faction(sys.controlling_faction)
	var faction_name := faction.nombre if faction else "Sin control"
	var fuel_cost := _get_fuel_cost_to(sys.id)

	var info := ""
	info += "[b]Economía:[/b] %s\n" % sys.get_economy_name()
	info += "[b]Peligro:[/b] [color=%s]%s[/color]\n" % [sys.get_danger_color().to_html(), sys.get_danger_name()]
	info += "[b]Facción:[/b] %s\n" % faction_name
	if sys.planets.size() > 0:
		info += "[b]Planetas:[/b] %d\n" % sys.planets.size()
	if sys.stations.size() > 0:
		info += "[b]Estaciones:[/b] %d\n" % sys.stations.size()
	if fuel_cost > 0 and sys.id != GameManager.current_system_id:
		info += "\n[b]Combustible necesario:[/b] %.0f" % fuel_cost

	lbl_system_info.text = info

	var is_current := sys.id == GameManager.current_system_id
	btn_travel.visible = not is_current and _is_connected(sys.id)
	btn_enter.visible = is_current

	if not is_current and _is_connected(sys.id):
		var can_afford: bool = GameManager.player_data.ship.fuel >= fuel_cost
		btn_travel.disabled = not can_afford
		btn_travel.text = "VIAJAR (%.0f fuel)" % fuel_cost if can_afford else "SIN COMBUSTIBLE"


func _get_fuel_cost_to(target_id: String) -> float:
	var current: StarSystemData = DataManager.get_system(GameManager.current_system_id)
	if not current:
		return 0.0
	return current.get_fuel_cost_to(target_id)


func _is_connected(target_id: String) -> bool:
	var current: StarSystemData = DataManager.get_system(GameManager.current_system_id)
	if not current:
		return false
	return target_id in current.connections


func _on_travel() -> void:
	if not _selected_system:
		return

	var cost := _get_fuel_cost_to(_selected_system.id)
	if not GameManager.consume_fuel(cost):
		return

	AudioManager.play_sfx("res://assets/kenney_digital-audio/Audio/phaseJump1.ogg")

	_selected_system.is_discovered = true
	_selected_system.is_visited = true

	for conn_id in _selected_system.connections:
		var conn_sys: StarSystemData = DataManager.get_system(conn_id)
		if conn_sys and not conn_sys.is_discovered:
			conn_sys.is_discovered = true
			EventBus.system_discovered.emit(conn_id)

	GameManager.current_system_id = _selected_system.id
	GameManager.advance_time(int(cost / 10.0) + 1)

	if not _selected_system.id in GameManager.player_data.discovered_systems:
		GameManager.player_data.discovered_systems.append(_selected_system.id)
		GameManager.player_data.systems_visited += 1

	EventBus.player_entered_system.emit(_selected_system.id)

	_rebuild_galaxy()
	_position_player_icon()
	_update_hud()
	_show_system_info(_selected_system)


func _on_enter_system() -> void:
	SceneManager.change_scene("res://scenes/star_system/star_system.tscn")


func _rebuild_galaxy() -> void:
	for child in systems_container.get_children():
		child.queue_free()
	_system_nodes.clear()
	await get_tree().process_frame
	_build_galaxy()


func _position_player_icon() -> void:
	var sys: StarSystemData = DataManager.get_system(GameManager.current_system_id)
	if sys:
		player_icon.position = sys.position * MAP_SCALE + MAP_OFFSET - Vector2(16, 16)
		player_icon.visible = false  # Hide default icon, we use the green marker instead


func _update_hud() -> void:
	if not GameManager.player_data:
		return
	var ship: ShipData = GameManager.player_data.ship
	fuel_bar.value = ship.fuel / ship.fuel_max * 100.0
	fuel_label.text = "Fuel: %.0f / %.0f" % [ship.fuel, ship.fuel_max]
	credits_label.text = "%d CR" % GameManager.player_data.credits


func _draw_connections() -> void:
	for sys_id in DataManager.galaxy:
		var sys: StarSystemData = DataManager.galaxy[sys_id]
		if not sys.is_discovered:
			continue
		for conn_id in sys.connections:
			var other: StarSystemData = DataManager.galaxy.get(conn_id)
			if not other or not other.is_discovered:
				continue
			if conn_id < sys_id:
				continue

			var from := sys.position * MAP_SCALE + MAP_OFFSET
			var to := other.position * MAP_SCALE + MAP_OFFSET

			var color := CONNECTION_COLOR
			var width := 1.5

			# Highlight connections to selected/hovered system
			if _selected_system and (sys_id == _selected_system.id or conn_id == _selected_system.id):
				color = CONNECTION_HIGHLIGHT
				width = 2.5
			if _hovered_system and (sys_id == _hovered_system.id or conn_id == _hovered_system.id):
				color = CONNECTION_HIGHLIGHT
				width = 2.5

			# Dashed effect for long connections
			connections_draw.draw_line(from, to, color, width, true)
