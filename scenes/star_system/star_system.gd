## Star system scene — free-flight space with POIs.
extends Node2D

const ASTEROID_COUNT := 40
const STAR_BG_COUNT := 300

var system_data: StarSystemData
var _player: CharacterBody2D

@onready var world: Node2D = $World
@onready var player_ship: CharacterBody2D = $World/PlayerShip
@onready var planets_container: Node2D = $World/Planets
@onready var stations_container: Node2D = $World/Stations
@onready var asteroids_container: Node2D = $World/Asteroids
@onready var enemies_container: Node2D = $World/Enemies
@onready var projectiles_container: Node2D = $World/Projectiles
@onready var loot_container: Node2D = $World/Loot
@onready var hud: CanvasLayer = $HUD
@onready var hp_bar: ProgressBar = %HPBar
@onready var shield_bar: ProgressBar = %ShieldBar
@onready var energy_bar: ProgressBar = %EnergyBar
@onready var speed_label: Label = %SpeedLabel
@onready var system_name_label: Label = %SystemNameLabel
@onready var interaction_label: Label = %InteractionLabel
@onready var minimap: Control = %Minimap
@onready var parallax_bg: ParallaxBackground = $ParallaxBackground


func _ready() -> void:
	system_data = DataManager.get_system(GameManager.current_system_id)
	if not system_data:
		push_error("StarSystem: No system data for " + GameManager.current_system_id)
		return

	system_name_label.text = system_data.nombre
	_player = player_ship
	player_ship.add_to_group("player")

	_spawn_planets()
	_spawn_stations()
	_spawn_asteroids()
	_spawn_enemies()
	_generate_star_background()

	# Setup minimap
	var MinimapScript: GDScript = preload("res://scripts/ui/minimap.gd")
	minimap.set_script(MinimapScript)
	minimap.setup(player_ship, $World)

	# Random events system
	var RandomEventsScript: GDScript = preload("res://scripts/systems/random_events.gd")
	var events_node := Node.new()
	events_node.name = "RandomEvents"
	events_node.set_script(RandomEventsScript)
	add_child(events_node)

	# Connect player signals
	player_ship.interaction_available.connect(_on_interaction_available)
	player_ship.interaction_cleared.connect(_on_interaction_cleared)
	player_ship.docked.connect(_on_player_docked)

	# Connect global signals
	EventBus.weapon_fired.connect(_on_weapon_fired)

	interaction_label.visible = false

	# Check for boss in this system
	if BossSystem.is_boss_system(GameManager.current_system_id):
		var boss_data: Dictionary = BossSystem.get_boss_for_system(GameManager.current_system_id)
		if not boss_data.is_empty():
			# Delay boss spawn slightly
			get_tree().create_timer(3.0).timeout.connect(func():
				BossSystem.spawn_boss(self, boss_data)
			)


func _process(_delta: float) -> void:
	_update_hud()


func _update_hud() -> void:
	var ship: ShipData = GameManager.player_data.ship
	hp_bar.value = ship.hp / ship.hp_max * 100
	shield_bar.value = ship.shield / ship.shield_max * 100
	energy_bar.value = ship.energy / ship.energy_max * 100
	speed_label.text = "%d m/s" % int(player_ship.velocity.length())


var _codex_open := false
var _interior_open := false

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		SceneManager.change_scene("res://scenes/galaxy_map/galaxy_map.tscn")
	elif event.is_action_pressed("open_codex"):
		_toggle_codex()
	elif event.is_action_pressed("open_ship_interior"):
		_toggle_interior()
	elif event.is_action_pressed("tactical_pause"):
		_toggle_tactical_pause()


func _toggle_codex() -> void:
	_codex_open = not _codex_open
	if _codex_open:
		var CodexScript: GDScript = preload("res://scripts/ui/codex.gd")
		var codex := Control.new()
		codex.name = "CodexOverlay"
		codex.set_script(CodexScript)
		$HUD.add_child(codex)
	else:
		var codex: Node = $HUD.get_node_or_null("CodexOverlay")
		if codex:
			codex.queue_free()


func _toggle_interior() -> void:
	_interior_open = not _interior_open
	if _interior_open:
		var path := "res://scenes/ship_interior/ship_interior.gd"
		if ResourceLoader.exists(path):
			var InteriorScript: GDScript = load(path)
			var interior := Control.new()
			interior.name = "InteriorOverlay"
			interior.set_script(InteriorScript)
			$HUD.add_child(interior)
	else:
		var interior: Node = $HUD.get_node_or_null("InteriorOverlay")
		if interior:
			interior.queue_free()


func _toggle_tactical_pause() -> void:
	if Engine.time_scale < 1.0:
		Engine.time_scale = 1.0
		EventBus.notification_requested.emit("Velocidad normal", "info")
	else:
		Engine.time_scale = 0.1
		EventBus.notification_requested.emit("PAUSA TÁCTICA", "combat")


func _spawn_planets() -> void:
	for i in system_data.planets.size():
		var planet_info: Dictionary = system_data.planets[i]
		var planet := _create_planet(planet_info, i)
		planets_container.add_child(planet)


func _create_planet(info: Dictionary, index: int) -> Node2D:
	var node := Node2D.new()
	node.name = info.get("name", "Planet_%d" % index)

	# Position in orbit around center
	var orbit_radius := 800.0 + index * 600.0
	var angle := index * TAU / maxf(system_data.planets.size(), 1) + randf() * 0.5
	node.position = Vector2(cos(angle), sin(angle)) * orbit_radius

	# Planet sprite
	var sprite := Sprite2D.new()
	var sprite_idx := clampi(info.get("sprite_index", 0), 0, 9)
	sprite.texture = load("res://assets/kenney_planets/Planets/planet%02d.png" % sprite_idx)
	sprite.scale = Vector2(0.5, 0.5)
	node.add_child(sprite)

	# Interaction area (if has surface)
	if info.get("has_surface", false):
		var area := Area2D.new()
		var col := CollisionShape2D.new()
		var shape := CircleShape2D.new()
		shape.radius = 120.0
		col.shape = shape
		area.add_child(col)
		area.add_to_group("planets")
		area.set_meta("planet_data", info)
		node.add_child(area)

		# Label
		var lbl := Label.new()
		lbl.text = info.get("name", "Planeta")
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.position = Vector2(-60, 80)
		lbl.add_theme_font_size_override("font_size", 14)
		lbl.add_theme_color_override("font_color", Color(0.7, 0.8, 0.9, 0.7))
		node.add_child(lbl)

	return node


func _spawn_stations() -> void:
	for i in system_data.stations.size():
		var station_info: Dictionary = system_data.stations[i]
		var station := _create_station(station_info, i)
		stations_container.add_child(station)


func _create_station(info: Dictionary, index: int) -> Node2D:
	var node := Node2D.new()
	node.name = info.get("name", "Station_%d" % index)

	# Position near a planet or at a distance
	var angle := randf() * TAU
	var dist := 500.0 + index * 400.0 + randf() * 200.0
	node.position = Vector2(cos(angle), sin(angle)) * dist

	# Station sprite
	var sprite := Sprite2D.new()
	var station_sprite_idx := (index % 5) + 1  # Use station sprites 1-5
	sprite.texture = load(
		"res://assets/kenney_space-shooter-extension/PNG/Sprites/Station/spaceStation_%03d.png" % station_sprite_idx
	)
	node.add_child(sprite)

	# Interaction area
	var area := Area2D.new()
	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 80.0
	col.shape = shape
	area.add_child(col)
	area.add_to_group("stations")
	area.set_meta("station_data", info)
	node.add_child(area)

	# Label
	var lbl := Label.new()
	lbl.text = info.get("name", "Estación")
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.position = Vector2(-80, 50)
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", Color(0.9, 0.8, 0.5, 0.9))
	lbl.custom_minimum_size = Vector2(160, 20)
	node.add_child(lbl)

	return node


func _spawn_asteroids() -> void:
	for i in ASTEROID_COUNT:
		var asteroid := _create_asteroid()
		asteroids_container.add_child(asteroid)


func _create_asteroid() -> StaticBody2D:
	var body := StaticBody2D.new()
	var angle := randf() * TAU
	var dist := randf_range(300, 3000)
	body.position = Vector2(cos(angle), sin(angle)) * dist

	var sprite := Sprite2D.new()
	var meteor_types := ["meteorBrown_big1", "meteorBrown_big2", "meteorBrown_big3",
		"meteorBrown_big4", "meteorGrey_big1", "meteorGrey_big2",
		"meteorBrown_med1", "meteorGrey_med1", "meteorBrown_small1", "meteorGrey_small1"]
	var meteor_name: String = meteor_types[randi() % meteor_types.size()]
	sprite.texture = load("res://assets/kenney_space-shooter-redux/PNG/Meteors/%s.png" % meteor_name)
	sprite.rotation = randf() * TAU
	var s := randf_range(0.5, 1.5)
	sprite.scale = Vector2(s, s)
	body.add_child(sprite)

	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 20.0 * s
	col.shape = shape
	body.add_child(col)

	return body


func _spawn_enemies() -> void:
	# Spawn based on danger level
	var enemy_count := 0
	match system_data.danger:
		StarSystemData.DangerLevel.SEGURO: enemy_count = 0
		StarSystemData.DangerLevel.BAJO: enemy_count = randi_range(1, 3)
		StarSystemData.DangerLevel.MEDIO: enemy_count = randi_range(3, 6)
		StarSystemData.DangerLevel.ALTO: enemy_count = randi_range(5, 10)
		StarSystemData.DangerLevel.EXTREMO: enemy_count = randi_range(8, 15)

	for i in enemy_count:
		var enemy := _create_enemy()
		enemies_container.add_child(enemy)


func _create_enemy() -> CharacterBody2D:
	var EnemyShipScript: GDScript = preload("res://scripts/entities/enemy_ship.gd")
	var enemy := CharacterBody2D.new()
	enemy.set_script(EnemyShipScript)
	var angle := randf() * TAU
	var dist := randf_range(800, 3000)
	enemy.position = Vector2(cos(angle), sin(angle)) * dist

	# Randomize stats based on danger
	var danger_mult := 1.0
	match system_data.danger:
		StarSystemData.DangerLevel.BAJO: danger_mult = 0.7
		StarSystemData.DangerLevel.MEDIO: danger_mult = 1.0
		StarSystemData.DangerLevel.ALTO: danger_mult = 1.5
		StarSystemData.DangerLevel.EXTREMO: danger_mult = 2.5

	enemy.hp = randf_range(30, 80) * danger_mult
	enemy.hp_max = enemy.hp
	enemy.damage = randf_range(5, 15) * danger_mult
	enemy.speed = randf_range(120, 250)
	enemy.fire_rate = randf_range(0.4, 1.0)
	enemy.xp_reward = int(20 * danger_mult)
	enemy.credit_reward = int(30 * danger_mult + randf_range(0, 40))
	enemy.faction_id = system_data.controlling_faction

	var sprite := Sprite2D.new()
	sprite.name = "Sprite2D"
	var enemy_sprites := [
		"enemyBlack1", "enemyBlack2", "enemyBlue1", "enemyBlue3",
		"enemyGreen1", "enemyGreen4", "enemyRed1", "enemyRed3"
	]
	var enemy_sprite_name: String = enemy_sprites[randi() % enemy_sprites.size()]
	sprite.texture = load("res://assets/kenney_space-shooter-redux/PNG/Enemies/%s.png" % enemy_sprite_name)
	enemy.add_child(sprite)

	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 25.0
	col.shape = shape
	enemy.add_child(col)

	return enemy


func _generate_star_background() -> void:
	# Generate random stars as small sprites in parallax layers
	for layer_i in 3:
		var parallax_layer := ParallaxLayer.new()
		parallax_layer.motion_scale = Vector2(0.1 + layer_i * 0.2, 0.1 + layer_i * 0.2)
		parallax_layer.motion_mirroring = Vector2(4000, 4000)

		var stars := Node2D.new()
		for _i in int(STAR_BG_COUNT / 3.0):
			var star := ColorRect.new()
			var size := randf_range(1, 3 - layer_i)
			star.custom_minimum_size = Vector2(size, size)
			star.size = Vector2(size, size)
			star.position = Vector2(randf_range(-2000, 2000), randf_range(-2000, 2000))
			star.color = Color(
				randf_range(0.7, 1.0),
				randf_range(0.7, 1.0),
				randf_range(0.8, 1.0),
				randf_range(0.3, 0.9)
			)
			stars.add_child(star)

		parallax_layer.add_child(stars)
		parallax_bg.add_child(parallax_layer)


func _on_weapon_fired(weapon: WeaponData, pos: Vector2, dir: Vector2) -> void:
	var projectile := _create_projectile(weapon, pos, dir)
	projectiles_container.add_child(projectile)


func _create_projectile(weapon: WeaponData, pos: Vector2, dir: Vector2) -> Area2D:
	var ProjectileScript: GDScript = preload("res://scripts/entities/projectile.gd")
	var proj: Area2D = Area2D.new()
	proj.set_script(ProjectileScript)
	proj.position = pos
	proj.rotation = dir.angle() + PI / 2

	var sprite := Sprite2D.new()
	if ResourceLoader.exists(weapon.projectile_sprite):
		sprite.texture = load(weapon.projectile_sprite) as Texture2D
	sprite.modulate = weapon.projectile_color
	proj.add_child(sprite)

	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(4, 16)
	col.shape = shape
	proj.add_child(col)

	proj.direction = dir
	proj.speed = weapon.projectile_speed

	# Determine if this is a player or enemy projectile based on origin
	var is_from_player: bool = pos.distance_to(player_ship.global_position) < 100
	proj.is_player_projectile = is_from_player
	var dmg_mult: float = GameManager.player_data.ship.get_effective_weapon_damage_mult() if is_from_player else 1.0
	proj.damage = weapon.damage * dmg_mult
	match weapon.weapon_type:
		WeaponData.WeaponType.BALLISTIC:
			proj.damage_type = "ballistic"
		WeaponData.WeaponType.ENERGY:
			proj.damage_type = "energy"
		WeaponData.WeaponType.MISSILE:
			proj.damage_type = "missile"

	if is_from_player:
		proj.collision_layer = 8   # player projectile layer
		proj.collision_mask = 4    # detect enemies (layer 4)
	else:
		proj.collision_layer = 16  # enemy projectile layer
		proj.collision_mask = 1    # detect player (layer 1)

	return proj


func _on_interaction_available(_target: Node, label: String) -> void:
	interaction_label.text = "[E] %s" % label
	interaction_label.visible = true


func _on_interaction_cleared() -> void:
	interaction_label.visible = false


func _on_player_docked(station_data: Dictionary) -> void:
	GameManager.current_station_id = station_data.get("id", "")
	EventBus.player_docked.emit(null)
	AudioManager.play_sfx("res://assets/kenney_sci-fi-sounds/Audio/doorOpen_000.ogg")
	SceneManager.change_scene("res://scenes/station/station.tscn")
