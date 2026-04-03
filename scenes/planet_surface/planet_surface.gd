## Top-down planet surface exploration scene.
## Procedurally generates terrain, player squad, resources, enemies, and extraction zone.
## Planet type determines visuals, enemies, and available resources.
extends Node2D

# --- Constants ---
const MAP_SIZE: float = 3000.0
const TERRAIN_TILE_SIZE: float = 128.0
const RESOURCE_COUNT_MIN: int = 8
const RESOURCE_COUNT_MAX: int = 16
const COLLECT_RANGE: float = 60.0

# Astronaut sprite base path
const ASTRO_BASE: String = "res://assets/kenney_space-shooter-extension/PNG/Sprites/Astronauts/spaceAstronauts_%03d.png"
# Enemy ship sprite base path
const ENEMY_SHIP_BASE: String = "res://assets/kenney_space-shooter-extension/PNG/Sprites/Ships/spaceShips_%03d.png"
# Meteor sprite base path (used for resource nodes)
const METEOR_BASE: String = "res://assets/kenney_space-shooter-extension/PNG/Sprites/Meteors/spaceMeteors_%03d.png"
# Building sprite base path (used for extraction zone)
const BUILDING_BASE: String = "res://assets/kenney_space-shooter-extension/PNG/Sprites/Building/spaceBuilding_%03d.png"

# --- Planet type configs ---
# { ground_color, accent_color, enemy_count_range, resource_ids, enemy_names }
var PLANET_CONFIGS: Dictionary = {
	"desert": {
		"ground": Color(0.76, 0.63, 0.38),
		"accent": Color(0.85, 0.72, 0.45),
		"enemies": Vector2i(3, 6),
		"resources": ["hierro", "cobre", "titanio"],
		"enemy_label": "Escorpión de arena",
	},
	"ice": {
		"ground": Color(0.78, 0.88, 0.95),
		"accent": Color(0.65, 0.80, 0.92),
		"enemies": Vector2i(2, 5),
		"resources": ["cristal_energia", "gases_nobles", "agua"],
		"enemy_label": "Depredador glacial",
	},
	"volcanic": {
		"ground": Color(0.35, 0.12, 0.10),
		"accent": Color(0.55, 0.18, 0.12),
		"enemies": Vector2i(5, 9),
		"resources": ["hierro", "titanio", "cristal_energia"],
		"enemy_label": "Gusano de lava",
	},
	"habitable": {
		"ground": Color(0.28, 0.52, 0.22),
		"accent": Color(0.35, 0.60, 0.30),
		"enemies": Vector2i(2, 4),
		"resources": ["polimeros", "agua", "alimentos"],
		"enemy_label": "Fauna hostil",
	},
	"toxic": {
		"ground": Color(0.40, 0.22, 0.48),
		"accent": Color(0.50, 0.28, 0.55),
		"enemies": Vector2i(4, 8),
		"resources": ["gases_nobles", "polimeros", "cristal_energia"],
		"enemy_label": "Engendro tóxico",
	},
}

# --- Node references (built in _ready) ---
var _world: Node2D
var _terrain_layer: Node2D
var _entities_layer: Node2D
var _resources_layer: Node2D
var _hud_layer: CanvasLayer
var _player: CharacterBody2D
var _squad_members: Array[CharacterBody2D] = []
var _camera: Camera2D
var _extraction_area: Area2D

# HUD elements
var _squad_health_container: VBoxContainer
var _inventory_label: Label
var _planet_name_label: Label
var _interact_label: Label
var _enemies_label: Label

# Planet info
var _planet_type: String = "habitable"
var _planet_name: String = "Planeta"
var _planet_config: Dictionary = {}
var _resource_nodes: Array[Node2D] = []
var _enemies_alive: int = 0

# Player combat
var _player_attack_timer: float = 0.0
const PLAYER_ATTACK_RATE: float = 0.35


func _ready() -> void:
	_resolve_planet_data()
	_build_scene_tree()
	_generate_terrain()
	_spawn_player()
	_spawn_squad()
	_spawn_resources()
	_spawn_enemies()
	_spawn_extraction_zone()
	_build_hud()
	_update_hud()

	EventBus.notification_requested.emit(
		"Superficie: %s (%s)" % [_planet_name, _planet_type.capitalize()], "info"
	)


func _resolve_planet_data() -> void:
	# Try to get planet data from current system
	var system_data: StarSystemData = DataManager.get_system(GameManager.current_system_id)
	if system_data and not system_data.planets.is_empty():
		# Use first planet with surface (or first planet)
		for planet_dict in system_data.planets:
			var p_dict: Dictionary = planet_dict
			if p_dict.get("has_surface", false):
				_planet_name = str(p_dict.get("name", "Planeta"))
				_planet_type = str(p_dict.get("type", "habitable"))
				break
		if _planet_name == "Planeta" and not system_data.planets.is_empty():
			var first_planet: Dictionary = system_data.planets[0]
			_planet_name = str(first_planet.get("name", "Planeta"))
			_planet_type = str(first_planet.get("type", "habitable"))

	if _planet_type not in PLANET_CONFIGS:
		_planet_type = "habitable"

	_planet_config = PLANET_CONFIGS[_planet_type]


func _build_scene_tree() -> void:
	# World container
	_world = Node2D.new()
	_world.name = "World"
	add_child(_world)

	_terrain_layer = Node2D.new()
	_terrain_layer.name = "Terrain"
	_terrain_layer.z_index = -10
	_world.add_child(_terrain_layer)

	_entities_layer = Node2D.new()
	_entities_layer.name = "Entities"
	_world.add_child(_entities_layer)

	_resources_layer = Node2D.new()
	_resources_layer.name = "Resources"
	_world.add_child(_resources_layer)

	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "HUD"
	_hud_layer.layer = 10
	add_child(_hud_layer)


# ---------- TERRAIN ----------

func _generate_terrain() -> void:
	var ground_col: Color = _planet_config.get("ground", Color(0.3, 0.3, 0.3)) as Color
	var accent_col: Color = _planet_config.get("accent", Color(0.4, 0.4, 0.4)) as Color
	var half: float = MAP_SIZE / 2.0
	var tiles_per_side: int = int(MAP_SIZE / TERRAIN_TILE_SIZE) + 1

	for tx in tiles_per_side:
		for ty in tiles_per_side:
			var rect := ColorRect.new()
			rect.size = Vector2(TERRAIN_TILE_SIZE + 1, TERRAIN_TILE_SIZE + 1)
			rect.position = Vector2(
				-half + tx * TERRAIN_TILE_SIZE,
				-half + ty * TERRAIN_TILE_SIZE
			)
			# Vary color slightly per tile for visual interest
			var noise_val: float = sin(float(tx) * 0.7) * cos(float(ty) * 0.9) * 0.5 + 0.5
			rect.color = ground_col.lerp(accent_col, noise_val * 0.6 + randf() * 0.1)
			_terrain_layer.add_child(rect)

	# Scatter some decoration rocks
	for i in 30:
		var deco := ColorRect.new()
		var deco_size: float = randf_range(8, 30)
		deco.size = Vector2(deco_size, deco_size)
		deco.position = Vector2(randf_range(-half, half), randf_range(-half, half))
		deco.color = ground_col.darkened(randf_range(0.15, 0.35))
		deco.rotation = randf() * TAU
		_terrain_layer.add_child(deco)


# ---------- PLAYER ----------

func _spawn_player() -> void:
	var SurfaceCharScript: GDScript = preload("res://scripts/entities/surface_character.gd")

	_player = CharacterBody2D.new()
	_player.set_script(SurfaceCharScript)
	_player.name = "Player"
	_player.is_player_controlled = true
	_player.speed = 220.0
	_player.damage = 15.0
	_player.attack_range = 280.0
	_player.hp = 120.0
	_player.hp_max = 120.0

	if GameManager.player_data:
		_player.character_name = GameManager.player_data.captain_name
		# Scale stats slightly by player level
		var level_bonus: float = float(GameManager.player_data.level) * 0.05
		_player.damage *= (1.0 + level_bonus)
		_player.hp *= (1.0 + level_bonus)
		_player.hp_max = _player.hp

	# Sprite
	var sprite := Sprite2D.new()
	sprite.name = "Sprite2D"
	sprite.texture = load(ASTRO_BASE % 1) as Texture2D
	sprite.scale = Vector2(0.8, 0.8)
	_player.add_child(sprite)

	# Collision
	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 16.0
	col.shape = shape
	_player.add_child(col)

	_player.position = Vector2.ZERO
	_entities_layer.add_child(_player)

	# Camera follows player
	_camera = Camera2D.new()
	_camera.name = "Camera2D"
	_camera.zoom = Vector2(1.5, 1.5)
	_camera.position_smoothing_enabled = true
	_camera.position_smoothing_speed = 8.0
	_camera.limit_left = int(-MAP_SIZE / 2.0)
	_camera.limit_right = int(MAP_SIZE / 2.0)
	_camera.limit_top = int(-MAP_SIZE / 2.0)
	_camera.limit_bottom = int(MAP_SIZE / 2.0)
	_player.add_child(_camera)

	_player.hp_changed.connect(_on_player_hp_changed)
	_player.died.connect(_on_player_died)


# ---------- SQUAD ----------

func _spawn_squad() -> void:
	if not GameManager.player_data:
		return

	var crew_list: Array[Resource] = GameManager.player_data.crew
	var SurfaceCharScript: GDScript = preload("res://scripts/entities/surface_character.gd")

	# Squad offsets in a formation around the leader
	var offsets: Array[Vector2] = [
		Vector2(-60, 40),
		Vector2(60, 40),
		Vector2(0, 80),
	]

	var count: int = mini(crew_list.size(), 3)
	for i in count:
		var crew_data: CrewData = crew_list[i] as CrewData
		if not crew_data:
			continue

		var member := CharacterBody2D.new()
		member.set_script(SurfaceCharScript)
		member.name = "Squad_%d" % i
		member.is_player_controlled = false
		member.follow_target = _player
		member.follow_offset = offsets[i]
		member.character_name = crew_data.nombre
		member.portrait_index = crew_data.portrait_index
		member.speed = 210.0

		# Scale stats based on crew data
		member.hp = crew_data.hp
		member.hp_max = crew_data.hp_max
		member.damage = 8.0 + float(crew_data.combat) * 0.12
		member.attack_range = 220.0

		# Sprite (use crew portrait index for variety)
		var sprite := Sprite2D.new()
		sprite.name = "Sprite2D"
		var sprite_idx: int = clampi(crew_data.portrait_index, 1, 18)
		sprite.texture = load(ASTRO_BASE % sprite_idx) as Texture2D
		sprite.scale = Vector2(0.8, 0.8)
		member.add_child(sprite)

		# Collision
		var col := CollisionShape2D.new()
		var shape := CircleShape2D.new()
		shape.radius = 14.0
		col.shape = shape
		member.add_child(col)

		member.position = _player.position + offsets[i]
		_entities_layer.add_child(member)

		member.hp_changed.connect(_on_squad_hp_changed.bind(i))
		member.died.connect(_on_squad_member_died)
		_squad_members.append(member)


# ---------- RESOURCES ----------

func _spawn_resources() -> void:
	var resource_ids: Array = _planet_config.get("resources", ["hierro"]) as Array
	var count: int = randi_range(RESOURCE_COUNT_MIN, RESOURCE_COUNT_MAX)
	var half: float = MAP_SIZE / 2.0 - 200.0

	for i in count:
		var item_id: String = resource_ids[randi() % resource_ids.size()] as String
		var node := Node2D.new()
		node.name = "Resource_%d" % i
		node.position = Vector2(randf_range(-half, half), randf_range(-half, half))
		# Keep resources away from spawn center
		if node.position.length() < 200.0:
			node.position = node.position.normalized() * 200.0

		node.set_meta("item_id", item_id)
		node.set_meta("quantity", randi_range(1, 5))

		# Visual: meteor sprite with a colored glow
		var sprite := Sprite2D.new()
		sprite.texture = load(METEOR_BASE % randi_range(1, 4)) as Texture2D
		sprite.scale = Vector2(0.6, 0.6)
		node.add_child(sprite)

		# Color tint based on resource
		var tint: Color = Color.WHITE
		match item_id:
			"hierro": tint = Color(0.7, 0.7, 0.75)
			"cobre": tint = Color(0.85, 0.55, 0.3)
			"titanio": tint = Color(0.8, 0.85, 0.9)
			"cristal_energia": tint = Color(0.4, 0.7, 1.0)
			"polimeros": tint = Color(0.5, 0.8, 0.4)
			"gases_nobles": tint = Color(0.7, 0.5, 0.9)
			"agua": tint = Color(0.4, 0.65, 0.9)
			"alimentos": tint = Color(0.6, 0.85, 0.4)
		sprite.modulate = tint

		# Label
		var item_data: ItemData = DataManager.get_item(item_id)
		var label_text: String = item_data.nombre if item_data else item_id
		var lbl := Label.new()
		lbl.text = label_text
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.position = Vector2(-40, 25)
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.add_theme_color_override("font_color", Color(tint.r, tint.g, tint.b, 0.7))
		lbl.custom_minimum_size = Vector2(80, 0)
		lbl.visible = false  # shown when nearby
		lbl.name = "Label"
		node.add_child(lbl)

		# Pulsing glow indicator
		var glow := ColorRect.new()
		glow.size = Vector2(6, 6)
		glow.position = Vector2(-3, -30)
		glow.color = tint
		glow.name = "Glow"
		node.add_child(glow)

		_resources_layer.add_child(node)
		_resource_nodes.append(node)


# ---------- ENEMIES ----------

func _spawn_enemies() -> void:
	var enemy_range: Vector2i = _planet_config.get("enemies", Vector2i(2, 5)) as Vector2i
	var count: int = randi_range(enemy_range.x, enemy_range.y)
	var half: float = MAP_SIZE / 2.0 - 300.0
	var enemy_label: String = str(_planet_config.get("enemy_label", "Hostil"))
	var resource_ids: Array = _planet_config.get("resources", ["hierro"]) as Array

	var SurfaceEnemyScript: GDScript = preload("res://scripts/entities/surface_enemy.gd")

	for i in count:
		var enemy := CharacterBody2D.new()
		enemy.set_script(SurfaceEnemyScript)
		enemy.name = "Enemy_%d" % i

		# Position away from center spawn
		var pos := Vector2(randf_range(-half, half), randf_range(-half, half))
		while pos.length() < 500.0:
			pos = Vector2(randf_range(-half, half), randf_range(-half, half))
		enemy.position = pos

		# Scale by difficulty
		var diff_mult: float = 1.0 + float(GameManager.difficulty) * 0.3
		enemy.hp = randf_range(40, 80) * diff_mult
		enemy.hp_max = enemy.hp
		enemy.damage = randf_range(5, 12) * diff_mult
		enemy.speed = randf_range(90, 160)
		enemy.attack_range = randf_range(180, 260)
		enemy.detect_range = randf_range(350, 500)
		enemy.attack_rate = randf_range(0.6, 1.2)
		enemy.enemy_name = enemy_label
		enemy.xp_reward = int(15 * diff_mult)
		enemy.credit_reward = int(20 * diff_mult + randf_range(0, 30))

		# Convert resource_ids Array to Array[String] for loot_table
		var loot: Array[String] = []
		for rid in resource_ids:
			loot.append(str(rid))
		enemy.loot_table = loot

		# Sprite: use enemy ship sprites with planet-appropriate tint
		var sprite := Sprite2D.new()
		sprite.name = "Sprite2D"
		sprite.texture = load(ENEMY_SHIP_BASE % randi_range(1, 9)) as Texture2D
		sprite.scale = Vector2(0.5, 0.5)
		# Tint by planet type
		match _planet_type:
			"desert": sprite.modulate = Color(0.9, 0.75, 0.4)
			"ice": sprite.modulate = Color(0.6, 0.8, 1.0)
			"volcanic": sprite.modulate = Color(1.0, 0.4, 0.2)
			"toxic": sprite.modulate = Color(0.7, 0.3, 0.9)
			_: sprite.modulate = Color(0.7, 0.9, 0.5)
		enemy.add_child(sprite)

		# Collision
		var col := CollisionShape2D.new()
		var shape := CircleShape2D.new()
		shape.radius = 18.0
		col.shape = shape
		enemy.add_child(col)

		_entities_layer.add_child(enemy)
		enemy.died.connect(_on_enemy_died)
		_enemies_alive += 1


# ---------- EXTRACTION ZONE ----------

func _spawn_extraction_zone() -> void:
	# Place extraction zone at edge of map
	var angle: float = randf() * TAU
	var dist: float = MAP_SIZE / 2.0 - 250.0
	var zone_pos := Vector2(cos(angle), sin(angle)) * dist

	var zone := Node2D.new()
	zone.name = "ExtractionZone"
	zone.position = zone_pos

	# Visual: building sprite
	var sprite := Sprite2D.new()
	sprite.texture = load(BUILDING_BASE % 5) as Texture2D
	sprite.scale = Vector2(0.7, 0.7)
	zone.add_child(sprite)

	# Glowing circle indicator
	var indicator := ColorRect.new()
	indicator.size = Vector2(100, 100)
	indicator.position = Vector2(-50, -50)
	indicator.color = Color(0.2, 1.0, 0.3, 0.15)
	indicator.z_index = -1
	zone.add_child(indicator)

	# Label
	var lbl := Label.new()
	lbl.text = "EXTRACCION"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.position = Vector2(-60, 45)
	lbl.custom_minimum_size = Vector2(120, 0)
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", Color(0.3, 1.0, 0.4, 0.9))
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 2)
	zone.add_child(lbl)

	# Area2D for detection
	_extraction_area = Area2D.new()
	_extraction_area.name = "ExtractionArea"
	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 70.0
	col.shape = shape
	_extraction_area.add_child(col)
	_extraction_area.collision_layer = 0
	_extraction_area.collision_mask = 1  # detect player layer
	_extraction_area.monitoring = true
	_extraction_area.body_entered.connect(_on_extraction_body_entered)
	zone.add_child(_extraction_area)

	# Arrow pointing to extraction from center
	var arrow := Label.new()
	arrow.name = "ExtractionArrow"
	arrow.text = ">> Extraccion >>"
	arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	arrow.add_theme_font_size_override("font_size", 12)
	arrow.add_theme_color_override("font_color", Color(0.3, 1.0, 0.4, 0.5))
	var arrow_dir: Vector2 = zone_pos.normalized()
	arrow.position = arrow_dir * 300.0 + Vector2(-60, 0)
	arrow.rotation = arrow_dir.angle()
	_world.add_child(arrow)

	_world.add_child(zone)


# ---------- HUD ----------

func _build_hud() -> void:
	# Background panel at top
	var top_panel := PanelContainer.new()
	top_panel.name = "TopPanel"
	top_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_panel.custom_minimum_size = Vector2(0, 90)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.05, 0.12, 0.75)
	style.content_margin_left = 16.0
	style.content_margin_right = 16.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	top_panel.add_theme_stylebox_override("panel", style)
	_hud_layer.add_child(top_panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 40)
	top_panel.add_child(hbox)

	# Left: planet name + enemy count
	var left_vbox := VBoxContainer.new()
	left_vbox.add_theme_constant_override("separation", 4)
	hbox.add_child(left_vbox)

	_planet_name_label = Label.new()
	_planet_name_label.text = "%s - %s" % [_planet_name, _planet_type.capitalize()]
	_planet_name_label.add_theme_font_size_override("font_size", 18)
	_planet_name_label.add_theme_color_override("font_color", Color(0.9, 0.85, 0.6))
	left_vbox.add_child(_planet_name_label)

	_enemies_label = Label.new()
	_enemies_label.text = "Enemigos: %d" % _enemies_alive
	_enemies_label.add_theme_font_size_override("font_size", 13)
	_enemies_label.add_theme_color_override("font_color", Color(1.0, 0.5, 0.4))
	left_vbox.add_child(_enemies_label)

	# Center: squad health bars
	_squad_health_container = VBoxContainer.new()
	_squad_health_container.name = "SquadHealth"
	_squad_health_container.add_theme_constant_override("separation", 2)
	_squad_health_container.custom_minimum_size = Vector2(300, 0)
	hbox.add_child(_squad_health_container)

	# Player health bar
	_add_health_bar_to_container(
		_player.character_name + " (Tu)", _player.hp, _player.hp_max, Color(0.2, 0.8, 0.3)
	)

	# Squad member health bars
	for i in _squad_members.size():
		var member: CharacterBody2D = _squad_members[i]
		_add_health_bar_to_container(
			member.character_name, member.hp, member.hp_max, Color(0.3, 0.6, 0.9)
		)

	# Right: inventory quick-view
	var right_vbox := VBoxContainer.new()
	right_vbox.add_theme_constant_override("separation", 2)
	right_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(right_vbox)

	var inv_title := Label.new()
	inv_title.text = "Inventario"
	inv_title.add_theme_font_size_override("font_size", 14)
	inv_title.add_theme_color_override("font_color", Color(0.7, 0.7, 0.8))
	right_vbox.add_child(inv_title)

	_inventory_label = Label.new()
	_inventory_label.add_theme_font_size_override("font_size", 12)
	_inventory_label.add_theme_color_override("font_color", Color(0.6, 0.7, 0.6))
	_inventory_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_inventory_label.custom_minimum_size = Vector2(200, 0)
	right_vbox.add_child(_inventory_label)

	# Bottom center: interaction hint
	_interact_label = Label.new()
	_interact_label.name = "InteractLabel"
	_interact_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_interact_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_interact_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_interact_label.position = Vector2(-150, -60)
	_interact_label.custom_minimum_size = Vector2(300, 30)
	_interact_label.add_theme_font_size_override("font_size", 16)
	_interact_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.5))
	_interact_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_interact_label.add_theme_constant_override("outline_size", 3)
	_interact_label.visible = false
	_hud_layer.add_child(_interact_label)


func _add_health_bar_to_container(label_text: String, current: float, maximum: float, color: Color) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_squad_health_container.add_child(row)

	var name_lbl := Label.new()
	name_lbl.text = label_text
	name_lbl.custom_minimum_size = Vector2(100, 0)
	name_lbl.add_theme_font_size_override("font_size", 12)
	name_lbl.add_theme_color_override("font_color", Color(0.8, 0.85, 0.9))
	row.add_child(name_lbl)

	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(140, 14)
	bar.max_value = maximum
	bar.value = current
	bar.show_percentage = false
	var bar_style := StyleBoxFlat.new()
	bar_style.bg_color = color
	bar_style.corner_radius_top_left = 2
	bar_style.corner_radius_top_right = 2
	bar_style.corner_radius_bottom_left = 2
	bar_style.corner_radius_bottom_right = 2
	bar.add_theme_stylebox_override("fill", bar_style)
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.15, 0.15, 0.2, 0.8)
	bar_bg.corner_radius_top_left = 2
	bar_bg.corner_radius_top_right = 2
	bar_bg.corner_radius_bottom_left = 2
	bar_bg.corner_radius_bottom_right = 2
	bar.add_theme_stylebox_override("background", bar_bg)
	row.add_child(bar)

	var hp_lbl := Label.new()
	hp_lbl.text = "%d/%d" % [int(current), int(maximum)]
	hp_lbl.add_theme_font_size_override("font_size", 11)
	hp_lbl.add_theme_color_override("font_color", Color(0.7, 0.75, 0.8))
	hp_lbl.custom_minimum_size = Vector2(60, 0)
	row.add_child(hp_lbl)


# ---------- GAME LOOP ----------

func _physics_process(delta: float) -> void:
	_process_player_combat(delta)
	_process_resource_proximity()
	_update_hud()


func _process_player_combat(delta: float) -> void:
	_player_attack_timer = maxf(_player_attack_timer - delta, 0.0)

	# Player attacks with Space or left-click
	var wants_fire: bool = Input.is_action_pressed("ship_fire")
	if not wants_fire or _player_attack_timer > 0.0:
		return
	if not _player or _player.is_dead:
		return

	# Find nearest enemy in range
	var enemies: Array[Node] = get_tree().get_nodes_in_group("surface_enemies")
	var closest: Node2D = null
	var closest_dist: float = _player.attack_range
	for enemy_node in enemies:
		var enemy: Node2D = enemy_node as Node2D
		if not is_instance_valid(enemy):
			continue
		if enemy.has_method("is_alive") and not enemy.is_alive():
			continue
		var d: float = _player.global_position.distance_to(enemy.global_position)
		if d < closest_dist:
			closest_dist = d
			closest = enemy

	if closest and closest.has_method("take_damage"):
		_player_attack_timer = PLAYER_ATTACK_RATE
		closest.take_damage(_player.damage, "energy")
		# Attack line visual
		var line := Line2D.new()
		line.width = 3.0
		line.default_color = Color(0.2, 0.9, 1.0, 0.9)
		line.add_point(_player.global_position)
		line.add_point(closest.global_position)
		line.z_index = 5
		_entities_layer.add_child(line)
		var tween: Tween = line.create_tween()
		tween.tween_property(line, "modulate:a", 0.0, 0.12)
		tween.tween_callback(line.queue_free)

		AudioManager.play_sfx(
			"res://assets/kenney_sci-fi-sounds/Audio/laserSmall_000.ogg",
			-10.0, randf_range(0.9, 1.1)
		)


func _process_resource_proximity() -> void:
	if not _player or _player.is_dead:
		_interact_label.visible = false
		return

	var nearest_resource: Node2D = null
	var nearest_dist: float = COLLECT_RANGE

	for res_node in _resource_nodes:
		if not is_instance_valid(res_node):
			continue
		var d: float = _player.global_position.distance_to(res_node.global_position)
		# Show/hide label based on proximity
		var lbl_node: Node = res_node.get_node_or_null("Label")
		if lbl_node:
			(lbl_node as Label).visible = (d < COLLECT_RANGE * 2.0)
		if d < nearest_dist:
			nearest_dist = d
			nearest_resource = res_node

	if nearest_resource:
		var item_id: String = str(nearest_resource.get_meta("item_id", ""))
		var item_data: ItemData = DataManager.get_item(item_id)
		var name_str: String = item_data.nombre if item_data else item_id
		var qty: int = int(nearest_resource.get_meta("quantity", 1))
		_interact_label.text = "[E] Recoger %s (x%d)" % [name_str, qty]
		_interact_label.visible = true
	else:
		_interact_label.visible = false


func _input(event: InputEvent) -> void:
	# Collect resource with E
	if event.is_action_pressed("ship_interact"):
		_try_collect_resource()

	# Escape to return via extraction or go back
	if event.is_action_pressed("ui_cancel"):
		_return_to_star_system()


func _try_collect_resource() -> void:
	if not _player or _player.is_dead:
		return

	var to_remove: Array[Node2D] = []
	for res_node in _resource_nodes:
		if not is_instance_valid(res_node):
			continue
		var d: float = _player.global_position.distance_to(res_node.global_position)
		if d < COLLECT_RANGE:
			var item_id: String = str(res_node.get_meta("item_id", ""))
			var qty: int = int(res_node.get_meta("quantity", 1))

			if GameManager.player_data.add_cargo(item_id, qty):
				var item_data: ItemData = DataManager.get_item(item_id)
				var name_str: String = item_data.nombre if item_data else item_id
				EventBus.notification_requested.emit(
					"Recogido: %s x%d" % [name_str, qty], "loot"
				)
				AudioManager.play_sfx(
					"res://assets/kenney_sci-fi-sounds/Audio/doorOpen_001.ogg",
					-8.0, randf_range(1.0, 1.3)
				)
				EventBus.cargo_changed.emit()
				to_remove.append(res_node)
			else:
				EventBus.notification_requested.emit("Bodega llena!", "warning")
			break  # collect one at a time

	for node in to_remove:
		_resource_nodes.erase(node)
		node.queue_free()


# ---------- HUD UPDATE ----------

func _update_hud() -> void:
	# Update squad health bars
	if _squad_health_container:
		var bar_index: int = 0
		# Player bar (first row)
		if bar_index < _squad_health_container.get_child_count():
			_update_health_row(bar_index, _player.hp if _player and not _player.is_dead else 0.0, _player.hp_max if _player else 100.0)
		bar_index += 1
		# Squad bars
		for i in _squad_members.size():
			if bar_index < _squad_health_container.get_child_count():
				var member: CharacterBody2D = _squad_members[i]
				var alive: bool = is_instance_valid(member) and not member.is_dead
				var current_hp: float = member.hp if alive else 0.0
				var max_hp: float = member.hp_max if is_instance_valid(member) else 100.0
				_update_health_row(bar_index, current_hp, max_hp)
			bar_index += 1

	# Enemy count
	if _enemies_label:
		_enemies_label.text = "Enemigos: %d" % _enemies_alive

	# Inventory quick-view
	if _inventory_label and GameManager.player_data:
		var inv_text: String = ""
		var cargo: Dictionary = GameManager.player_data.cargo
		var items_shown: int = 0
		for item_id in cargo:
			if items_shown >= 6:
				inv_text += "..."
				break
			var item_data: ItemData = DataManager.get_item(str(item_id))
			var name_str: String = item_data.nombre if item_data else str(item_id)
			var qty: int = int(cargo[item_id])
			inv_text += "%s: %d\n" % [name_str, qty]
			items_shown += 1
		if inv_text.is_empty():
			inv_text = "(vacio)"
		_inventory_label.text = inv_text


func _update_health_row(row_index: int, current: float, maximum: float) -> void:
	var row: HBoxContainer = _squad_health_container.get_child(row_index) as HBoxContainer
	if not row or row.get_child_count() < 3:
		return
	var bar: ProgressBar = row.get_child(1) as ProgressBar
	var hp_lbl: Label = row.get_child(2) as Label
	if bar:
		bar.max_value = maximum
		bar.value = current
	if hp_lbl:
		hp_lbl.text = "%d/%d" % [int(current), int(maximum)]


# ---------- SIGNALS ----------

func _on_player_hp_changed(_current: float, _maximum: float) -> void:
	pass  # HUD is updated every frame in _update_hud


func _on_player_died(_who: CharacterBody2D) -> void:
	EventBus.notification_requested.emit("Tu capitan ha caido!", "danger")
	AudioManager.play_sfx(
		"res://assets/kenney_sci-fi-sounds/Audio/lowFrequency_explosion_000.ogg",
		-5.0
	)
	# Wait then return to star system
	var timer := get_tree().create_timer(2.5)
	timer.timeout.connect(_return_to_star_system)


func _on_squad_hp_changed(_current: float, _maximum: float, _index: int) -> void:
	pass  # HUD updated every frame


func _on_squad_member_died(who: CharacterBody2D) -> void:
	var member_name: String = who.character_name if "character_name" in who else "Tripulante"
	EventBus.notification_requested.emit("%s ha caido!" % member_name, "danger")

	# Update crew HP in GameManager
	if GameManager.player_data:
		for crew_data in GameManager.player_data.crew:
			var cd: CrewData = crew_data as CrewData
			if cd and cd.nombre == member_name:
				cd.hp = 0.0
				break


func _on_enemy_died(_who: CharacterBody2D) -> void:
	_enemies_alive = maxi(_enemies_alive - 1, 0)
	if _enemies_alive <= 0:
		EventBus.notification_requested.emit("Zona despejada! Dirígete a la extracción.", "info")


func _on_extraction_body_entered(body: Node2D) -> void:
	if body == _player or body.is_in_group("player"):
		EventBus.notification_requested.emit("Extraccion completada. Regresando al sistema.", "info")
		AudioManager.play_sfx(
			"res://assets/kenney_sci-fi-sounds/Audio/doorOpen_000.ogg", -5.0
		)
		# Restore surviving squad HP to GameManager crew
		_sync_squad_hp_to_crew()
		EventBus.player_took_off.emit()

		# Small delay then transition
		var timer := get_tree().create_timer(0.5)
		timer.timeout.connect(_return_to_star_system)


func _return_to_star_system() -> void:
	_sync_squad_hp_to_crew()
	SceneManager.change_scene("res://scenes/star_system/star_system.tscn")


func _sync_squad_hp_to_crew() -> void:
	if not GameManager.player_data:
		return

	var crew_list: Array[Resource] = GameManager.player_data.crew
	for i in mini(_squad_members.size(), crew_list.size()):
		var member: CharacterBody2D = _squad_members[i]
		var cd: CrewData = crew_list[i] as CrewData
		if cd and is_instance_valid(member):
			cd.hp = member.hp
