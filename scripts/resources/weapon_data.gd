## Data resource for weapon definitions.
class_name WeaponData
extends Resource

enum WeaponType { BALLISTIC, ENERGY, MISSILE }
enum WeaponSize { SMALL, MEDIUM, LARGE }

@export var id := ""
@export var nombre := ""
@export var description := ""
@export var weapon_type: WeaponType = WeaponType.BALLISTIC
@export var size: WeaponSize = WeaponSize.SMALL

# Combat stats
@export var damage := 10.0
@export var fire_rate := 0.3  # seconds between shots
@export var range_distance := 600.0
@export var projectile_speed := 800.0
@export var accuracy := 0.95  # 0-1
@export var spread_angle := 2.0  # degrees

# Energy/Ammo
@export var energy_cost := 5.0  # per shot
@export var uses_ammo := false
@export var ammo_max := 0
@export var ammo := 0

# Visuals
@export var projectile_sprite := "res://assets/kenney_space-shooter-redux/PNG/Lasers/laserBlue01.png"
@export var fire_sound := "res://assets/kenney_sci-fi-sounds/Audio/laserSmall_000.ogg"
@export var impact_sound := "res://assets/kenney_sci-fi-sounds/Audio/impactMetal_000.ogg"
@export var muzzle_flash := true
@export var projectile_color := Color.CYAN

# Special
@export var piercing := false
@export var homing := false
@export var homing_strength := 0.0
@export var aoe_radius := 0.0
@export var status_effect := ""  # "emp", "fire", "slow"
@export var status_duration := 0.0

# Economy
@export var base_price := 500


func get_dps() -> float:
	return damage / fire_rate


func get_type_name() -> String:
	match weapon_type:
		WeaponType.BALLISTIC: return "Balístico"
		WeaponType.ENERGY: return "Energía"
		WeaponType.MISSILE: return "Misil"
	return "Desconocido"


func serialize() -> Dictionary:
	return {
		"id": id, "nombre": nombre, "weapon_type": weapon_type,
		"size": size, "damage": damage, "fire_rate": fire_rate,
		"range_distance": range_distance, "projectile_speed": projectile_speed,
		"energy_cost": energy_cost, "ammo": ammo, "ammo_max": ammo_max,
	}


func deserialize(data: Dictionary) -> void:
	for key in data:
		if key in self:
			set(key, data[key])
