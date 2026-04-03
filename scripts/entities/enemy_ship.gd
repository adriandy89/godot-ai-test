## Enemy ship AI — patrols, chases player, fires weapons.
extends CharacterBody2D

enum AIState { IDLE, PATROL, CHASE, ATTACK, FLEE, DEAD }

@export var hp := 50.0
@export var hp_max := 50.0
@export var damage := 10.0
@export var speed := 200.0
@export var rotation_speed := 2.5
@export var fire_rate := 0.5
@export var fire_range := 500.0
@export var detect_range := 800.0
@export var flee_hp_threshold := 0.2
@export var xp_reward := 30
@export var credit_reward := 50
@export var faction_id := ""
@export var projectile_sprite := "res://assets/kenney_space-shooter-redux/PNG/Lasers/laserRed01.png"
@export var projectile_color := Color.RED

var state := AIState.PATROL
var _fire_timer := 0.0
var _patrol_target := Vector2.ZERO
var _patrol_timer := 0.0
var _player: Node2D = null

@onready var sprite: Sprite2D = $Sprite2D

var _health_bar: ProgressBar
var _health_bar_bg: ColorRect


func _ready() -> void:
	add_to_group("enemies")
	_pick_patrol_target()
	collision_layer = 4  # enemy layer
	collision_mask = 1   # world layer
	_create_health_bar()


func _create_health_bar() -> void:
	# Background
	_health_bar_bg = ColorRect.new()
	_health_bar_bg.color = Color(0.15, 0.15, 0.15, 0.8)
	_health_bar_bg.custom_minimum_size = Vector2(50, 6)
	_health_bar_bg.size = Vector2(50, 6)
	_health_bar_bg.position = Vector2(-25, -45)
	_health_bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_health_bar_bg)

	# Health bar
	_health_bar = ProgressBar.new()
	_health_bar.custom_minimum_size = Vector2(48, 4)
	_health_bar.size = Vector2(48, 4)
	_health_bar.position = Vector2(-24, -44)
	_health_bar.min_value = 0
	_health_bar.max_value = 100
	_health_bar.value = 100
	_health_bar.show_percentage = false
	_health_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Style the bar with red/green colors
	var fill_style := StyleBoxFlat.new()
	fill_style.bg_color = Color(0.1, 0.9, 0.2)
	fill_style.corner_radius_top_left = 1
	fill_style.corner_radius_top_right = 1
	fill_style.corner_radius_bottom_left = 1
	fill_style.corner_radius_bottom_right = 1
	_health_bar.add_theme_stylebox_override("fill", fill_style)
	var bg_style := StyleBoxFlat.new()
	bg_style.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	_health_bar.add_theme_stylebox_override("background", bg_style)
	add_child(_health_bar)


func _update_health_bar() -> void:
	if not _health_bar:
		return
	var pct := hp / hp_max * 100.0
	_health_bar.value = pct
	# Color shift: green -> yellow -> red
	var fill: StyleBoxFlat = _health_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if fill:
		if pct > 60:
			fill.bg_color = Color(0.1, 0.9, 0.2)
		elif pct > 30:
			fill.bg_color = Color(0.9, 0.8, 0.1)
		else:
			fill.bg_color = Color(0.9, 0.15, 0.1)
	# Hide bar if full
	_health_bar.visible = hp < hp_max
	_health_bar_bg.visible = hp < hp_max


func _physics_process(delta: float) -> void:
	if state == AIState.DEAD:
		return

	_find_player()
	_update_state()
	_execute_state(delta)
	_handle_firing(delta)
	_update_health_bar()
	move_and_slide()

	# Keep health bar upright (don't rotate with ship)
	if _health_bar:
		_health_bar.rotation = -rotation
		_health_bar_bg.rotation = -rotation


func _find_player() -> void:
	if _player and is_instance_valid(_player):
		return
	var players := get_tree().get_nodes_in_group("player")
	if players.size() > 0:
		_player = players[0]


func _update_state() -> void:
	if hp <= 0:
		state = AIState.DEAD
		return

	if hp / hp_max < flee_hp_threshold:
		state = AIState.FLEE
		return

	if _player and is_instance_valid(_player):
		var dist := global_position.distance_to(_player.global_position)
		if dist < fire_range:
			state = AIState.ATTACK
		elif dist < detect_range:
			state = AIState.CHASE
		else:
			state = AIState.PATROL
	else:
		state = AIState.PATROL


func _execute_state(delta: float) -> void:
	match state:
		AIState.PATROL:
			_do_patrol(delta)
		AIState.CHASE:
			_do_chase(delta)
		AIState.ATTACK:
			_do_attack(delta)
		AIState.FLEE:
			_do_flee(delta)


func _do_patrol(delta: float) -> void:
	_patrol_timer -= delta
	if _patrol_timer <= 0 or global_position.distance_to(_patrol_target) < 50:
		_pick_patrol_target()

	_rotate_toward(_patrol_target, delta)
	velocity = Vector2.UP.rotated(rotation) * speed * 0.5
	velocity *= 0.98


func _do_chase(delta: float) -> void:
	if not _player or not is_instance_valid(_player):
		return
	_rotate_toward(_player.global_position, delta)
	velocity = Vector2.UP.rotated(rotation) * speed * 0.8


func _do_attack(delta: float) -> void:
	if not _player or not is_instance_valid(_player):
		return
	_rotate_toward(_player.global_position, delta)
	# Maintain distance
	var dist := global_position.distance_to(_player.global_position)
	if dist < fire_range * 0.4:
		velocity = Vector2.UP.rotated(rotation) * -speed * 0.3  # back off
	elif dist > fire_range * 0.8:
		velocity = Vector2.UP.rotated(rotation) * speed * 0.5
	else:
		# Strafe
		velocity = Vector2.RIGHT.rotated(rotation) * speed * 0.3
	velocity *= 0.95


func _do_flee(delta: float) -> void:
	if _player and is_instance_valid(_player):
		var away := global_position - _player.global_position
		var target := global_position + away.normalized() * 500
		_rotate_toward(target, delta)
	velocity = Vector2.UP.rotated(rotation) * speed


func _rotate_toward(target: Vector2, delta: float) -> void:
	var desired_angle := global_position.direction_to(target).angle() + PI / 2
	rotation = rotate_toward(rotation, desired_angle, rotation_speed * delta)


func _handle_firing(delta: float) -> void:
	_fire_timer -= delta
	if state != AIState.ATTACK or _fire_timer > 0:
		return
	if not _player or not is_instance_valid(_player):
		return

	_fire_timer = fire_rate

	var dir := Vector2.UP.rotated(rotation)
	var spread := randf_range(-0.1, 0.1)
	dir = dir.rotated(spread)

	# Create projectile via signal
	var weapon := WeaponData.new()
	weapon.damage = damage
	weapon.projectile_speed = 600.0
	weapon.projectile_sprite = projectile_sprite
	weapon.projectile_color = projectile_color
	weapon.weapon_type = WeaponData.WeaponType.ENERGY

	EventBus.weapon_fired.emit(weapon, global_position + dir * 30, dir)
	AudioManager.play_sfx("res://assets/kenney_sci-fi-sounds/Audio/laserRetro_000.ogg", -12.0, randf_range(0.8, 1.2))


func _pick_patrol_target() -> void:
	_patrol_target = global_position + Vector2(randf_range(-600, 600), randf_range(-600, 600))
	_patrol_timer = randf_range(3.0, 8.0)


func take_damage(amount: float, _damage_type := "energy") -> void:
	hp -= amount

	# Damage number (inline to avoid preload issues)
	_spawn_damage_number(amount, _damage_type)

	# Flash red
	if sprite:
		sprite.modulate = Color.RED
		var tween := create_tween()
		tween.tween_property(sprite, "modulate", Color.WHITE, 0.15)

	# Screen shake on hit
	var cam := get_viewport().get_camera_2d()
	if cam and cam.has_method("shake"):
		cam.shake(3.0)

	AudioManager.play_sfx(
		"res://assets/kenney_sci-fi-sounds/Audio/impactMetal_%03d.ogg" % randi_range(0, 4),
		-10.0, randf_range(0.9, 1.1)
	)

	if hp <= 0:
		_die()


func _spawn_damage_number(amount: float, dmg_type: String) -> void:
	var parent_node := get_parent()
	if not parent_node or not is_instance_valid(parent_node):
		return

	var label := Label.new()
	label.text = str(int(amount))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))

	var color := Color.WHITE
	match dmg_type:
		"ballistic": color = Color(1.0, 0.7, 0.15)
		"energy": color = Color(0.2, 0.8, 1.0)
		"missile": color = Color(1.0, 0.2, 0.2)
	label.add_theme_color_override("font_color", color)

	# Critical hit chance — bigger number
	var is_crit := randf() < 0.15
	if is_crit:
		label.text = str(int(amount)) + "!"
		label.add_theme_font_size_override("font_size", 30)
		label.add_theme_color_override("font_color", Color(1, 1, 0.2))

	var offset := Vector2(randf_range(-20, 20), randf_range(-30, -15))
	label.position = global_position + offset
	label.scale = Vector2(0.5, 0.5)  # Start small
	label.z_index = 10
	parent_node.add_child(label)

	var tween := parent_node.create_tween()
	# Pop-in scale
	tween.tween_property(label, "scale", Vector2(1.2, 1.2), 0.1).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "scale", Vector2(1.0, 1.0), 0.1)
	# Float up and fade
	tween.parallel().tween_property(label, "position:y", label.position.y - 60, 1.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 1.0).set_delay(0.4)
	tween.tween_callback(label.queue_free)


func _die() -> void:
	state = AIState.DEAD

	# Rewards
	if GameManager.player_data:
		GameManager.player_data.add_xp(xp_reward)
		GameManager.add_credits(credit_reward)
		GameManager.player_data.enemies_destroyed += 1

	# Faction reputation hit
	if not faction_id.is_empty():
		var faction: FactionData = DataManager.get_faction(faction_id)
		if faction:
			faction.modify_reputation(-5)

	# Spawn explosion at current position BEFORE queue_free
	var death_pos := global_position
	var parent_node := get_parent()

	# Emit signal (use self as Resource-compatible param to avoid null lambda crash)
	EventBus.enemy_destroyed.emit(null)

	# Spawn explosion effect safely
	_spawn_death_explosion(parent_node, death_pos)

	# Drop loot
	_drop_loot()

	# Death animation
	if sprite:
		var tween := create_tween()
		tween.tween_property(sprite, "modulate:a", 0.0, 0.3)
		tween.parallel().tween_property(sprite, "scale", Vector2(1.5, 1.5), 0.3)
		tween.tween_callback(queue_free)
	else:
		queue_free()


func _spawn_death_explosion(parent: Node, pos: Vector2) -> void:
	if not parent or not is_instance_valid(parent):
		return
	# Create explosion inline to avoid preload issues
	var explosion := AnimatedSprite2D.new()
	var frames := SpriteFrames.new()
	frames.add_animation(&"explode")
	frames.set_animation_speed(&"explode", 30)
	frames.set_animation_loop(&"explode", false)
	for i in 20:
		var path := "res://assets/kenney_space-shooter-redux/PNG/Effects/fire%02d.png" % i
		if ResourceLoader.exists(path):
			frames.add_frame(&"explode", load(path) as Texture2D)
	explosion.sprite_frames = frames
	explosion.position = pos
	explosion.scale = Vector2(1.5, 1.5)
	explosion.play(&"explode")
	explosion.animation_finished.connect(explosion.queue_free)
	parent.add_child(explosion)
	AudioManager.play_sfx(
		"res://assets/kenney_sci-fi-sounds/Audio/explosionCrunch_%03d.ogg" % randi_range(0, 4),
		-8.0, randf_range(0.8, 1.2)
	)
	# Screen shake
	var cam := get_viewport().get_camera_2d()
	if cam and cam.has_method("shake"):
		cam.shake(10.0)


func _drop_loot() -> void:
	if not GameManager.player_data:
		return
	if randf() < 0.4:
		var loot_items := ["hierro", "cobre", "electronicos", "repair_kit"]
		var item_id: String = loot_items[randi() % loot_items.size()]
		var qty: int = randi_range(1, 3)
		GameManager.player_data.add_cargo(item_id, qty)
		var item: ItemData = DataManager.get_item(item_id)
		var item_name: String = item.nombre if item else item_id
		EventBus.notification_requested.emit(
			"Recogido: %s x%d" % [item_name, qty],
			"loot"
		)
