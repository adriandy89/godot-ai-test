## Character controller for planet surface exploration.
## Used for both player-controlled and AI squad members.
extends CharacterBody2D

signal died(who: CharacterBody2D)
signal hp_changed(current: float, maximum: float)

@export var hp: float = 100.0
@export var hp_max: float = 100.0
@export var speed: float = 200.0
@export var damage: float = 10.0
@export var attack_range: float = 250.0
@export var attack_rate: float = 0.6
@export var is_player_controlled: bool = false
@export var character_name: String = "Astronauta"
@export var portrait_index: int = 1

var follow_target: Node2D = null
var follow_offset: Vector2 = Vector2.ZERO
var attack_target: Node2D = null
var is_dead: bool = false

var _attack_timer: float = 0.0
var _sprite: Sprite2D = null
var _flash_tween: Tween = null

# Follow behavior
const FOLLOW_DISTANCE: float = 80.0
const FOLLOW_DEADZONE: float = 40.0


func _ready() -> void:
	if is_player_controlled:
		add_to_group("player")
	else:
		add_to_group("squad")
	add_to_group("friendlies")

	collision_layer = 1
	collision_mask = 1 | 4  # world + enemies

	# Find sprite child if present
	for child in get_children():
		if child is Sprite2D:
			_sprite = child as Sprite2D
			break


func _physics_process(delta: float) -> void:
	if is_dead:
		return

	_attack_timer = maxf(_attack_timer - delta, 0.0)

	if is_player_controlled:
		_process_player_movement()
	else:
		_process_follow_ai(delta)

	_process_combat(delta)
	move_and_slide()


func _process_player_movement() -> void:
	var input_dir: Vector2 = Vector2.ZERO
	if Input.is_key_pressed(KEY_W):
		input_dir.y -= 1.0
	if Input.is_key_pressed(KEY_S):
		input_dir.y += 1.0
	if Input.is_key_pressed(KEY_A):
		input_dir.x -= 1.0
	if Input.is_key_pressed(KEY_D):
		input_dir.x += 1.0

	if input_dir.length_squared() > 0:
		input_dir = input_dir.normalized()
		velocity = input_dir * speed
		# Face movement direction
		if _sprite:
			_sprite.rotation = input_dir.angle() + PI / 2.0
	else:
		velocity = velocity.move_toward(Vector2.ZERO, speed * 0.2)


func _process_follow_ai(_delta: float) -> void:
	if not follow_target or not is_instance_valid(follow_target):
		velocity = velocity.move_toward(Vector2.ZERO, speed * 0.1)
		return

	var target_pos: Vector2 = follow_target.global_position + follow_offset
	var dist: float = global_position.distance_to(target_pos)

	if dist > FOLLOW_DEADZONE:
		var dir: Vector2 = global_position.direction_to(target_pos)
		# Move faster when further away
		var speed_mult: float = clampf(dist / FOLLOW_DISTANCE, 0.5, 1.8)
		velocity = dir * speed * speed_mult
		if _sprite:
			_sprite.rotation = dir.angle() + PI / 2.0
	else:
		velocity = velocity.move_toward(Vector2.ZERO, speed * 0.15)


func _process_combat(_delta: float) -> void:
	if is_player_controlled:
		return  # Player attacks via scene input handling

	# Squad AI auto-attacks nearby enemies
	if attack_target and is_instance_valid(attack_target):
		var dist: float = global_position.distance_to(attack_target.global_position)
		if dist > attack_range * 1.5:
			attack_target = null
		elif dist <= attack_range and _attack_timer <= 0.0:
			_fire_at(attack_target)
	else:
		attack_target = _find_nearest_enemy()


func _find_nearest_enemy() -> Node2D:
	var enemies: Array[Node] = get_tree().get_nodes_in_group("surface_enemies")
	var closest: Node2D = null
	var closest_dist: float = attack_range * 1.2
	for enemy_node in enemies:
		var enemy: Node2D = enemy_node as Node2D
		if not is_instance_valid(enemy):
			continue
		if enemy.has_method("is_alive") and not enemy.is_alive():
			continue
		var d: float = global_position.distance_to(enemy.global_position)
		if d < closest_dist:
			closest_dist = d
			closest = enemy
	return closest


func _fire_at(target: Node2D) -> void:
	_attack_timer = attack_rate
	if target.has_method("take_damage"):
		target.take_damage(damage, "energy")
	# Visual: brief line flash
	_spawn_attack_line(target.global_position)
	AudioManager.play_sfx(
		"res://assets/kenney_sci-fi-sounds/Audio/laserSmall_000.ogg",
		-15.0, randf_range(0.9, 1.1)
	)


func _spawn_attack_line(target_pos: Vector2) -> void:
	var line := Line2D.new()
	line.width = 2.0
	line.default_color = Color(0.3, 0.8, 1.0, 0.8)
	line.add_point(global_position)
	line.add_point(target_pos)
	line.z_index = 5
	get_parent().add_child(line)

	var tween: Tween = line.create_tween()
	tween.tween_property(line, "modulate:a", 0.0, 0.15)
	tween.tween_callback(line.queue_free)


func take_damage(amount: float, _damage_type: String = "energy") -> void:
	if is_dead:
		return

	hp = maxf(hp - amount, 0.0)
	hp_changed.emit(hp, hp_max)

	# Flash red
	if _sprite:
		if _flash_tween and _flash_tween.is_valid():
			_flash_tween.kill()
		_sprite.modulate = Color.RED
		_flash_tween = create_tween()
		_flash_tween.tween_property(_sprite, "modulate", Color.WHITE, 0.2)

	AudioManager.play_sfx(
		"res://assets/kenney_sci-fi-sounds/Audio/impactMetal_%03d.ogg" % randi_range(0, 4),
		-12.0, randf_range(0.9, 1.1)
	)

	if hp <= 0.0:
		_die()


func heal(amount: float) -> void:
	if is_dead:
		return
	hp = minf(hp + amount, hp_max)
	hp_changed.emit(hp, hp_max)


func is_alive() -> bool:
	return not is_dead


func _die() -> void:
	is_dead = true
	died.emit(self)

	collision_layer = 0
	collision_mask = 0
	velocity = Vector2.ZERO

	if _sprite:
		var tween: Tween = create_tween()
		tween.tween_property(_sprite, "modulate:a", 0.0, 0.5)
		tween.tween_callback(queue_free)
	else:
		queue_free()
