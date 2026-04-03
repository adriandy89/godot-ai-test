## Generates random events in star systems.
extends Node

const EVENT_CHECK_INTERVAL := 15.0  # seconds between event checks
const BASE_EVENT_CHANCE := 0.3

var _timer := 0.0
var _events_triggered := 0

var _event_templates := [
	{
		"id": "pirate_ambush", "name": "Emboscada Pirata",
		"msg": "¡Piratas detectados! Naves hostiles se aproximan.",
		"type": "combat", "min_danger": 2,
		"spawn_enemies": 3,
	},
	{
		"id": "distress_signal", "name": "Señal de Socorro",
		"msg": "Se detecta una señal de socorro cercana. ¿Investigar?",
		"type": "exploration", "min_danger": 1,
		"reward_credits": 200, "reward_xp": 50,
	},
	{
		"id": "merchant_convoy", "name": "Convoy Mercante",
		"msg": "Un convoy mercante pasa por el sistema. Ofrecen mercancías a buen precio.",
		"type": "trade", "min_danger": 0,
		"discount": 0.5,
	},
	{
		"id": "asteroid_storm", "name": "Tormenta de Asteroides",
		"msg": "¡Alerta! Fragmentos de asteroide se acercan a alta velocidad.",
		"type": "hazard", "min_danger": 2,
	},
	{
		"id": "anomaly_detected", "name": "Anomalía Detectada",
		"msg": "Los sensores detectan una anomalía espacial. Podría contener tesoros.",
		"type": "exploration", "min_danger": 1,
		"reward_credits": 500, "reward_xp": 100,
	},
	{
		"id": "fuel_leak", "name": "Fuga de Combustible",
		"msg": "Se detecta una microfisura en el tanque. Perdiendo combustible lentamente.",
		"type": "hazard", "min_danger": 0,
		"fuel_loss": 20,
	},
	{
		"id": "salvage_field", "name": "Campo de Restos",
		"msg": "Restos de una batalla reciente. Podrían tener recursos útiles.",
		"type": "loot", "min_danger": 1,
	},
	{
		"id": "solar_flare", "name": "Erupción Solar",
		"msg": "¡Erupción solar inminente! Los escudos absorben el impacto.",
		"type": "hazard", "min_danger": 3,
		"shield_damage": 30,
	},
	{
		"id": "friendly_patrol", "name": "Patrulla Aliada",
		"msg": "Una patrulla de la facción local pasa por la zona.",
		"type": "neutral", "min_danger": 0,
	},
	{
		"id": "rare_mineral", "name": "Mineral Raro",
		"msg": "Los sensores detectan un asteroide con minerales raros.",
		"type": "loot", "min_danger": 1,
	},
]


func _process(delta: float) -> void:
	_timer += delta
	if _timer >= EVENT_CHECK_INTERVAL:
		_timer = 0.0
		_try_trigger_event()


func _try_trigger_event() -> void:
	var sys: StarSystemData = DataManager.get_system(GameManager.current_system_id)
	if not sys:
		return

	var danger: int = sys.danger
	var chance := BASE_EVENT_CHANCE + danger * 0.1
	if randf() > chance:
		return

	# Filter eligible events
	var eligible: Array[Dictionary] = []
	for template in _event_templates:
		if danger >= template.get("min_danger", 0):
			eligible.append(template)

	if eligible.is_empty():
		return

	var event: Dictionary = eligible[randi() % eligible.size()]
	_execute_event(event, sys)
	_events_triggered += 1


func _execute_event(event: Dictionary, sys: StarSystemData) -> void:
	EventBus.notification_requested.emit(event.get("msg", ""), "explore")
	EventBus.random_event.emit(event)

	match event.get("type", ""):
		"combat":
			# Spawn extra enemies
			var count: int = event.get("spawn_enemies", 2)
			_spawn_event_enemies(count, sys)
		"loot":
			# Give random loot
			var loot_items := ["hierro", "titanio", "cristal_energia", "electronicos"]
			var item_id: String = loot_items[randi() % loot_items.size()]
			var qty := randi_range(1, 5)
			GameManager.player_data.add_cargo(item_id, qty)
			var item: ItemData = DataManager.get_item(item_id)
			if item:
				EventBus.notification_requested.emit("Encontrado: %s x%d" % [item.nombre, qty], "loot")
		"hazard":
			if not GameManager.player_data:
				return
			if event.has("fuel_loss"):
				GameManager.consume_fuel(event.fuel_loss)
				EventBus.notification_requested.emit("Combustible perdido: %.0f" % event.fuel_loss, "combat")
			if event.has("shield_damage") and GameManager.player_data.ship:
				GameManager.player_data.ship.shield = maxf(0, GameManager.player_data.ship.shield - event.shield_damage)
		"exploration":
			GameManager.add_credits(event.get("reward_credits", 0))
			GameManager.player_data.add_xp(event.get("reward_xp", 0))
		"trade":
			GameManager.add_credits(randi_range(50, 200))
			EventBus.notification_requested.emit("El convoy te ofrece suministros a cambio de créditos.", "loot")


func _spawn_event_enemies(count: int, _sys: StarSystemData) -> void:
	var scene := get_tree().current_scene
	var enemies_container: Node = scene.get_node_or_null("World/Enemies")
	var player: Node = scene.get_node_or_null("World/PlayerShip")
	if not enemies_container or not player:
		return

	var EnemyScript: GDScript = preload("res://scripts/entities/enemy_ship.gd")
	for i in count:
		var enemy := CharacterBody2D.new()
		enemy.set_script(EnemyScript)

		var angle := randf() * TAU
		enemy.position = player.position + Vector2(cos(angle), sin(angle)) * randf_range(600, 1000)
		enemy.hp = randf_range(40, 80)
		enemy.hp_max = enemy.hp
		enemy.damage = randf_range(8, 15)
		enemy.speed = randf_range(150, 250)
		enemy.xp_reward = 30
		enemy.credit_reward = 40

		var sprite := Sprite2D.new()
		sprite.name = "Sprite2D"
		var enemy_names := ["enemyRed1", "enemyRed3", "enemyBlack2", "enemyBlack4"]
		sprite.texture = load("res://assets/kenney_space-shooter-redux/PNG/Enemies/%s.png" % enemy_names[randi() % enemy_names.size()]) as Texture2D
		enemy.add_child(sprite)

		var col := CollisionShape2D.new()
		var shape := CircleShape2D.new()
		shape.radius = 25.0
		col.shape = shape
		enemy.add_child(col)

		enemies_container.add_child(enemy)
