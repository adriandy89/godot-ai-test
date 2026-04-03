## Enemy AI for planet surface exploration.
## Patrols an area, chases the player when detected, attacks when in range.
extends CharacterBody2D

enum AIState { PATROL, CHASE, ATTACK, DEAD }

signal died(who: CharacterBody2D)

@export var hp: float = 60.0
@export var hp_max: float = 60.0
@export var damage: float = 8.0
@export var speed: float = 120.0
@export var attack_range: float = 200.0
@export var detect_range: float = 400.0
@export var attack_rate: float = 0.8
@export var enemy_name: String = "Hostil"
@export var xp_reward: int = 15
@export var credit_reward: int = 20
@export var loot_table: Array[String] = []

var state: AIState = AIState.PATROL
var _attack_timer: float = 0.0
var _patrol_target: Vector2 = Vector2.ZERO
var _patrol_timer: float = 0.0
var _spawn_origin: Vector2 = Vector2.ZERO
var _target: Node2D = null
var _sprite: Sprite2D = null
var _flash_tween: Tween = null

const PATROL_RADIUS: float = 300.0
const PATROL_INTERVAL_MIN: float = 2.0
const PATROL_INTERVAL_MAX: float = 6.0
const LEASH_DISTANCE: float = 800.0


func _ready() -> void:
	add_to_group("surface_enemies")
	collision_layer = 4   # enemy layer
	collision_mask = 1    # world layer
	_spawn_origin = global_position
	_pick_patrol_target()

	# Find sprite child
	for child in get_children():
		if child is Sprite2D:
			_sprite = child as Sprite2D
			break


func _physics_process(delta: float) -> void:
	if state == AIState.DEAD:
		return

	_attack_timer = maxf(_attack_timer - delta, 0.0)
	_find_target()
	_update_state()
	_execute_state(delta)
	move_and_slide()


func _find_target() -> void:
	if _target and is_instance_valid(_target):
		# Validate target is alive
		if _target.has_method("is_alive") and not _target.is_alive():
			_target = null
		else:
			return

	# Search for closest friendly (player or squad)
	var friendlies: Array[Node] = get_tree().get_nodes_in_group("friendlies")
	var closest: Node2D = null
	var closest_dist: float = detect_range
	for node in friendlies:
		var friendly: Node2D = node as Node2D
		if not is_instance_valid(friendly):
			continue
		if friendly.has_method("is_alive") and not friendly.is_alive():
			continue
		var d: float = global_position.distance_to(friendly.global_position)
		if d < closest_dist:
			closest_dist = d
			closest = friendly
	_target = closest


func _update_state() -> void:
	if hp <= 0.0:
		state = AIState.DEAD
		return

	if _target and is_instance_valid(_target):
		var dist: float = global_position.distance_to(_target.global_position)
		# Leash: don't chase too far from spawn
		var dist_from_spawn: float = global_position.distance_to(_spawn_origin)
		if dist_from_spawn > LEASH_DISTANCE:
			_target = null
			state = AIState.PATROL
			return

		if dist <= attack_range:
			state = AIState.ATTACK
		elif dist <= detect_range:
			state = AIState.CHASE
		else:
			_target = null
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


func _do_patrol(delta: float) -> void:
	_patrol_timer -= delta
	if _patrol_timer <= 0.0 or global_position.distance_to(_patrol_target) < 30.0:
		_pick_patrol_target()

	var dir: Vector2 = global_position.direction_to(_patrol_target)
	velocity = dir * speed * 0.5
	if _sprite:
		_sprite.rotation = dir.angle() + PI / 2.0


func _do_chase(_delta: float) -> void:
	if not _target or not is_instance_valid(_target):
		return
	var dir: Vector2 = global_position.direction_to(_target.global_position)
	velocity = dir * speed
	if _sprite:
		_sprite.rotation = dir.angle() + PI / 2.0


func _do_attack(_delta: float) -> void:
	if not _target or not is_instance_valid(_target):
		return

	var dir: Vector2 = global_position.direction_to(_target.global_position)
	var dist: float = global_position.distance_to(_target.global_position)

	# Keep at ideal range
	if dist < attack_range * 0.4:
		velocity = -dir * speed * 0.4  # back off
	elif dist > attack_range * 0.8:
		velocity = dir * speed * 0.5
	else:
		# Strafe sideways
		velocity = dir.orthogonal() * speed * 0.3

	if _sprite:
		_sprite.rotation = dir.angle() + PI / 2.0

	# Fire
	if _attack_timer <= 0.0:
		_fire_at_target()


func _fire_at_target() -> void:
	if not _target or not is_instance_valid(_target):
		return
	_attack_timer = attack_rate

	if _target.has_method("take_damage"):
		_target.take_damage(damage, "energy")

	# Visual: attack line
	_spawn_attack_line(_target.global_position)
	AudioManager.play_sfx(
		"res://assets/kenney_sci-fi-sounds/Audio/laserRetro_000.ogg",
		-15.0, randf_range(0.8, 1.2)
	)


func _spawn_attack_line(target_pos: Vector2) -> void:
	var line := Line2D.new()
	line.width = 2.0
	line.default_color = Color(1.0, 0.3, 0.2, 0.8)
	line.add_point(global_position)
	line.add_point(target_pos)
	line.z_index = 5
	get_parent().add_child(line)

	var tween: Tween = line.create_tween()
	tween.tween_property(line, "modulate:a", 0.0, 0.15)
	tween.tween_callback(line.queue_free)


func _pick_patrol_target() -> void:
	var offset := Vector2(
		randf_range(-PATROL_RADIUS, PATROL_RADIUS),
		randf_range(-PATROL_RADIUS, PATROL_RADIUS)
	)
	_patrol_target = _spawn_origin + offset
	_patrol_timer = randf_range(PATROL_INTERVAL_MIN, PATROL_INTERVAL_MAX)


func take_damage(amount: float, _damage_type: String = "energy") -> void:
	if state == AIState.DEAD:
		return

	hp = maxf(hp - amount, 0.0)

	# Flash red
	if _sprite:
		if _flash_tween and _flash_tween.is_valid():
			_flash_tween.kill()
		_sprite.modulate = Color.RED
		_flash_tween = create_tween()
		_flash_tween.tween_property(_sprite, "modulate", Color.WHITE, 0.2)

	# Damage number
	var DmgNum: GDScript = preload("res://scripts/utils/damage_number.gd")
	DmgNum.spawn(get_parent(), global_position, amount, _damage_type)

	AudioManager.play_sfx(
		"res://assets/kenney_sci-fi-sounds/Audio/impactMetal_%03d.ogg" % randi_range(0, 4),
		-10.0, randf_range(0.9, 1.1)
	)

	if hp <= 0.0:
		_die()


func is_alive() -> bool:
	return state != AIState.DEAD


func _die() -> void:
	state = AIState.DEAD
	collision_layer = 0
	collision_mask = 0
	velocity = Vector2.ZERO
	died.emit(self)

	# Rewards
	GameManager.player_data.add_xp(xp_reward)
	GameManager.add_credits(credit_reward)
	GameManager.player_data.enemies_destroyed += 1

	# Drop loot
	if not loot_table.is_empty() and randf() < 0.5:
		var item_id: String = loot_table[randi() % loot_table.size()]
		var qty: int = randi_range(1, 3)
		if GameManager.player_data.add_cargo(item_id, qty):
			var item_data: ItemData = DataManager.get_item(item_id)
			var item_name: String = item_data.nombre if item_data else item_id
			EventBus.notification_requested.emit(
				"Recogido: %s x%d" % [item_name, qty], "loot"
			)

	EventBus.notification_requested.emit(
		"+%d XP, +%d Cr" % [xp_reward, credit_reward], "combat"
	)

	# Explosion
	var ExplosionFX: GDScript = preload("res://scripts/utils/explosion_effect.gd")
	ExplosionFX.spawn_at(get_parent(), global_position, 0.8)

	# Fade out and free
	if _sprite:
		var tween: Tween = create_tween()
		tween.tween_property(_sprite, "modulate:a", 0.0, 0.4)
		tween.tween_callback(queue_free)
	else:
		queue_free()
