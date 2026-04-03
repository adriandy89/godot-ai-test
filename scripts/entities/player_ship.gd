## Player ship controller — 360° movement with thrust physics.
extends CharacterBody2D

signal docked(station_data: Dictionary)
signal interaction_available(target: Node, label: String)
signal interaction_cleared

const DRIFT_DAMPING := 0.98

var ship_data: ShipData
var _thrust := 0.0
var _rotation_input := 0.0
var _firing := false
var _fire_timers: Array[float] = []
var _interaction_target: Node = null
var _engine_particles: GPUParticles2D
var _is_dead := false

# Energy distribution (0-1 each, must sum to ~1)
var energy_shields := 0.34
var energy_weapons := 0.33
var energy_engines := 0.33

@onready var sprite: Sprite2D = $Sprite2D
@onready var collision: CollisionShape2D = $CollisionShape
@onready var weapon_mount: Marker2D = $WeaponMount
@onready var shield_sprite: Sprite2D = $ShieldSprite
@onready var interaction_area: Area2D = $InteractionArea
@onready var camera: Camera2D = $Camera2D


func _ready() -> void:
	ship_data = GameManager.player_data.ship
	_update_sprite()
	_init_weapons()

	interaction_area.area_entered.connect(_on_interaction_enter)
	interaction_area.area_exited.connect(_on_interaction_exit)

	# Shield visual
	shield_sprite.visible = false
	shield_sprite.modulate = Color(0.3, 0.6, 1.0, 0.3)

	# Engine particles
	_engine_particles = GPUParticles2D.new()
	_engine_particles.position = Vector2(0, 30)
	_engine_particles.amount = 20
	_engine_particles.lifetime = 0.4
	_engine_particles.emitting = false
	add_child(_engine_particles)


func _physics_process(delta: float) -> void:
	if _is_dead:
		return
	_handle_input()
	_apply_movement(delta)
	_handle_weapons(delta)
	_regenerate(delta)
	_update_shield_visual()


func _handle_input() -> void:
	_rotation_input = Input.get_axis("ship_left", "ship_right")
	_thrust = Input.get_action_strength("ship_thrust")
	_firing = Input.is_action_pressed("ship_fire")

	if Input.is_action_just_pressed("ship_interact") and _interaction_target:
		_interact_with_target()

	# Energy distribution shortcuts
	if Input.is_action_just_pressed("energy_shields"):
		_redistribute_energy(0.6, 0.2, 0.2)
	elif Input.is_action_just_pressed("energy_weapons"):
		_redistribute_energy(0.2, 0.6, 0.2)
	elif Input.is_action_just_pressed("energy_engines"):
		_redistribute_energy(0.2, 0.2, 0.6)
	elif Input.is_action_just_pressed("energy_balanced"):
		_redistribute_energy(0.34, 0.33, 0.33)


func _apply_movement(delta: float) -> void:
	var effective_speed := ship_data.get_effective_speed() * (0.7 + energy_engines * 0.6)
	var effective_accel := ship_data.acceleration * (0.7 + energy_engines * 0.6)

	# Rotation
	rotation += _rotation_input * ship_data.rotation_speed * delta

	# Thrust
	if _thrust > 0:
		var direction := Vector2.UP.rotated(rotation)
		velocity += direction * effective_accel * _thrust * delta
		velocity = velocity.limit_length(effective_speed)
		_engine_particles.emitting = true
	else:
		_engine_particles.emitting = false

	# Damping (space drift)
	velocity *= DRIFT_DAMPING

	move_and_slide()


func _handle_weapons(delta: float) -> void:
	if not _firing or ship_data.weapons.is_empty():
		return

	for i in ship_data.weapons.size():
		if i >= _fire_timers.size():
			break
		_fire_timers[i] -= delta
		if _fire_timers[i] <= 0:
			var weapon: WeaponData = ship_data.weapons[i]
			if _try_fire_weapon(weapon):
				var effective_rate := weapon.fire_rate / (0.7 + energy_weapons * 0.6)
				_fire_timers[i] = effective_rate


func _try_fire_weapon(weapon: WeaponData) -> bool:
	# Check energy
	var effective_cost := weapon.energy_cost * (1.3 - energy_weapons * 0.6)
	if ship_data.energy < effective_cost:
		return false

	# Check ammo
	if weapon.uses_ammo and weapon.ammo <= 0:
		return false

	ship_data.energy -= effective_cost
	if weapon.uses_ammo:
		weapon.ammo -= 1

	# Spawn projectile
	var dir := Vector2.UP.rotated(rotation)
	var spread := deg_to_rad(weapon.spread_angle) * randf_range(-1, 1)
	dir = dir.rotated(spread)

	EventBus.weapon_fired.emit(weapon, weapon_mount.global_position, dir)
	AudioManager.play_sfx(weapon.fire_sound, -5.0, randf_range(0.9, 1.1))
	return true


func _regenerate(delta: float) -> void:
	# Shield regen (boosted by energy allocation)
	var shield_regen_mult := 0.5 + energy_shields * 1.5
	ship_data.shield = minf(
		ship_data.shield + ship_data.get_effective_shield_regen() * shield_regen_mult * delta,
		ship_data.shield_max
	)

	# Energy regen
	ship_data.energy = minf(
		ship_data.energy + ship_data.energy_regen * delta,
		ship_data.energy_max
	)


func _redistribute_energy(shields: float, weapons: float, engines: float) -> void:
	energy_shields = shields
	energy_weapons = weapons
	energy_engines = engines
	EventBus.energy_redistributed.emit(shields, weapons, engines)


func take_damage(amount: float, damage_type := "energy") -> void:
	if _is_dead:
		return
	var actual := ship_data.take_damage(amount, damage_type)
	EventBus.player_ship_damaged.emit(actual, damage_type)
	_update_sprite()

	# Damage number (player damage is always red, bigger)
	if get_parent() and actual > 0:
		var dmg_label := Label.new()
		dmg_label.text = "-" + str(int(actual))
		dmg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dmg_label.add_theme_font_size_override("font_size", 24)
		dmg_label.add_theme_constant_override("outline_size", 4)
		dmg_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		dmg_label.add_theme_color_override("font_color", Color(1, 0.15, 0.15))
		dmg_label.position = global_position + Vector2(randf_range(-25, 25), -35)
		dmg_label.scale = Vector2(0.5, 0.5)
		dmg_label.z_index = 10
		get_parent().add_child(dmg_label)
		var dmg_tween := get_parent().create_tween()
		dmg_tween.tween_property(dmg_label, "scale", Vector2(1.3, 1.3), 0.1).set_ease(Tween.EASE_OUT)
		dmg_tween.tween_property(dmg_label, "scale", Vector2(1.0, 1.0), 0.1)
		dmg_tween.parallel().tween_property(dmg_label, "position:y", dmg_label.position.y - 70, 1.0).set_ease(Tween.EASE_OUT)
		dmg_tween.parallel().tween_property(dmg_label, "modulate:a", 0.0, 1.0).set_delay(0.3)
		dmg_tween.tween_callback(dmg_label.queue_free)

	# Screen shake
	if camera and camera.has_method("shake"):
		camera.shake(6.0)

	# Flash sprite
	if sprite:
		sprite.modulate = Color(1, 0.3, 0.3)
		var tween := create_tween()
		tween.tween_property(sprite, "modulate", Color.WHITE, 0.2)

	AudioManager.play_sfx(
		"res://assets/kenney_sci-fi-sounds/Audio/impactMetal_%03d.ogg" % randi_range(0, 4),
		-6.0
	)

	if ship_data.is_destroyed() and not _is_dead:
		_die()


func _die() -> void:
	_is_dead = true
	velocity = Vector2.ZERO

	# Explosion
	var explosion := AnimatedSprite2D.new()
	var frames := SpriteFrames.new()
	frames.add_animation(&"explode")
	frames.set_animation_speed(&"explode", 25)
	frames.set_animation_loop(&"explode", false)
	for i in 20:
		var path := "res://assets/kenney_space-shooter-redux/PNG/Effects/fire%02d.png" % i
		if ResourceLoader.exists(path):
			frames.add_frame(&"explode", load(path) as Texture2D)
	explosion.sprite_frames = frames
	explosion.scale = Vector2(2.5, 2.5)
	explosion.z_index = 5
	add_child(explosion)
	explosion.play(&"explode")

	AudioManager.play_sfx("res://assets/kenney_sci-fi-sounds/Audio/explosionCrunch_000.ogg", 0.0)

	if camera and camera.has_method("shake"):
		camera.shake(15.0)

	# Hide ship sprite
	if sprite:
		sprite.visible = false
	if shield_sprite:
		shield_sprite.visible = false

	EventBus.player_died.emit()

	# Show game over UI after a short delay
	get_tree().create_timer(1.5).timeout.connect(_show_game_over)


func _show_game_over() -> void:
	# Pause game
	get_tree().paused = true

	# Create game over overlay
	var overlay := CanvasLayer.new()
	overlay.layer = 50
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().current_scene.add_child(overlay)

	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.7)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.add_child(bg)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_CENTER)
	vbox.grow_horizontal = Control.GROW_DIRECTION_BOTH
	vbox.grow_vertical = Control.GROW_DIRECTION_BOTH
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 20)
	overlay.add_child(vbox)

	var title := Label.new()
	title.text = "NAVE DESTRUIDA"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 48)
	title.add_theme_color_override("font_color", Color(1, 0.2, 0.2))
	vbox.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Tu nave ha sido destruida en %s" % GameManager.current_system_id
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 18)
	subtitle.add_theme_color_override("font_color", Color(0.7, 0.7, 0.8))
	vbox.add_child(subtitle)

	var stats := Label.new()
	stats.text = "Enemigos eliminados: %d | Créditos: %d | Nivel: %d" % [
		GameManager.player_data.enemies_destroyed,
		GameManager.player_data.credits,
		GameManager.player_data.level
	]
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats.add_theme_color_override("font_color", Color(0.6, 0.6, 0.7))
	vbox.add_child(stats)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 20)
	vbox.add_child(spacer)

	var btn_load := Button.new()
	btn_load.text = "  CARGAR ÚLTIMA PARTIDA  "
	btn_load.custom_minimum_size = Vector2(300, 50)
	btn_load.process_mode = Node.PROCESS_MODE_ALWAYS
	btn_load.pressed.connect(func():
		get_tree().paused = false
		if GameManager.load_game(0):
			SceneManager.change_scene("res://scenes/galaxy_map/galaxy_map.tscn")
		else:
			SceneManager.change_scene("res://scenes/main_menu/main_menu.tscn")
	)
	vbox.add_child(btn_load)

	var btn_menu := Button.new()
	btn_menu.text = "  MENÚ PRINCIPAL  "
	btn_menu.custom_minimum_size = Vector2(300, 50)
	btn_menu.process_mode = Node.PROCESS_MODE_ALWAYS
	btn_menu.pressed.connect(func():
		get_tree().paused = false
		SceneManager.change_scene("res://scenes/main_menu/main_menu.tscn")
	)
	vbox.add_child(btn_menu)


func _update_sprite() -> void:
	if not sprite or not ship_data:
		return
	# Show damage sprite based on HP percentage
	var hp_pct := ship_data.hp / ship_data.hp_max
	if hp_pct > 0.66 or ship_data.damage_sprites.is_empty():
		sprite.texture = load(ship_data.sprite_path)
	elif hp_pct > 0.33 and ship_data.damage_sprites.size() > 0:
		sprite.texture = load(ship_data.damage_sprites[0])
	elif ship_data.damage_sprites.size() > 1:
		sprite.texture = load(ship_data.damage_sprites[1])


func _update_shield_visual() -> void:
	if ship_data.shield > 0:
		shield_sprite.visible = true
		shield_sprite.modulate.a = (ship_data.shield / ship_data.shield_max) * 0.3
	else:
		shield_sprite.visible = false


func _init_weapons() -> void:
	_fire_timers.clear()
	for w in ship_data.weapons:
		_fire_timers.append(0.0)


func _on_interaction_enter(area: Area2D) -> void:
	# Store the Area2D directly since it has groups and meta
	_interaction_target = area
	var label := "Interactuar"
	if area.is_in_group("stations"):
		label = "Atracar en estación"
	elif area.is_in_group("planets"):
		label = "Aterrizar"
	interaction_available.emit(_interaction_target, label)


func _on_interaction_exit(area: Area2D) -> void:
	if area == _interaction_target:
		_interaction_target = null
		interaction_cleared.emit()


func _interact_with_target() -> void:
	if not _interaction_target or not is_instance_valid(_interaction_target):
		return
	if _interaction_target.is_in_group("stations"):
		var station_meta: Dictionary = _interaction_target.get_meta("station_data", {})
		docked.emit(station_meta)
	elif _interaction_target.is_in_group("planets"):
		var planet_meta: Dictionary = _interaction_target.get_meta("planet_data", {})
		if planet_meta.get("has_surface", false):
			GameManager.current_station_id = ""  # not a station
			var planet_scene_path := "res://scenes/planet_surface/planet_surface.tscn"
			if ResourceLoader.exists(planet_scene_path):
				SceneManager.change_scene(planet_scene_path)
			else:
				EventBus.notification_requested.emit("Superficie no explorable (aún)", "info")
	elif _interaction_target.has_method("interact"):
		_interaction_target.interact()
