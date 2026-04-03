## Central player data resource. Holds all persistent player state.
class_name PlayerData
extends Resource

@export var captain_name := "Piloto"
@export var level := 1
@export var xp := 0
@export var xp_next := 200
@export var credits := 1000

# Captain skills (0-100)
@export var skill_leadership := 10
@export var skill_combat := 10
@export var skill_trade := 10
@export var skill_exploration := 10
@export var skill_engineering := 10

# Ship
@export var ship: ShipData

# Cargo: item_id -> quantity
@export var cargo: Dictionary = {}
var cargo_weight := 0.0

# Crew
@export var crew: Array[Resource] = []  # CrewData

# Factions: faction_id -> FactionData (only reputation state)
var faction_reputations: Dictionary = {}  # faction_id -> int

# Missions
@export var active_missions: Array[Resource] = []  # MissionData
@export var completed_missions: Array[String] = []  # mission ids

# Discovery
@export var discovered_systems: Array[String] = ["sol"]
@export var visited_stations: Array[String] = []

# Stats
@export var enemies_destroyed := 0
@export var missions_completed_count := 0
@export var total_credits_earned := 0
@export var systems_visited := 1
@export var play_time_seconds := 0.0


func initialize_defaults() -> void:
	captain_name = "Piloto"
	level = 1
	xp = 0
	credits = 1000

	# Starting ship
	ship = ShipData.new()
	ship.id = "lanzadera_mk1"
	ship.nombre = "Lanzadera Mk1"
	ship.ship_class = ShipData.ShipClass.LANZADERA
	ship.sprite_path = "res://assets/kenney_space-shooter-redux/PNG/playerShip1_blue.png"
	ship.damage_sprites = [
		"res://assets/kenney_space-shooter-redux/PNG/Damage/playerShip1_damage1.png",
		"res://assets/kenney_space-shooter-redux/PNG/Damage/playerShip1_damage2.png",
		"res://assets/kenney_space-shooter-redux/PNG/Damage/playerShip1_damage3.png",
	]
	ship.hp = 100.0
	ship.hp_max = 100.0
	ship.armor = 5.0
	ship.shield = 50.0
	ship.shield_max = 50.0
	ship.shield_regen = 2.0
	ship.speed_max = 300.0
	ship.acceleration = 600.0
	ship.rotation_speed = 3.5
	ship.energy = 100.0
	ship.energy_max = 100.0
	ship.energy_regen = 5.0
	ship.fuel = 500.0
	ship.fuel_max = 500.0
	ship.weapon_slots = 2
	ship.system_slots = 3
	ship.cargo_capacity = 50
	ship.crew_max = 3

	# Starting weapon
	var starter_weapon := WeaponData.new()
	starter_weapon.id = "laser_basico"
	starter_weapon.nombre = "Láser Básico"
	starter_weapon.weapon_type = WeaponData.WeaponType.ENERGY
	starter_weapon.damage = 8.0
	starter_weapon.fire_rate = 0.25
	starter_weapon.range_distance = 500.0
	starter_weapon.projectile_speed = 700.0
	starter_weapon.energy_cost = 3.0
	starter_weapon.projectile_sprite = "res://assets/kenney_space-shooter-redux/PNG/Lasers/laserBlue01.png"
	starter_weapon.fire_sound = "res://assets/kenney_sci-fi-sounds/Audio/laserSmall_000.ogg"
	starter_weapon.projectile_color = Color.CYAN
	ship.weapons = [starter_weapon]

	# Starting cargo
	cargo = {"repair_kit": 2, "fuel_cell": 3}

	# Starting factions - all neutral
	faction_reputations = {
		"confederacion": 10,
		"nexus": 0,
		"colectivo_rojo": 0,
		"piratas": -10,
		"ancestrales": 0,
		"exploradores": 5,
	}

	discovered_systems = ["sol"]


func add_xp(amount: int) -> bool:
	xp += amount
	if xp >= xp_next:
		xp -= xp_next
		level += 1
		xp_next = int(xp_next * 1.4)
		return true
	return false


func get_cargo_weight() -> float:
	var total := 0.0
	for item_id in cargo:
		total += cargo[item_id]  # 1 weight per unit default
	return total


func get_cargo_space_used() -> int:
	var total := 0
	for item_id in cargo:
		total += cargo[item_id]
	return total


func get_cargo_space_free() -> int:
	return ship.cargo_capacity - get_cargo_space_used() if ship else 0


func add_cargo(item_id: String, quantity: int) -> bool:
	if get_cargo_space_free() < quantity:
		return false
	cargo[item_id] = cargo.get(item_id, 0) + quantity
	return true


func remove_cargo(item_id: String, quantity: int) -> bool:
	if cargo.get(item_id, 0) < quantity:
		return false
	cargo[item_id] -= quantity
	if cargo[item_id] <= 0:
		cargo.erase(item_id)
	return true


func has_cargo(item_id: String, quantity := 1) -> bool:
	return cargo.get(item_id, 0) >= quantity


func serialize() -> Dictionary:
	return {
		"captain_name": captain_name,
		"level": level, "xp": xp, "xp_next": xp_next, "credits": credits,
		"skill_leadership": skill_leadership, "skill_combat": skill_combat,
		"skill_trade": skill_trade, "skill_exploration": skill_exploration,
		"skill_engineering": skill_engineering,
		"ship": ship.serialize() if ship else {},
		"cargo": cargo,
		"crew": crew.map(func(c): return c.serialize() if c else null),
		"faction_reputations": faction_reputations,
		"active_missions": [],  # TODO: serialize missions
		"completed_missions": completed_missions,
		"discovered_systems": discovered_systems,
		"visited_stations": visited_stations,
		"enemies_destroyed": enemies_destroyed,
		"missions_completed_count": missions_completed_count,
		"total_credits_earned": total_credits_earned,
		"systems_visited": systems_visited,
		"play_time_seconds": play_time_seconds,
	}


func deserialize(data: Dictionary) -> void:
	if data.is_empty():
		return
	for key in data:
		if key in ["ship", "crew", "active_missions"]:
			continue
		if key in self:
			set(key, data[key])

	if "ship" in data and data.ship is Dictionary:
		ship = ShipData.new()
		ship.deserialize(data.ship)
