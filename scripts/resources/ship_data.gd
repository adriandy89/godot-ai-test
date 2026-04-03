## Data resource for ship configuration and state.
class_name ShipData
extends Resource

enum ShipClass {
	LANZADERA, FRAGATA, CARGUERO, CRUCERO, MINERO,
	INTERCEPTOR, ACORAZADO, PORTANAVES, FURTIVA
}

@export var id := ""
@export var nombre := "Shuttle Mk1"
@export var ship_class: ShipClass = ShipClass.LANZADERA
@export var sprite_path := "res://assets/kenney_space-shooter-redux/PNG/playerShip1_blue.png"
@export var damage_sprites: Array[String] = []
@export var description := ""

# Hull & Shields
@export var hp := 100.0
@export var hp_max := 100.0
@export var armor := 10.0
@export var shield := 50.0
@export var shield_max := 50.0
@export var shield_regen := 2.0

# Movement
@export var speed_max := 300.0
@export var acceleration := 600.0
@export var rotation_speed := 3.5
@export var brake_factor := 0.95

# Energy
@export var energy := 100.0
@export var energy_max := 100.0
@export var energy_regen := 5.0

# Fuel
@export var fuel := 500.0
@export var fuel_max := 500.0
@export var fuel_consumption := 1.0  # per system jump

# Slots
@export var weapon_slots := 2
@export var system_slots := 3
@export var cargo_capacity := 50
@export var crew_max := 3

# Equipped
@export var weapons: Array[Resource] = []  # WeaponData
@export var systems: Array[Resource] = []  # SystemModuleData

# Economy
@export var base_price := 5000
@export var repair_cost_per_hp := 5

# Subsystems (health 0-100)
@export var subsystem_engines := 100.0
@export var subsystem_weapons := 100.0
@export var subsystem_shields := 100.0
@export var subsystem_sensors := 100.0
@export var subsystem_life_support := 100.0


func get_effective_speed() -> float:
	return speed_max * (subsystem_engines / 100.0)


func get_effective_shield_regen() -> float:
	return shield_regen * (subsystem_shields / 100.0)


func get_effective_weapon_damage_mult() -> float:
	return subsystem_weapons / 100.0


func take_damage(amount: float, damage_type: String) -> float:
	var remaining := amount

	# Shields absorb energy damage better
	if shield > 0:
		var shield_effectiveness := 1.0
		if damage_type == "energy":
			shield_effectiveness = 0.7  # Shields are weak to energy
		elif damage_type == "ballistic":
			shield_effectiveness = 1.2  # Shields resist ballistic OK
		elif damage_type == "missile":
			shield_effectiveness = 1.0

		var absorbed := minf(remaining * shield_effectiveness, shield)
		shield -= absorbed
		remaining -= absorbed / shield_effectiveness

	# Armor reduces remaining damage
	if remaining > 0:
		var armor_reduction := 1.0
		if damage_type == "ballistic":
			armor_reduction = 0.7  # Armor weak to ballistic
		elif damage_type == "energy":
			armor_reduction = 1.3  # Armor resists energy
		remaining = maxf(0, remaining - armor * armor_reduction)

	# Apply to hull
	if remaining > 0:
		hp -= remaining

	return amount - remaining


func repair(amount: float) -> void:
	hp = minf(hp + amount, hp_max)


func repair_subsystem(subsystem: String, amount: float) -> void:
	match subsystem:
		"engines":
			subsystem_engines = minf(subsystem_engines + amount, 100.0)
		"weapons":
			subsystem_weapons = minf(subsystem_weapons + amount, 100.0)
		"shields":
			subsystem_shields = minf(subsystem_shields + amount, 100.0)
		"sensors":
			subsystem_sensors = minf(subsystem_sensors + amount, 100.0)
		"life_support":
			subsystem_life_support = minf(subsystem_life_support + amount, 100.0)


func is_destroyed() -> bool:
	return hp <= 0


func serialize() -> Dictionary:
	return {
		"id": id,
		"nombre": nombre,
		"ship_class": ship_class,
		"sprite_path": sprite_path,
		"hp": hp, "hp_max": hp_max, "armor": armor,
		"shield": shield, "shield_max": shield_max, "shield_regen": shield_regen,
		"speed_max": speed_max, "acceleration": acceleration, "rotation_speed": rotation_speed,
		"energy": energy, "energy_max": energy_max, "energy_regen": energy_regen,
		"fuel": fuel, "fuel_max": fuel_max,
		"weapon_slots": weapon_slots, "system_slots": system_slots,
		"cargo_capacity": cargo_capacity, "crew_max": crew_max,
		"weapons": weapons.map(func(w): return w.serialize() if w else null),
		"subsystem_engines": subsystem_engines,
		"subsystem_weapons": subsystem_weapons,
		"subsystem_shields": subsystem_shields,
		"subsystem_sensors": subsystem_sensors,
		"subsystem_life_support": subsystem_life_support,
	}


func deserialize(data: Dictionary) -> void:
	for key in data:
		if key == "weapons":
			continue  # Handle separately
		if key in self:
			set(key, data[key])
