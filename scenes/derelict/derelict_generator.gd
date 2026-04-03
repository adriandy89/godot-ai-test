## Static utility for generating derelict dungeon layouts.
## Produces a 4x4 grid of room dictionaries for the derelict exploration scene.

const GRID_SIZE: int = 4

# Room type weights by danger level tiers
const TYPE_WEIGHTS_LOW: Dictionary = {
	"empty": 35,
	"loot": 25,
	"enemy": 15,
	"hazard": 10,
	"locked": 15,
}

const TYPE_WEIGHTS_MED: Dictionary = {
	"empty": 20,
	"loot": 20,
	"enemy": 25,
	"hazard": 20,
	"locked": 15,
}

const TYPE_WEIGHTS_HIGH: Dictionary = {
	"empty": 10,
	"loot": 15,
	"enemy": 35,
	"hazard": 25,
	"locked": 15,
}

# Flavor text pools for empty rooms
const EMPTY_FLAVOR: Array[String] = [
	"Sala vacia. Polvo y silencio.",
	"Los paneles de la pared parpadean debilmente.",
	"Marcas de garras en las paredes metalicas.",
	"Restos de lo que alguna vez fue un puesto de trabajo.",
	"Cables colgantes y charcos de liquido desconocido.",
	"Grafiti en alfabeto desconocido cubre las paredes.",
	"Una ventana rota muestra el vacio del espacio.",
	"Contenedores vacios apilados contra la pared.",
	"El eco de tus pasos resuena en la oscuridad.",
	"Manchas oscuras en el suelo. Mejor no investigar.",
	"Sistemas de ventilacion oxidados crujen suavemente.",
	"Un holograma roto repite una frase incomprensible.",
]

# Hazard types
const HAZARD_TYPES: Array[String] = [
	"radiation",
	"toxic_gas",
	"electrical",
	"vacuum",
]

const HAZARD_DESCRIPTIONS: Dictionary = {
	"radiation": "Radiacion intensa emana de un reactor danado.",
	"toxic_gas": "Nubes de gas toxico llenan la habitacion.",
	"electrical": "Cables expuestos chisporrotean peligrosamente.",
	"vacuum": "Brecha en el casco. El vacio del espacio succiona.",
}

# Loot pools by rarity
const COMMON_LOOT: Array[String] = [
	"hierro", "cobre", "polimeros", "agua", "repair_kit", "fuel_cell", "medkit",
]

const UNCOMMON_LOOT: Array[String] = [
	"titanio", "cristal_energia", "gases_nobles", "electronicos", "medicinas",
	"shield_booster",
]

const RARE_LOOT: Array[String] = [
	"neutronium", "nanobots", "cristal_vivo", "emp_grenade", "antimateria",
]


static func generate(danger_level: int) -> Array[Array]:
	var grid: Array[Array] = []

	# Pick weight table based on danger
	var weights: Dictionary = TYPE_WEIGHTS_LOW
	if danger_level >= 4:
		weights = TYPE_WEIGHTS_HIGH
	elif danger_level >= 2:
		weights = TYPE_WEIGHTS_MED

	# Build the 4x4 grid
	for y: int in range(GRID_SIZE):
		var row: Array[Dictionary] = []
		for x: int in range(GRID_SIZE):
			var room: Dictionary = _generate_room(x, y, danger_level, weights)
			row.append(room)
		grid.append(row)

	# Force start room to be empty and discovered
	grid[0][0] = {
		"type": "empty",
		"discovered": true,
		"visited": true,
		"content": {
			"description": "Punto de entrada. El aire es frio y estancado.",
		},
		"connections": _get_adjacent_coords(0, 0),
	}

	# Force boss room in the far corner (3,3)
	grid[3][3] = {
		"type": "boss",
		"discovered": false,
		"visited": false,
		"content": _generate_boss_content(danger_level),
		"connections": _get_adjacent_coords(3, 3),
	}

	# Ensure at least one loot room exists (excluding start/boss)
	var has_loot: bool = false
	for y: int in range(GRID_SIZE):
		for x: int in range(GRID_SIZE):
			if (x == 0 and y == 0) or (x == 3 and y == 3):
				continue
			var room_type: String = grid[y][x]["type"]
			if room_type == "loot":
				has_loot = true
				break
		if has_loot:
			break

	if not has_loot:
		# Place a loot room at (1,0) or (0,1) — adjacent to start
		var loot_room: Dictionary = _generate_loot_content(danger_level)
		grid[0][1] = {
			"type": "loot",
			"discovered": false,
			"visited": false,
			"content": loot_room,
			"connections": _get_adjacent_coords(1, 0),
		}

	return grid


static func _generate_room(x: int, y: int, danger_level: int, weights: Dictionary) -> Dictionary:
	var room_type: String = _weighted_random(weights)

	var content: Dictionary = {}
	match room_type:
		"empty":
			content = {
				"description": EMPTY_FLAVOR[randi() % EMPTY_FLAVOR.size()],
			}
		"loot":
			content = _generate_loot_content(danger_level)
		"enemy":
			content = _generate_enemy_content(danger_level)
		"hazard":
			content = _generate_hazard_content(danger_level)
		"locked":
			content = _generate_locked_content(danger_level)

	return {
		"type": room_type,
		"discovered": false,
		"visited": false,
		"content": content,
		"connections": _get_adjacent_coords(x, y),
	}


static func _generate_loot_content(danger_level: int) -> Dictionary:
	var items: Array[Dictionary] = []
	var item_count: int = randi_range(1, 2 + danger_level / 2)

	for i: int in range(item_count):
		var roll: float = randf()
		var item_id: String = ""
		var quantity: int = 1

		if roll < 0.15 and danger_level >= 3:
			# Rare loot
			item_id = RARE_LOOT[randi() % RARE_LOOT.size()]
			quantity = randi_range(1, 2)
		elif roll < 0.50:
			# Uncommon loot
			item_id = UNCOMMON_LOOT[randi() % UNCOMMON_LOOT.size()]
			quantity = randi_range(1, 3)
		else:
			# Common loot
			item_id = COMMON_LOOT[randi() % COMMON_LOOT.size()]
			quantity = randi_range(1, 5)

		items.append({"item_id": item_id, "quantity": quantity})

	# Possible bonus credits
	var credits: int = randi_range(20, 80) * danger_level

	return {
		"description": "Contenedores de suministros se alinean contra las paredes.",
		"items": items,
		"credits": credits,
		"collected": false,
	}


static func _generate_enemy_content(danger_level: int) -> Dictionary:
	var difficulty: float = (0.5 + randf_range(0.0, 1.0)) * danger_level
	var enemy_count: int = randi_range(1, 1 + danger_level / 2)
	var enemy_names: Array[String] = [
		"Dron de Seguridad", "Pirata Rezagado", "Androide Defectuoso",
		"Bestia Alienígena", "Mercenario Fantasma", "Centinela Automatico",
		"Saqueador", "Mutante de Radiacion",
	]

	return {
		"description": "Hostiles detectados!",
		"difficulty": difficulty,
		"enemy_count": enemy_count,
		"enemy_name": enemy_names[randi() % enemy_names.size()],
		"defeated": false,
		"xp_reward": int(20 * difficulty),
		"credit_reward": randi_range(30, 80) * danger_level,
	}


static func _generate_hazard_content(danger_level: int) -> Dictionary:
	var hazard_type: String = HAZARD_TYPES[randi() % HAZARD_TYPES.size()]
	var damage: float = randf_range(5.0, 15.0) * (1.0 + danger_level * 0.3)

	return {
		"description": HAZARD_DESCRIPTIONS.get(hazard_type, "Peligro desconocido."),
		"hazard_type": hazard_type,
		"damage": damage,
		"triggered": false,
	}


static func _generate_locked_content(danger_level: int) -> Dictionary:
	var skill_required: int = 30 + danger_level * 10
	# Random reward behind the locked door
	var hidden_loot: Dictionary = _generate_loot_content(danger_level + 1)

	return {
		"description": "Puerta blindada con cerradura electronica.",
		"skill_required": skill_required,
		"is_unlocked": false,
		"hidden_content": hidden_loot,
	}


static func _generate_boss_content(danger_level: int) -> Dictionary:
	var difficulty: float = (2.0 + randf_range(0.0, 1.5)) * danger_level
	var boss_names: Array[String] = [
		"Capitan Corsario Espectral", "IA Renegada NEXUS-7",
		"Criatura del Vacio", "Guardian Ancestral",
		"Comandante Pirata de Elite", "Aberracion Cuantica",
	]

	# Boss always drops good loot
	var loot_items: Array[Dictionary] = []
	# Guaranteed rare item
	loot_items.append({
		"item_id": RARE_LOOT[randi() % RARE_LOOT.size()],
		"quantity": randi_range(1, 3),
	})
	# Plus some uncommon
	for _i: int in randi_range(1, 3):
		loot_items.append({
			"item_id": UNCOMMON_LOOT[randi() % UNCOMMON_LOOT.size()],
			"quantity": randi_range(2, 5),
		})

	return {
		"description": "Una presencia poderosa acecha en esta camara.",
		"difficulty": difficulty,
		"enemy_count": 1,
		"enemy_name": boss_names[randi() % boss_names.size()],
		"defeated": false,
		"xp_reward": int(100 * danger_level),
		"credit_reward": randi_range(200, 500) * danger_level,
		"boss_loot": loot_items,
	}


static func _weighted_random(weights: Dictionary) -> String:
	var total: int = 0
	for key: String in weights:
		var w: int = weights[key]
		total += w

	var roll: int = randi() % total
	var cumulative: int = 0
	for key: String in weights:
		var w: int = weights[key]
		cumulative += w
		if roll < cumulative:
			return key

	# Fallback
	return "empty"


static func _get_adjacent_coords(x: int, y: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if x > 0:
		result.append(Vector2i(x - 1, y))
	if x < GRID_SIZE - 1:
		result.append(Vector2i(x + 1, y))
	if y > 0:
		result.append(Vector2i(x, y - 1))
	if y < GRID_SIZE - 1:
		result.append(Vector2i(x, y + 1))
	return result
