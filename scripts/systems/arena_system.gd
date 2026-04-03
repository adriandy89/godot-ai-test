## Arena combat — wave-based survival challenge.
extends Node

var current_wave := 0
var enemies_remaining := 0
var total_kills := 0
var is_active := false
var best_wave := 0

const WAVE_REWARDS := {
	5: {"credits": 500, "xp": 200},
	10: {"credits": 1500, "xp": 500},
	15: {"credits": 3000, "xp": 1000},
	20: {"credits": 5000, "xp": 2000},
}


func start_arena() -> void:
	current_wave = 0
	total_kills = 0
	is_active = true
	EventBus.notification_requested.emit("¡ARENA INICIADA! Oleada 1", "combat")
	_spawn_wave()
	EventBus.enemy_destroyed.connect(_on_enemy_killed)


func _on_enemy_killed(_data: Resource) -> void:
	if not is_active:
		return
	total_kills += 1
	enemies_remaining -= 1

	if enemies_remaining <= 0:
		current_wave += 1

		# Check for milestone rewards
		if current_wave in WAVE_REWARDS:
			var reward: Dictionary = WAVE_REWARDS[current_wave]
			GameManager.add_credits(reward.credits)
			GameManager.player_data.add_xp(reward.xp)
			EventBus.notification_requested.emit(
				"¡Oleada %d! Recompensa: %d CR, %d XP" % [current_wave, reward.credits, reward.xp], "success"
			)

		if current_wave > best_wave:
			best_wave = current_wave

		EventBus.notification_requested.emit("Oleada %d completada. Siguiente..." % current_wave, "combat")

		# Short delay between waves
		get_tree().create_timer(2.0).timeout.connect(_spawn_wave)


func _spawn_wave() -> void:
	if not is_active:
		return

	var enemy_count: int = 2 + current_wave
	enemies_remaining = enemy_count
	var difficulty: float = 1.0 + current_wave * 0.3

	var scene := get_tree().current_scene
	var enemies_container: Node = scene.get_node_or_null("World/Enemies")
	var player: Node = scene.get_node_or_null("World/PlayerShip")
	if not enemies_container or not player:
		return

	var EnemyScript: GDScript = preload("res://scripts/entities/enemy_ship.gd")
	for i in enemy_count:
		var enemy := CharacterBody2D.new()
		enemy.set_script(EnemyScript)

		var angle := (TAU / enemy_count) * i + randf() * 0.5
		enemy.position = player.position + Vector2(cos(angle), sin(angle)) * randf_range(800, 1200)
		enemy.hp = (40 + current_wave * 10) * difficulty
		enemy.hp_max = enemy.hp
		enemy.damage = (8 + current_wave * 2) * difficulty
		enemy.speed = randf_range(150, 250) + current_wave * 5
		enemy.fire_rate = maxf(0.2, 0.8 - current_wave * 0.03)
		enemy.xp_reward = int(20 * difficulty)
		enemy.credit_reward = int(15 * difficulty)

		var sprite := Sprite2D.new()
		sprite.name = "Sprite2D"
		var enemies := ["enemyRed1", "enemyBlack3", "enemyBlue2", "enemyGreen4", "enemyRed5"]
		sprite.texture = load("res://assets/kenney_space-shooter-redux/PNG/Enemies/%s.png" % enemies[randi() % enemies.size()]) as Texture2D
		enemy.add_child(sprite)

		var col := CollisionShape2D.new()
		var shape := CircleShape2D.new()
		shape.radius = 25.0
		col.shape = shape
		enemy.add_child(col)

		enemies_container.add_child(enemy)

	EventBus.notification_requested.emit("Oleada %d: %d enemigos" % [current_wave + 1, enemy_count], "combat")


func stop_arena() -> void:
	is_active = false
	if EventBus.enemy_destroyed.is_connected(_on_enemy_killed):
		EventBus.enemy_destroyed.disconnect(_on_enemy_killed)
	EventBus.notification_requested.emit(
		"Arena terminada. Oleadas: %d | Kills: %d | Mejor: %d" % [current_wave, total_kills, best_wave], "success"
	)
