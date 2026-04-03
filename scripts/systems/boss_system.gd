## Boss encounter definitions and spawning.
extends Node

const BOSS_DATA := {
	"leviatan": {
		"name": "El Leviatán",
		"description": "Bestia espacial orgánica que habita los campos de asteroides.",
		"system": "tau_ceti",
		"sprite": "res://assets/kenney_alien-ufo-pack/PNG/shipGreen.png",
		"hp": 500, "damage": 25, "speed": 180,
		"phases": 3,
		"attacks": ["embestida", "emp_organico", "lanza_asteroides"],
		"loot": {"cristal_vivo": 3, "neutronium": 1},
		"xp": 500, "credits": 2000,
	},
	"admiral_raze": {
		"name": "Admiral Raze",
		"description": "El más temido de los piratas del Borde.",
		"system": "wolf",
		"sprite": "res://assets/kenney_space-shooter-redux/PNG/Enemies/enemyRed1.png",
		"hp": 400, "damage": 20, "speed": 220,
		"phases": 2,
		"attacks": ["flota_pirata", "campo_minas", "refuerzos"],
		"loot": {"armas_ilegales": 5, "electronicos": 10},
		"xp": 600, "credits": 3000,
	},
	"aria": {
		"name": "ARIA",
		"description": "IA rogue de la Corporación Nexus que hackea sistemas.",
		"system": "alpha_centauri",
		"sprite": "res://assets/kenney_alien-ufo-pack/PNG/shipBlue.png",
		"hp": 350, "damage": 15, "speed": 250,
		"phases": 3,
		"attacks": ["hackeo_sistemas", "drones", "sobrecarga"],
		"loot": {"nanobots": 3, "electronicos": 8},
		"xp": 550, "credits": 2500,
	},
	"colmena": {
		"name": "La Colmena",
		"description": "Enjambre orgánico con una reina que absorbe sus drones.",
		"system": "deneb",
		"sprite": "res://assets/kenney_alien-ufo-pack/PNG/shipPink.png",
		"hp": 600, "damage": 12, "speed": 150,
		"phases": 2,
		"attacks": ["enjambre", "absorcion", "esporas"],
		"loot": {"cristal_vivo": 5, "polimeros": 10},
		"xp": 500, "credits": 2000,
	},
	"espectro": {
		"name": "Espectro del Vacío",
		"description": "Entidad misteriosa que se teletransporta por el espacio profundo.",
		"system": "luyten",
		"sprite": "res://assets/kenney_alien-ufo-pack/PNG/shipBeige.png",
		"hp": 300, "damage": 30, "speed": 350,
		"phases": 3,
		"attacks": ["teletransporte", "rayo_vacio", "fragmentacion"],
		"loot": {"materia_oscura": 2, "antimateria": 1},
		"xp": 700, "credits": 4000,
	},
	"titan_ancestral": {
		"name": "Titán Ancestral",
		"description": "La máquina de guerra más antigua de la galaxia.",
		"system": "epsilon_eridani",
		"sprite": "res://assets/kenney_alien-ufo-pack/PNG/shipYellow.png",
		"hp": 1000, "damage": 35, "speed": 120,
		"phases": 4,
		"attacks": ["rayo_ancestral", "escudo_temporal", "invocacion", "supernova"],
		"loot": {"antimateria": 3, "materia_oscura": 3, "neutronium": 5},
		"xp": 1500, "credits": 10000,
	},
}

var defeated_bosses: Array[String] = []


func is_boss_system(system_id: String) -> bool:
	for boss_id in BOSS_DATA:
		if BOSS_DATA[boss_id].system == system_id:
			return true
	return false


func get_boss_for_system(system_id: String) -> Dictionary:
	for boss_id in BOSS_DATA:
		if BOSS_DATA[boss_id].system == system_id and boss_id not in defeated_bosses:
			var data: Dictionary = BOSS_DATA[boss_id].duplicate(true)
			data["id"] = boss_id
			return data
	return {}


func spawn_boss(system_scene: Node, boss_data: Dictionary) -> void:
	if boss_data.is_empty():
		return

	var EnemyScript: GDScript = preload("res://scripts/entities/enemy_ship.gd")
	var boss := CharacterBody2D.new()
	boss.set_script(EnemyScript)

	var player: Node = system_scene.get_node_or_null("World/PlayerShip")
	if player:
		var angle := randf() * TAU
		boss.position = player.position + Vector2(cos(angle), sin(angle)) * 1200

	boss.hp = float(boss_data.get("hp", 500))
	boss.hp_max = boss.hp
	boss.damage = float(boss_data.get("damage", 25))
	boss.speed = float(boss_data.get("speed", 180))
	boss.fire_rate = 0.3
	boss.xp_reward = int(boss_data.get("xp", 500))
	boss.credit_reward = int(boss_data.get("credits", 2000))
	boss.detect_range = 2000.0
	boss.fire_range = 800.0

	var sprite := Sprite2D.new()
	sprite.name = "Sprite2D"
	sprite.texture = load(boss_data.get("sprite", "")) as Texture2D
	sprite.scale = Vector2(2.0, 2.0)  # Bosses are bigger
	boss.add_child(sprite)

	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 50.0
	col.shape = shape
	boss.add_child(col)

	# Boss health bar would be larger in the HUD
	var enemies_container: Node = system_scene.get_node_or_null("World/Enemies")
	if enemies_container:
		enemies_container.add_child(boss)

	EventBus.notification_requested.emit(
		"¡JEFE: %s aparece!" % boss_data.get("name", "???"), "combat"
	)

	# Track defeat — use weakref to avoid freed lambda capture
	var boss_id: String = boss_data.get("id", "")
	var boss_name: String = boss_data.get("name", "Boss")
	var boss_loot: Dictionary = boss_data.get("loot", {}).duplicate()
	var boss_ref: WeakRef = weakref(boss)
	if not boss_id.is_empty():
		EventBus.enemy_destroyed.connect(func(_d: Resource):
			# Check if boss was the one destroyed (weakref returns null when freed)
			if boss_ref.get_ref() == null:
				if boss_id not in defeated_bosses:
					defeated_bosses.append(boss_id)
					if GameManager.player_data:
						for item_id in boss_loot:
							GameManager.player_data.add_cargo(item_id, boss_loot[item_id])
					EventBus.notification_requested.emit(
						"¡%s derrotado! Botín recogido." % boss_name, "success"
					)
		, CONNECT_ONE_SHOT)
